import 'legado_regex.dart';
import 'replace_rule.dart';
import '../book_sources/inline_review.dart';
import '../book_sources/book_source_transport.dart';

/// Applies ordered replacement rules to chapter titles and body text.
///
/// 匹配与替换的语法以 Legado（Java/Kotlin `java.util.regex`）为准：
///
/// * pattern 里的内联标志 `(?i)`/`(?m)`/`(?s)`、`\Q…\E`、`\R`/`\h`/`\v`、
///   `\A`/`\z`/`\Z`、`\p{…}`、POSIX 类、原子组与占有量词，都先由
///   [LegadoRegex] 翻译成 Dart 等价表达式；**不给 Dart 加隐式 multiLine**，
///   否则 `^…$` 会从「整章首尾」变成「逐行」。
/// * replacement 的 `$0`/`$&`（整段匹配）、`$1`…（分组）、`${name}`（命名组）、
///   `$$`（字面美元符）、`\x`（转义）由 [ReplacementTemplate] 按 Java
///   `Matcher.appendReplacement` 的语义展开。
///
/// Legado 净化规则包里大量 `@js:` 替换是“按匹配文本做映射/简单变换”。Flutter 端
/// 没有 JS 运行时，这里内置了这类规则的 Dart 等价实现（见 `_buildJsReplacer`）：
/// 常见写法 `zk = {…}; zk[result]`、`switch(result){case "x":"y"}`、全角转半角、
/// 去换行等都能直接执行；无法识别的脚本仍按原逻辑跳过。
class ReplaceRuleEngine {
  const ReplaceRuleEngine._();

  static bool inScope(
    ReplaceRule rule, {
    required String bookTitle,
    required String origin,
  }) {
    if (rule.scope.isEmpty && rule.excludeScope.isEmpty) return true;
    bool matches(String scope) =>
        scope.isNotEmpty &&
        (_scopeContains(scope, bookTitle) || _scopeContains(scope, origin));
    return !matches(rule.excludeScope) &&
        (rule.scope.isEmpty || matches(rule.scope));
  }

  static final _asciiUpper = RegExp('[A-Z]');
  static String _foldAscii(String value) =>
      value.replaceAllMapped(_asciiUpper, (match) => match[0]!.toLowerCase());

  static bool _scopeContains(String scope, String identity) {
    if (identity.isEmpty) return false;
    final text = _foldAscii(scope);
    final needle = _foldAscii(identity);
    if (!needle.contains('%') && !needle.contains('_')) {
      return text.contains(needle);
    }
    final pattern = '%$needle%'.runes.toList();
    final input = text.runes.toList();
    var position = 0;
    var token = 0;
    var star = -1;
    var retry = 0;
    while (position < input.length) {
      if (token < pattern.length && pattern[token] == 0x25) {
        star = token++;
        retry = position;
      } else if (token < pattern.length &&
          (pattern[token] == 0x5f || pattern[token] == input[position])) {
        position++;
        token++;
      } else if (star >= 0) {
        token = star + 1;
        position = ++retry;
      } else {
        return false;
      }
    }
    while (token < pattern.length && pattern[token] == 0x25) {
      token++;
    }
    return token == pattern.length;
  }

  static String applyContent(
    String text,
    Iterable<ReplaceRule> rules, {
    required String bookTitle,
    required String origin,
  }) {
    final active = rules
        .where(
          (rule) =>
              rule.enabled &&
              rule.scopeContent &&
              inScope(rule, bookTitle: bookTitle, origin: origin),
        )
        .toList();
    if (active.isEmpty) return text;
    String replace(String value) {
      for (final rule in active) {
        value = _apply(value, rule);
      }
      return value;
    }

    if (!text.contains('<!--image-->legado-image:') &&
        !text.contains(InlineReview.prefix)) {
      return replace(text);
    }
    return text.splitMapJoin(
      _sourceImageParagraph,
      onMatch: (match) => match[0]!,
      onNonMatch: (part) => part.isEmpty ? '' : replace(part),
    );
  }

