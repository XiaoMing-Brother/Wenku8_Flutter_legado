import 'dart:convert';

/// 书源正文里的段评气泡。
///
/// Legado 把气泡看成一张「带 JSON 选项的图片」：`src` 后面直接拼
/// `,{"style":"TEXT","click":"..."}`。不同书源的选项大小写、动作键
/// （`click`/`pclick`/`js`）和点击函数都不一样，这里统一归一化：
///
/// * `count` 用于是否显示气泡与无障碍文案；
/// * `label` 保留书源画在 SVG 里的原文（`99+`、`1.2万`）；
/// * `action` 保存原始点击脚本，点击时交给原生引擎执行，和 Legado 一样
///   复用书源的 `jsLib`、变量与登录态；
/// * `webPlatform` 只服务旧的内置 `showFqCmt/showQmCmt/showQdCmt` 映射。
class InlineReview {
  const InlineReview(
    this.book,
    this.chapter,
    this.paragraph,
    this.version,
    this.count, {
    this.label,
    this.webPlatform,
    this.action = '',
    this.actionKind = '',
    this.src = '',
    this.color,
  });

  final String book, chapter, version;
  final int paragraph;
  final int? count;
  final String? label;
  final String? webPlatform;
  final String action;
  final String actionKind;
  final String src;
  final String? color;

  String get displayText {
    final value = (label ?? count?.toString() ?? '').trim();
    return value.isEmpty ? '评' : value;
  }

  /// 书源气泡本身是一张 SVG（`ml;base64,...`）。这里取出原始标记，
  /// 布局按它的 viewBox 计算比例，渲染交给原生 SVG 引擎，保证形状与
  /// Legado 看到的完全一致。
  String? get svgMarkup {
    final value = src.trim();
    if (!value.toLowerCase().startsWith('data:')) return null;
    final comma = value.indexOf(',');
    if (comma < 0) return null;
    final header = value.substring(0, comma).toLowerCase();
    if (!header.contains('svg')) return null;
    final optionAt = value.lastIndexOf(',{');
    final payload = value
        .substring(comma + 1, optionAt < 0 ? value.length : optionAt)
        .trim();
    if (payload.isEmpty) return null;
    try {
      final bytes = header.contains(';base64')
          ? base64.decode(base64.normalize(payload))
          : utf8.encode(Uri.decodeComponent(payload));
      return utf8.decode(bytes, allowMalformed: true);
    } on Object {
      return null;
    }
  }

  /// 气泡宽高比；没有可解析的 SVG 时返回 0，调用方继续用文字估算。
  double get bubbleAspect {
    final markup = svgMarkup;
    if (markup == null) return 0;
    final viewBox = RegExp(
      r'''viewBox\s*=\s*["']([^"']+)["']''',
      caseSensitive: false,
    ).firstMatch(markup)?[1]?.trim();
    var width = 0.0, height = 0.0;
    if (viewBox != null) {
      final parts = viewBox.split(RegExp(r'[\s,]+'));
      if (parts.length == 4) {
        width = double.tryParse(parts[2]) ?? 0;
        height = double.tryParse(parts[3]) ?? 0;
      }
    }
    if (width <= 0 || height <= 0) {
      width =
          double.tryParse(
            RegExp(
                  r'''\bwidth\s*=\s*["']([\d.]+)''',
                  caseSensitive: false,
                ).firstMatch(markup)?[1] ??
                '',
          ) ??
          0;
      height =
          double.tryParse(
            RegExp(
                  r'''\bheight\s*=\s*["']([\d.]+)''',
                  caseSensitive: false,
                ).firstMatch(markup)?[1] ??
                '',
          ) ??
          0;
    }
    if (width <= 0 || height <= 0) return 0;
    return (width / height).clamp(.35, 8.0);
  }

  static const prefix = '<!--fq-review:';
  static const _v2Prefix = 'v2:';

  /// 同时匹配旧版数字标记和 v2 的 base64 标记，供正文解析与净化保护使用。
  static final marker = RegExp(r'<!--fq-review:([^>]{1,131072})-->');

  static final _legacy = RegExp(
    r'^(\d{1,24}):(\d{1,24}):(\d{1,9}):(\d{1,24}):(\d{1,9}|x)(?::(fq|qm|qd))?$',
  );

