import '../replace_rules/legado_regex.dart';
import 'txt_toc_rule.dart';

enum TxtTocHeading { none, volume, chapter }

/// 用 Legado 的 Java/Kotlin 正则语义编译 TXT 目录表达式。
///
/// Legado 使用 `Regex(pattern, RegexOption.MULTILINE)`：默认区分大小写、
/// `^`/`$` 按行匹配。内联 flag、`\Q…\E`、`\p{…}`、POSIX 类等写法由
/// [LegadoRegex] 翻译成 Dart 能执行的等价表达式。
RegExp compileTxtTocRegExp(String source) {
  final problems = <String>[];
  final compiled = LegadoRegex.tryCompile('(?m)$source', problems: problems);
  if (compiled != null) return compiled.expression;
  final reason = problems.isEmpty ? '' : '：${problems.join('；')}';
  throw FormatException('表达式不受当前正则引擎支持$reason');
}

/// 返回原始 pattern 编译失败的说明；可用时返回 null。
String? txtTocPatternError(String source) {
  final problems = <String>[];
  final compiled = LegadoRegex.tryCompile('(?m)$source', problems: problems);
  if (compiled != null) return null;
  if (problems.isEmpty) return '表达式不受当前正则引擎支持';
  return '表达式不受当前正则引擎支持：${problems.join('；')}';
}

class TxtTocCompiledRule {
  TxtTocCompiledRule._(this.chapter, this.volume);

  final RegExp chapter;
  final RegExp? volume;

  factory TxtTocCompiledRule.compile(TxtTocRule rule) => TxtTocCompiledRule._(
    compileTxtTocRegExp(rule.chapterRule),
    rule.volumeRule.trim().isEmpty
        ? null
        : compileTxtTocRegExp(rule.volumeRule),
  );

  /// 与 Legado 的 `TextFile.analyze` 一致：先由章节表达式命中标题，
  /// 再把 `volumeRule` 作用在这段命中的标题上判断是否分卷。
  ///
  /// 前导换行让 look-behind 规则拥有和 Legado 扫描整份文件时相同的行边界。
  TxtTocHeading classify(String line) {
    if (line.trim().isEmpty) return TxtTocHeading.none;
    final match = chapter.firstMatch('\n$line');
    final title = match?.group(0) ?? '';
    if (title.trim().isEmpty) return TxtTocHeading.none;
    final volumePattern = volume;
    if (volumePattern != null && volumePattern.hasMatch(title)) {
      return TxtTocHeading.volume;
    }
    return TxtTocHeading.chapter;
  }
}

String? txtTocRulePatternError(TxtTocRule rule) {
  return txtTocPatternError(rule.chapterRule) ??
      (rule.volumeRule.trim().isEmpty
          ? null
          : txtTocPatternError(rule.volumeRule));
}

List<({int index, String text, TxtTocHeading heading})> testTxtTocRule(
  TxtTocRule rule,
  String sample,
) {
  final compiled = TxtTocCompiledRule.compile(rule);
  final lines = sample
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .split('\n');
  final result = <({int index, String text, TxtTocHeading heading})>[];
  for (final (index, line) in lines.indexed) {
    final heading = compiled.classify(line);
    if (heading != TxtTocHeading.none) {
      result.add((index: index + 1, text: line.trim(), heading: heading));
    }
  }
  return result;
}

/// Legado's heuristic: require at least two chapter-like matches and ignore
/// matches less than 1000 characters apart. This prevents a rule that matches
/// every line from beating a real chapter pattern. Ties prefer the lower
/// `serialNumber`.
TxtTocRule? selectTxtTocRule(
  Iterable<TxtTocRule> rules,
  String sample, {
  int minChapterMatches = 2,
  int minGap = 1000,
}) {
  final candidates = rules.where((rule) => rule.enabled).toList()
    ..sort((a, b) {
      final order = a.serialNumber.compareTo(b.serialNumber);
      return order != 0 ? order : a.id.compareTo(b.id);
    });
  var maxMatches = minChapterMatches;
  TxtTocRule? best;
  for (final rule in candidates.reversed) {
    final RegExp chapter;
    try {
      chapter = compileTxtTocRegExp(rule.chapterRule);
    } on FormatException {
      continue;
    }
    final matches = countTxtTocChapterMatches(
      chapter,
      '\n$sample',
      minGap: minGap,
    );
    if (matches >= maxMatches) {
      maxMatches = matches;
      best = rule;
    }
  }
  return best;
}

int countTxtTocChapterMatches(
  RegExp chapter,
  String sample, {
  int minGap = 1000,
}) {
  var start = 0;
  var count = 0;
  for (final match in chapter.allMatches(sample)) {
    if (match.start == match.end) continue;
    if (start == 0 || match.start - start > minGap) {
      count++;
      start = match.end;
    }
  }
  return count;
}