  /// 阅读器正文的异步净化入口。
  ///
  /// 规则链里只要出现 `@js:`，就整链交给原生 Rhino 按 Legado 的
  /// `CharSequence.replace` 语义执行；这样 Dart 无法翻译的 Java 正则
  /// （`\Q…\E`、`\p{…}`、占有量词等）也与 Legado 一致。原生不可用时退回
  /// 同步实现，保证旧构建/非 Android 平台仍能阅读。
  static Future<String> applyContentAsync(
    String text,
    Iterable<ReplaceRule> rules, {
    required String bookTitle,
    required String origin,
    String bookAuthor = '',
    String chapterUrl = '',
    String chapterTitle = '',
    int chapterIndex = 0,
  }) async {
    final active = rules
        .where(
          (rule) =>
              rule.enabled &&
              rule.scopeContent &&
              inScope(rule, bookTitle: bookTitle, origin: origin),
        )
        .toList();
    if (active.isEmpty) return text;
    if (!active.any(_prefersNative)) {
      return applyContent(text, active, bookTitle: bookTitle, origin: origin);
    }
    final native = await _applyNative(
      text,
      active,
      bookTitle: bookTitle,
      bookAuthor: bookAuthor,
      origin: origin,
      chapterUrl: chapterUrl,
      chapterTitle: chapterTitle,
      chapterIndex: chapterIndex,
    );
    if (native != null) return native;
    return applyContent(text, active, bookTitle: bookTitle, origin: origin);
  }

  static final Map<String, bool> _nativeCache = {};

  /// Dart 无法完整表达的规则（`@js:`、Java 专有正则或降级告警）交给原生；
  /// 结果按 pattern/replacement 缓存，避免每章重复编译。
  static bool needsNative(ReplaceRule rule) => _prefersNative(rule);

  static bool _prefersNative(ReplaceRule rule) {
    final key =
        '${rule.regex}|${rule.pattern}|${rule.hasUnsupportedScriptReplacement}';
    return _nativeCache.putIfAbsent(key, () {
      return rule.needsNative;
    });
  }

  static Future<String?> _applyNative(
    String text,
    List<ReplaceRule> rules, {
    required String bookTitle,
    required String bookAuthor,
    required String origin,
    required String chapterUrl,
    required String chapterTitle,
    required int chapterIndex,
  }) async {
    final payload = [
      for (final rule in rules)
        {
          'pattern': rule.pattern,
          'replacement': rule.replacement,
          'isRegex': rule.regex,
          'timeoutMillisecond': rule.timeoutMilliseconds,
        },
    ];
    const transport = BookSourceTransport();

    Future<String> once(String value) async {
      if (value.isEmpty) return value;
      final result = await transport.applyReplaceRules(
        text: value,
        rules: payload,
        bookTitle: bookTitle,
        bookAuthor: bookAuthor,
        origin: origin,
        chapterUrl: chapterUrl,
        chapterTitle: chapterTitle,
        chapterIndex: chapterIndex,
      );
      if (result == null) throw StateError('native replace unavailable');
      return result;
    }

    try {
      // 段评标记与插图标记是内部定位数据，不能被净化改坏；与同步实现
      // 一样按原子片段保护，只替换标记之间的正文。
      if (!text.contains('<!--image-->legado-image:') &&
          !text.contains(InlineReview.prefix)) {
        return await once(text);
      }
      final output = StringBuffer();
      var last = 0;
      for (final match in _sourceImageParagraph.allMatches(text)) {
        if (match.start > last) {
          output.write(await once(text.substring(last, match.start)));
        }
        output.write(match[0]!);
        last = match.end;
      }
      if (last < text.length) {
        output.write(await once(text.substring(last)));
      }
      return output.toString();
    } on Object {
      return null;
    }
  }

  static final _sourceImageParagraph = RegExp(
    r'^<!--image-->legado-image:[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+<!--image-->$'
    '|${InlineReview.marker.pattern}',
    multiLine: true,
  );

  /// 对段评/插图标记之外的文本执行变换（简繁转换、标点挤压等）。
  /// 标记里保存着书源动作脚本和 base64，不能被改写。
  static String mapUnprotectedText(
    String text,
    String Function(String part) transform,
  ) {
    if (!text.contains('<!--image-->legado-image:') &&
        !text.contains(InlineReview.prefix)) {
      return transform(text);
    }
    return text.splitMapJoin(
      _sourceImageParagraph,
      onMatch: (match) => match[0]!,
      onNonMatch: transform,
    );
  }

  static String applyTitle(
    String title,
    Iterable<ReplaceRule> rules, {
    required String bookTitle,
    required String origin,
  }) {
    // Legado 的 getDisplayTitle 先去掉标题里的换行，再跑净化规则与简繁转换。
    var value = title.replaceAll(RegExp(r'[\r\n]'), '');
    for (final rule in rules) {
      if (!rule.enabled ||
          !rule.scopeTitle ||
          !inScope(rule, bookTitle: bookTitle, origin: origin)) {
        continue;
      }
      final next = _apply(value, rule);
      if (next.trim().isNotEmpty) value = next;
    }
    return value;
  }