  String encode() {
    final data = <String, Object>{
      'b': book,
      'c': chapter,
      'p': paragraph,
      'v': version,
      if (count != null) 'n': count!,
      if (label != null && label!.isNotEmpty) 'l': label!,
      if (webPlatform != null) 'w': webPlatform!,
      if (action.isNotEmpty) 'a': action,
      if (actionKind.isNotEmpty) 'ak': actionKind,
      if (src.isNotEmpty) 's': src,
      if (color != null && color!.isNotEmpty) 'k': color!,
    };
    final payload = base64Url
        .encode(utf8.encode(jsonEncode(data)))
        .replaceAll('=', '');
    return '$prefix$_v2Prefix$payload-->';
  }

  static InlineReview? fromMarker(RegExpMatch match) {
    final payload = match[1] ?? '';
    if (payload.startsWith(_v2Prefix)) {
      return _fromV2(payload.substring(_v2Prefix.length));
    }
    final legacy = _legacy.firstMatch(payload);
    if (legacy == null) return null;
    return InlineReview(
      legacy[1]!,
      legacy[2]!,
      int.parse(legacy[3]!),
      legacy[4]!,
      int.tryParse(legacy[5]!),
      webPlatform: legacy[6],
      label: legacy[5] == 'x' ? null : legacy[5],
    );
  }