  /// 标题净化的异步版本。
  ///
  /// Legado 的 `getDisplayTitle()` 逐条规则执行，并且**只有结果非空白时才
  /// 采用**（标题被某条规则清空时保留上一步文本）。含 `@js:` 或 Java 专有
  /// 正则的标题规则在 Dart 侧无法完整执行，这里把整批标题交给原生，
  /// 仍按“每条规则后判空”的语义回填。
  static Future<String> applyTitleAsync(
    String title,
    Iterable<ReplaceRule> rules, {
    required String bookTitle,
    required String origin,
    String bookAuthor = '',
    String chapterUrl = '',
    String chapterTitle = '',
    int chapterIndex = 0,
  }) async {
    final values = await applyTitlesAsync(
      [title],
      rules,
      bookTitle: bookTitle,
      origin: origin,
      bookAuthor: bookAuthor,
      chapterUrl: chapterUrl,
      chapterTitle: chapterTitle,
      chapterIndex: chapterIndex,
    );
    return values.single;
  }

  static Future<List<String>> applyTitlesAsync(
    List<String> titles,
    Iterable<ReplaceRule> rules, {
    required String bookTitle,
    required String origin,
    String bookAuthor = '',
    String chapterUrl = '',
    String chapterTitle = '',
    int chapterIndex = 0,
  }) async {
    final active = rules
        .where(
          (rule) =>
              rule.enabled &&
              rule.scopeTitle &&
              inScope(rule, bookTitle: bookTitle, origin: origin),
        )
        .toList();
    final values = [
      for (final title in titles) title.replaceAll(RegExp(r'[\r\n]'), ''),
    ];
    if (active.isEmpty || values.isEmpty) return values;
    const transport = BookSourceTransport();
    for (final rule in active) {
      if (rule.needsNative) {
        List<String>? result;
        try {
          result = await transport.applyReplaceRulesBatch(
            texts: values,
            rules: [
              {
                'pattern': rule.pattern,
                'replacement': rule.replacement,
                'isRegex': rule.regex,
                'timeoutMillisecond': rule.timeoutMilliseconds,
              },
            ],
            bookTitle: bookTitle,
            bookAuthor: bookAuthor,
            origin: origin,
            chapterUrl: chapterUrl,
            chapterTitle: chapterTitle,
            chapterIndex: chapterIndex,
          );
        } on Object {
          // 旧构建/非 Android 平台没有原生通道，退回 Dart 可执行的部分。
          result = null;
        }
        if (result != null && result.length == values.length) {
          for (var i = 0; i < values.length; i++) {
            if (result[i].trim().isNotEmpty) values[i] = result[i];
          }
          continue;
        }
      }
      for (var i = 0; i < values.length; i++) {
        final next = _apply(values[i], rule);
        if (next.trim().isNotEmpty) values[i] = next;
      }
    }
    return values;
  }

  static String _apply(String text, ReplaceRule rule) {
    if (rule.pattern.isEmpty) return text;
    if (!rule.regex) return text.replaceAll(rule.pattern, rule.replacement);
    final compiled = LegadoRegex.resolve(rule.pattern);
    if (compiled == null) return text; // 无法翻译/编译：跳过，保持原文
    final scripted = rule.hasUnsupportedScriptReplacement;
    final jsReplacer = scripted ? _jsReplacer(rule) : null;
    if (scripted && jsReplacer == null) return text;
    final template = scripted
        ? null
        : ReplacementTemplate.compile(rule.replacement);
    final String result;
    try {
      result = text.replaceAllMapped(
        compiled.expression,
        (match) => scripted
            ? (jsReplacer!(match.group(0) ?? '') ?? (match.group(0) ?? ''))
            : template!.expand(match),
      );
    } on Object {
      return text;
    }
    return result;
  }

  // ───────────────────────── 内置 @js 替换的 Dart 等价实现 ─────────────────────────

  static final Map<String, String? Function(String)> _jsReplacerCache = {};
  static final Set<String> _jsReplacerMiss = {};

  static String? Function(String)? _jsReplacer(ReplaceRule rule) {
    if (_jsReplacerCache.containsKey(rule.id)) return _jsReplacerCache[rule.id];
    if (_jsReplacerMiss.contains(rule.id)) return null;
    final fn = _buildJsReplacer(rule);
    if (fn == null) {
      _jsReplacerMiss.add(rule.id);
    } else {
      _jsReplacerCache[rule.id] = fn;
    }
    return fn;
  }

  static String? Function(String)? _buildJsReplacer(ReplaceRule rule) {
    final js = rule.replacement;
    final literal = _parseJsMap(js);
    if (literal != null) return (match) => literal[match] ?? match;
    switch (rule.id) {
      case '1743211343045': // 🌈修正其它符号
        return _fixOtherSymbols;
      case '1619421126360': // 🌈补充换行(下)
        return _supplementNewline;
      case '1727417347231': // 🌈去除引号内汉字之间的换行
        return (m) => m.replaceFirst(RegExp(r'\n\s*'), '');
      case '2': // #02 全角字符#JS
        return (m) => _fw02[m] ?? _fullToHalf(m);
      case '1730564004405': // 🌈引号和换行错误
        return _quoteNewline;
      case '1723710206051': // 🌈修正英语符号
        return _englishSymbols;
      case '1716805642220': // 🌈认定为词语的处理
        return (m) => m.replaceFirst(RegExp(r'\r?\n\s{0,8}|~'), '');
      case '1669956418082': // 🌈全角字符转半角
        return _fullToHalf;
    }
    return null;
  }

  /// 解析 `zk = { … }` 形式或 `switch (result) { case "x":"y"; … }` 形式的映射表。
  static Map<String, String>? _parseJsMap(String js) {
    final map = <String, String>{};
    final block = RegExp(r'zk\s*=\s*\{([\s\S]*?)\}').firstMatch(js);
    if (block != null) {
      final entry = RegExp(
        r'''(?:'((?:[^'\\]|\\.)*)'|"((?:[^"\\]|\\.)*)"|([^\s:'"{}]+))\s*:\s*(?:'((?:[^'\\]|\\.)*)'|"((?:[^"\\]|\\.)*)")''',
      );
      for (final e in entry.allMatches(block.group(1)!)) {
        final k = _jsUnescape(e.group(1) ?? e.group(2) ?? e.group(3) ?? '');
        final v = _jsUnescape(e.group(4) ?? e.group(5) ?? '');
        if (k.isNotEmpty) map[k] = v;
      }
    } else {
      final cases = RegExp(
        r'''case\s*(['"])((?:(?!\1).)*)\1\s*:\s*(['"])((?:(?!\3).)*)\3''',
      );
      for (final e in cases.allMatches(js)) {
        final k = _jsUnescape(e.group(2) ?? '');
        final v = _jsUnescape(e.group(4) ?? '');
        if (k.isNotEmpty) map[k] = v;
      }
    }
    return map.isEmpty ? null : map;
  }