  static InlineReview? _fromV2(String payload) {
    try {
      final value = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(payload))),
      );
      if (value is! Map) return null;
      final label = value['l'];
      return InlineReview(
        '${value['b'] ?? ''}',
        '${value['c'] ?? ''}',
        value['p'] is int ? value['p'] as int : int.tryParse('${value['p']}') ?? 0,
        '${value['v'] ?? '0'}',
        value['n'] is int ? value['n'] as int : int.tryParse('${value['n']}'),
        label: label is String && label.isNotEmpty ? label : null,
        webPlatform: value['w'] is String ? value['w'] as String : null,
        action: value['a'] is String ? value['a'] as String : '',
        actionKind: value['ak'] is String ? value['ak'] as String : '',
        src: value['s'] is String ? value['s'] as String : '',
        color: value['k'] is String ? value['k'] as String : null,
      );
    } on FormatException {
      return null;
    }
  }

  /// 取标签属性；书源会混用单双引号、属性顺序与换行，这里不假设 `src` 在第一位。
  static String attribute(String tag, String name) {
    // `data-src` 里的 src 不能当作 src 属性匹配。
    final match = RegExp(
      r'''(?<![-A-Za-z0-9_])''' +
          name +
          r'''\s*=\s*(?:"([^"]*)"|'([^']*)')''',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(tag);
    if (match == null) return '';
    return (match[1] ?? match[2] ?? '').trim();
  }

  /// 取完整的 `src`（含尾部的 `,{...}` 选项）。书源把 JSON 直接拼进属性，
  /// 常规 HTML 属性解析会在 JSON 的引号处截断，正文转换需要完整值。
  ///
  /// 懒加载站点把真实地址放在 `data-src` / `data-original` 等属性里，
  /// 优先返回带选项或气泡地址的那一个，其次按懒加载属性回退到 `src`。
  static String sourceOf(String tag) {
    const names = [
      'src',
      'data-src',
      'data-original',
      'data-lazy-src',
      'data-original-src',
      'data-url',
    ];
    final values = <String, String>{
      for (final name in names) name: _srcValue(tag, name),
    };
    bool bubble(String value) {
      final text = value.toLowerCase();
      return text.startsWith('dp:') ||
          text.startsWith('bubble://') ||
          value.contains(',{');
    }

    for (final name in names) {
      final value = values[name]!;
      if (value.isNotEmpty && bubble(value)) return value;
    }
    for (final name in const [
      'data-src',
      'data-original',
      'data-lazy-src',
      'data-original-src',
      'src',
      'data-url',
    ]) {
      final value = values[name]!;
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  /// 全角括号、全角引号、中文逗号在书源里很常见（尤其是 起点 分支），
  /// 统一折成 ASCII 后再匹配旧版函数；执行脚本时仍保留原文。
  static String normalizeScript(String value) {
    var text = value
        .replaceAll('\uFF08', '(')
        .replaceAll('\uFF09', ')')
        .replaceAll('\uFF0C', ',')
        .replaceAll('\uFF1B', ';')
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .replaceAll('\u3000', ' ');
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static final _action = RegExp(
    r'^fqOpenReviewPayload\("([A-Za-z0-9+/=]+)",\s*java\)$',
  );
  static final _webAction = RegExp(
    r"^show(Fq|Qm|Qd)Cmt\s*\(\s*'(\d{1,24})'\s*,\s*'(\d{1,24})'\s*,\s*'(\d{1,9})'\s*,"
    r"\s*(?:'(\d{1,24})'\s*,\s*)?'\d{1,24}'\s*\)$",
  );
  static final _id = RegExp(r'^\d{1,24}$');
  static final _paragraph = RegExp(r'^\d{1,9}$');
  static final _svgLabel = RegExp(
    r'<text\b[^>]*>\s*([^<]{1,16})\s*</text>',
    caseSensitive: false,
  );

  static const _textTypes = {
    'qd',
    'fq',
    'fqpl',
    'fanqie',
    'qm',
    'qimao',
    'cmt',
    'comment',
    'comments',
    'review',
    'paragraph',
    'paragraphcomment',
  };

  static const _clickMarkers = [
    'showcmt(',
    'showcomment(',
    'showfqcmt(',
    'showqmcmt(',
    'showqdcmt(',
    'showfanqiecomment',
    'fqopenreviewpayload',
    'getzp(',
    'paragraph',
    '段评',
  ];

  static InlineReview? fromImage(String tag) {
    // 起点/番茄 的段评 SVG 有十几 KB，留足余量但防止异常内容拖垮解析。
    if (tag.length > 262144) return null;
    final src = sourceOf(tag);
    if (src.isEmpty) return null;
    if (src.toLowerCase().startsWith('dp:') ||
        src.toLowerCase().startsWith('bubble://')) {
      return _fromNative(src);
    }

    final options = _options(src);
    if (options.isEmpty) return null;
    final style = _opt(options, const ['style']).toLowerCase();
    final type = _opt(options, const ['type']).toLowerCase();
    final actionEntry = _optEntry(options, const [
      'pclick',
      'click',
      'js',
      'script',
      'onclick',
    ]);
    final action = actionEntry?.value ?? '';
    final normalized = normalizeScript(action).toLowerCase();
    final isBubble =
        _textTypes.contains(type) ||
        _clickMarkers.any(normalized.contains) ||
        src.toLowerCase().contains('paragraph');
    if (!isBubble) return null;
    // Legado 的段评图标约定是文字嵌入；没有 style 的旧书源同样按气泡处理。
    if (style.isNotEmpty && style != 'text') return null;

    final label = _labelOf(src, options);
    final count = _parseCount(label);
    final web = _webAction.firstMatch(normalizeScript(action));
    var platform = web?[1]?.toLowerCase();
    var book = '', chapter = '', version = '0';
    var paragraph = 0;
    if (web != null) {
      final declared = _opt(options, const ['type']).toLowerCase();
      if (declared.isNotEmpty && declared != platform) platform = null;
      if (platform != null && (platform == 'fq') == (web[5] == null)) {
        platform = null;
      }
    }
    if (platform != null && web != null) {
      book = web[2]!;
      chapter = web[3]!;
      paragraph = int.parse(web[4]!);
      version = web[5] ?? '0';
    } else {
      final payload = _action.firstMatch(normalizeScript(action));
      if (payload != null) {
        final decoded = _payloadIds(payload[1]!);
        if (decoded != null) {
          book = decoded.$1;
          chapter = decoded.$2;
          paragraph = decoded.$3;
          version = decoded.$4;
        }
      }
    }
    return InlineReview(
      book,
      chapter,
      paragraph,
      version,
      count,
      label: label,
      webPlatform: platform,
      action: action,
      actionKind: actionEntry?.key ?? '',
      src: src,
      color: _opt(options, const ['displaycolor', 'color']),
    );
  }

  static (String, String, int, String)? _payloadIds(String encoded) {
    try {
      final value = jsonDecode(utf8.decode(base64.decode(encoded)));
      if (value is! Map || value['kind'] != 'paragraph') return null;
      final book = '${value['bookId']}';
      final chapter = '${value['chapterId']}';
      final version = '${value['version']}';
      final paragraph = '${value['paragraph']}';
      if (!_id.hasMatch(book) ||
          !_id.hasMatch(chapter) ||
          !_id.hasMatch(version) ||
          !_paragraph.hasMatch(paragraph)) {
        return null;
      }
      return (book, chapter, int.parse(paragraph), version);
    } on Object {
      return null;
    }
  }

  /// Legado 原生气泡：`dp:<数量>,{…}`；也接受 `bubble://` 软件气泡地址。
  static InlineReview? _fromNative(String src) {
    if (src.toLowerCase().startsWith('bubble://')) {
      final query = Uri.tryParse(src)?.queryParameters ?? const {};
      final label = (query['displayText'] ?? query['num'] ?? '').trim();
      return InlineReview(
        '',
        '',
        0,
        '0',
        _parseCount(label),
        label: label.isEmpty ? null : label,
        action: (query['click'] ?? '').trim(),
        actionKind: 'click',
        src: src,
        color: (query['displayColor'] ?? query['color'])?.trim(),
      );
    }
    final body = src.substring(3);
    final comma = body.indexOf(',{');
    final head = (comma < 0 ? body : body.substring(0, comma)).trim();
    final optionsText = comma < 0 ? '' : body.substring(comma + 1).trim();
    var options = const <String, Object>{};
    if (optionsText.isNotEmpty) {
      try {
        final decoded = jsonDecode(optionsText);
        if (decoded is Map) {
          options = {
            for (final entry in decoded.entries)
              '${entry.key}'.toLowerCase(): entry.value ?? '',
          };
        }
      } on FormatException {
        options = const {};
      }
    }
    final label = _opt(options, const [
      'displaytext',
      'num',
      'count',
      'text',
      'label',
      'reviewcount',
    ]).ifEmpty(head);
    final actionEntry = _optEntry(options, const [
      'pclick',
      'click',
      'js',
      'onclick',
    ]);
    return InlineReview(
      '',
      '',
      0,
      '0',
      _parseCount(head.isEmpty ? label : head),
      label: label.isEmpty ? null : label,
      action: actionEntry?.value ?? '',
      actionKind: actionEntry?.key ?? '',
      src: src,
      color: _opt(options, const ['displaycolor', 'color']),
    );
  }

  /// 书源把 JSON 直接拼在 `src` 里（`src="…,{"style":"TEXT"}"`），属性值本身
  /// 含引号，不能当合法属性解析：从 `src=` 之后整体取到标签结尾，再按选项
  /// 的最后一个 `}` 收尾。
  static String _srcValue(String tag, [String name = 'src']) {
    final attr = attribute(tag, name);
    final at = RegExp(
      r'''(?<![-A-Za-z0-9_])''' + name + r'''\s*=\s*''',
      caseSensitive: false,
    ).firstMatch(tag);
    if (at == null) return attr;
    var rest = tag.substring(at.end).trimLeft();
    if (rest.startsWith('"') || rest.startsWith("'")) {
      rest = rest.substring(1);
    }
    rest = rest.replaceFirst(RegExp(r'''\s*/?>\s*$'''), '').trim();
    final optionAt = rest.indexOf(',{');
    if (optionAt >= 0) {
      final end = rest.lastIndexOf('}');
      return end > optionAt ? rest.substring(0, end + 1) : rest;
    }
    final quote = rest.indexOf(RegExp(r'''["']'''));
    return (quote >= 0 ? rest.substring(0, quote) : rest).trim();
  }

  static Map<String, Object> _options(String src) {
    final at = src.lastIndexOf(',{');
    if (at < 0) return const {};
    var text = src.substring(at + 1).trim();
    if (!text.endsWith('}')) {
      final end = text.lastIndexOf('}');
      if (end < 0) return const {};
      text = text.substring(0, end + 1);
    }
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) {
        return {
          for (final entry in decoded.entries)
            '${entry.key}'.toLowerCase(): entry.value ?? '',
        };
      }
    } on FormatException {
      // 书源 JSON 偶尔带未转义换行；下面按 key/value 宽松提取。
    }
    final values = <String, Object>{};
    for (final match in RegExp(
      r'''["']([A-Za-z0-9_]+)["']\s*:\s*("(?:\\.|[^"])*"|'(?:\\.|[^'])*'|[^,}]+)''',
    ).allMatches(text)) {
      var value = match[2]!.trim();
      if (value.length >= 2 &&
          ((value.startsWith('"') && value.endsWith('"')) ||
              (value.startsWith("'") && value.endsWith("'")))) {
        value = value.substring(1, value.length - 1);
      }
      values[match[1]!.toLowerCase()] = value;
    }
    return values;
  }

  static String _opt(Map<String, Object> values, List<String> names) {
    for (final name in names) {
      final value = values[name];
      if (value != null && '$value'.trim().isNotEmpty) return '$value'.trim();
    }
    return '';
  }

  static MapEntry<String, String>? _optEntry(
    Map<String, Object> values,
    List<String> names,
  ) {
    for (final name in names) {
      final value = values[name];
      if (value != null && '$value'.trim().isNotEmpty) {
        return MapEntry(name, '$value'.trim());
      }
    }
    return null;
  }

  static String? _labelOf(String src, Map<String, Object> options) {
    final explicit = _opt(options, const [
      'displaytext',
      'num',
      'count',
      'text',
      'label',
      'reviewcount',
    ]);
    if (explicit.isNotEmpty) return explicit;
    final comma = src.indexOf(',');
    if (comma < 0) return null;
    final optionAt = src.lastIndexOf(',{');
    final payload = src.substring(
      comma + 1,
      optionAt < 0 ? src.length : optionAt,
    ).trim();
    if (payload.isEmpty) return null;
    final data = src.substring(0, comma).toLowerCase();
    try {
      final markup = data.contains('base64')
          ? utf8.decode(base64.decode(base64.normalize(payload)))
          : Uri.decodeComponent(payload);
      final label = _svgLabel.firstMatch(markup)?[1]?.trim();
      return label == null || label.isEmpty ? null : label;
    } on Object {
      return null;
    }
  }

  static int? _parseCount(String? value) {
    final text = (value ?? '').trim().replaceAll('+', '');
    if (text.isEmpty || text == '评') return null;
    final direct = int.tryParse(text);
    if (direct != null) return direct;
    final match = RegExp(
      r'^(\d+(?:\.\d+)?)\s*(亿|万|w|W|k|K|千)?$',
    ).firstMatch(text);
    if (match == null) return null;
    final number = double.tryParse(match[1]!);
    if (number == null) return null;
    final scale = switch (match[2]) {
      '亿' => 100000000.0,
      '万' || 'w' || 'W' => 10000.0,
      'k' || 'K' || '千' => 1000.0,
      _ => 1.0,
    };
    return (number * scale).round();
  }

  Uri? webUrl(String jsLib) {
    final (function, path, query) = switch (webPlatform) {
      'fq' => (
        'showFqCmt',
        '/fqdlpl.php',
        {
          'item_id': (r'${cid}', chapter),
          'book_id': (r'${bid}', book),
          'para': (r'${para}', '$paragraph'),
          'version': (r'${version}', version),
        },
      ),
      'qm' => (
        'showQmCmt',
        '/qmdlpl.php',
        {
          'book_id': (r'${bid}', book),
          'chapter_id': (r'${cid}', chapter),
          'paragraph_id': (r'${para}', '$paragraph'),
        },
      ),
      'qd' => (
        'showQdCmt',
        '/qddp.php',
        {
          'bookId': (r'${bid}', book),
          'chapterId': (r'${cid}', chapter),
          'paragraphId': (r'${para}', '$paragraph'),
        },
      ),
      _ => ('', '', const <String, (String, String)>{}),
    };
    if (function.isEmpty) return null;
    final declaration = RegExp(
      '\\bfunction\\s+$function'
      r'\s*\([^)]*\)\s*\{\s*(?:let|const|var)\s+u\s*=\s*`([^`\r\n]+)`',
    ).firstMatch(jsLib)?[1];
    if (declaration == null) return null;
    final expectedQuery = [
      for (final entry in query.entries) '${entry.key}=${entry.value.$1}',
      r'ms=${this.ms()}',
    ].join('&');
    final suffix = '$path?$expectedQuery';
    if (!declaration.endsWith(suffix)) return null;
    final origin = declaration.substring(0, declaration.length - suffix.length);
    if (!_webOrigin.hasMatch(origin)) return null;
    final uri = Uri.tryParse('$origin$path');
    if (uri == null || !uri.hasAuthority) return null;
    return uri.replace(
      queryParameters: {
        for (final entry in query.entries) entry.key: entry.value.$2,
        'ms': '6',
      },
    );
  }

  static final _webOrigin = RegExp(
    r'^https?://(?:[a-zA-Z0-9.-]+|\[[0-9a-fA-F:]+\])(?::[0-9]{1,5})?$',
  );
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