  static String _jsUnescape(String s) {
    final b = StringBuffer();
    var i = 0;
    while (i < s.length) {
      final c = s[i];
      if (c == r'\' && i + 1 < s.length) {
        final n = s[i + 1];
        switch (n) {
          case 'n':
            b.write('\n');
          case 'r':
            b.write('\r');
          case 't':
            b.write('\t');
          case r'\':
            b.write(r'\');
          case "'":
            b.write("'");
          case '"':
            b.write('"');
          case r'$':
            b.write(r'$');
          default:
            b.write(n);
        }
        i += 2;
      } else {
        b.write(c);
        i++;
      }
    }
    return b.toString();
  }

  static String _fullToHalf(String s) {
    final b = StringBuffer();
    for (final r in s.runes) {
      if (r >= 0xFF01 && r <= 0xFF5E) {
        b.writeCharCode(r - 0xFEE0);
      } else if (r == 0xFFE5) {
        b.write('¥');
      } else {
        b.writeCharCode(r);
      }
    }
    return b.toString();
  }

  static String? _fixOtherSymbols(String m) {
    var t = m.replaceFirst(RegExp(r'；$'), '：');
    t = t.replaceFirst(RegExp(r'^.\n.$', multiLine: true), '');
    return t;
  }

  static String? _supplementNewline(String m) {
    if (m.startsWith('：')) return '$m\n';
    var t = m.replaceFirstMapped(
      RegExp(r'([”」].{1,6}[说道问]。)(?![\n他她它“「])(?=[^\n]{9})'),
      (x) => '${x.group(1)}\n',
    );
    t = t.replaceFirst(RegExp(r'[”」][“「]'), '”\n“');
    return t;
  }

  static String? _quoteNewline(String m) {
    if (RegExp(r'^[“"”]').hasMatch(m)) {
      var i = 0;
      return m.replaceAllMapped(RegExp(r'[“"”]'), (x) {
        i++;
        return i == 1 ? '“' : (i == 2 ? '”' : x.group(0)!);
      });
    }
    if (RegExp(r"^['‘’]").hasMatch(m)) {
      var i = 0;
      return m.replaceAllMapped(RegExp(r"['‘’]"), (x) {
        i++;
        return i == 1 ? '‘' : (i == 2 ? '’' : x.group(0)!);
      });
    }
    if (RegExp(r'^\r?\n').hasMatch(m)) return '';
    if (RegExp(r'^[一-ꀀ\d，]').hasMatch(m)) {
      if (RegExp(r'简介|作者|第.{1,6}章|，[男女]，|不[过是]，$').hasMatch(m)) {
        return m;
      }
      return m.replaceFirst(RegExp(r'\n\s*'), '');
    }
    return null;
  }

  static String? _englishSymbols(String m) {
    var t = m.replaceAll(' ', '');
    final re = RegExp(
      r'[:?!。？！…~]|\.{3,7}|\.{1,2}…\.{1,2}|[“"][?!]["”]|[,?!;.:~]',
    );
    t = t.replaceAllMapped(re, (x) => _zkEnglish[x.group(0)!] ?? x.group(0)!);
    return t;
  }

  static const Map<String, String> _zkEnglish = {
    ',': '，',
    '?': '？',
    '!': '！',
    ';': '；',
    '.': '。',
    ':': '：',
    '~': '～',
    ':"': '：“',
    '?"': '？”',
    '!"': '！”',
    '。"': '。”',
    '？"': '？”',
    '！"': '！”',
    '…"': '…”',
    '..."': '…”',
    '...."': '…”',
    '....."': '……”',
    '......"': '……”',
    '...': '…',
    '....': '…',
    '.....': '……',
    '......': '……',
    '.......': '……',
    '.….': '……',
    '.…..': '……',
    '..….': '……',
    '..…..': '……',
    '~"': '~”',
    '"?"': '“？”',
    '“?"': '“？”',
    '"?”': '“？”',
    '“?”': '“？”',
    '"!"': '“！”',
    '“!"': '“！”',
    '"!”': '“！”',
    '“!”': '“！”',
  };

  static const Map<String, String> _fw02 = {
    '０': '0',
    '１': '1',
    '２': '2',
    '３': '3',
    '４': '4',
    '５': '5',
    '６': '6',
    '７': '7',
    '８': '8',
    '９': '9',
    'Ａ': 'A',
    'Ｂ': 'B',
    'Ｃ': 'C',
    'Ｄ': 'D',
    'Ｅ': 'E',
    'Ｆ': 'F',
    'Ｇ': 'G',
    'Ｈ': 'H',
    'Ｉ': 'I',
    'Ｊ': 'J',
    'Ｋ': 'K',
    'Ｌ': 'L',
    'Ｍ': 'M',
    'Ｎ': 'N',
    'Ｏ': 'O',
    'Ｐ': 'P',
    'Ｑ': 'Q',
    'Ｒ': 'R',
    'Ｓ': 'S',
    'Ｔ': 'T',
    'Ｕ': 'U',
    'Ｖ': 'V',
    'Ｗ': 'W',
    'Ｘ': 'X',
    'Ｙ': 'Y',
    'Ｚ': 'Z',
    'ａ': 'a',
    'ｂ': 'b',
    'ｃ': 'c',
    'ｄ': 'd',
    'ｅ': 'e',
    'ｆ': 'f',
    'ｇ': 'g',
    'ｈ': 'h',
    'ｉ': 'i',
    'ｊ': 'j',
    'ｋ': 'k',
    'ｌ': 'l',
    'ｍ': 'm',
    'ｎ': 'n',
    'ｏ': 'o',
    'ｐ': 'p',
    'ｑ': 'q',
    'ｒ': 'r',
    'ｓ': 's',
    'ｔ': 't',
    'ｕ': 'u',
    'ｖ': 'v',
    'ｗ': 'w',
    'ｘ': 'x',
    'ｙ': 'y',
    'ｚ': 'z',
    '＜': '<',
    '／': '/',
    '＞': '>',
    '［': '[',
    '］': ']',
    '｛': '{',
    '｝': '}',
    '＋': '+',
    '＝': '=',
    '＼': r'\',
    '＠': '@',
    '＃': '#',
    '％': '%',
    '＆': '&',
    '＄': r'$',
    '＾': '^',
    '￥': '¥',
    '～': '~',
    '(': '（',
    ')': '）',
    '､': '、',
    '｡': '。',
    '｢': '“',
    '｣': '”',
    '「': '“',
    '」': '”',
    '『': '‘',
    '』': '’',
    '．': 'ꔷ',
    '.': 'ꔷ',
    '∶': '：',
    '︰': '：',
  };
}
