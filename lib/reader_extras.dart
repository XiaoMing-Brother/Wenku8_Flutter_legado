import 'package:flutter/material.dart';
import 'app_ui.dart';
import 'reader_rule_paint.dart';
import 'replace_rules/legado_regex.dart';

/// Legado 的实体颜色是 Kotlin Int，导出 JSON 时可能带符号；
/// 本机也兼容十六进制字符串，统一还原成 Flutter 使用的 32 位无符号值。
int? _readerColor(Object? value) {
  if (value is num && value.isFinite) return value.toInt() & 0xffffffff;
  if (value is! String) return null;
  var text = value.trim();
  if (text.startsWith('#')) text = text.substring(1);
  if (text.startsWith('0x') || text.startsWith('0X')) {
    text = text.substring(2);
  }
  if (text.length != 6 && text.length != 8) return null;
  final parsed = int.tryParse(text, radix: 16);
  if (parsed == null) return null;
  return (text.length == 6 ? 0xff000000 | parsed : parsed) & 0xffffffff;
}

int? _readerColorJson(int? value) =>
    value == null ? null : (value & 0xffffffff).toSigned(32);

class ReaderEye {
  const ReaderEye({
    this.enabled = false,
    this.autoNight = false,
    this.schedule = false,
    this.intensity = 40,
    this.start = 1320,
    this.end = 420,
  });
  final bool enabled, autoNight, schedule;
  final int intensity, start, end;

  bool active(bool dark, int minute) {
    if (!(enabled || autoNight && dark) || intensity == 0) return false;
    if (!schedule || start == end) return true;
    return start < end
        ? minute >= start && minute < end
        : minute >= start || minute < end;
  }

  // 与 Legado EyeProtection 使用同一色温曲线，强度为零时直接旁路。
  List<double> get matrix {
    final t = (5500 - 2904 * intensity / 100).floor();
    final green = intensity == 0
        ? 1.0
        : -9.623533e-9 * t * t + 1.5304548e-4 * t + .39078277;
    final blue = intensity == 0
        ? 1.0
        : -1.8935904e-8 * t * t + 3.024122e-4 * t - .1986509;
    return [1, 0, 0, 0, 0, 0, green, 0, 0, 0, 0, 0, blue, 0, 0, 0, 0, 0, 1, 0];
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'autoNight': autoNight,
    'schedule': schedule,
    'intensity': intensity,
    'start': start,
    'end': end,
  };
  factory ReaderEye.fromJson(Map raw) {
    int value(String key, int fallback, int max) =>
        raw[key] is int ? (raw[key] as int).clamp(0, max) : fallback;
    return ReaderEye(
      enabled: raw['enabled'] == true,
      autoNight: raw['autoNight'] == true,
      schedule: raw['schedule'] == true,
      intensity: value('intensity', 40, 100),
      start: value('start', 1320, 1439),
      end: value('end', 420, 1439),
    );
  }
}

const readerSelectionLabels = {
  'copy': '复制',
  'bookmark': '书签',
  'dictionary': '词典',
  'replace': '替换',
  'illustrations': '插图',
  'underline': '划线',
  'highlight': '高亮规则',
  'find': '查找',
};

class ReaderMenuConfig {
  const ReaderMenuConfig({
    this.primary = const [
      'copy',
      'bookmark',
      'dictionary',
      'replace',
      'illustrations',
    ],
    this.more = const ['underline', 'highlight', 'find'],
    this.icons = true,
    this.expand = false,
  });
  final List<String> primary, more;
  final bool icons, expand;
  Map<String, dynamic> toJson() => {
    'primary': primary,
    'more': more,
    'icons': icons,
    'expand': expand,
  };
  factory ReaderMenuConfig.fromJson(Map raw) {
    final seen = <String>{};
    List<String> group(String key) => raw[key] is List
        ? [
            for (final id in raw[key])
              if (id is String &&
                  readerSelectionLabels.containsKey(id) &&
                  seen.add(id))
                id,
          ]
        : [];
    final primary = group('primary'), more = group('more');
    if (seen.isEmpty) return const ReaderMenuConfig();
    return ReaderMenuConfig(
      primary: primary,
      more: more,
      icons: raw['icons'] != false,
      expand: raw['expand'] == true,
    );
  }
}

class ReaderHighlightRule {
  ReaderHighlightRule({
    required this.name,
    required this.pattern,
    this.enabled = true,
    this.regex = false,
    this.scope = 0,
    this.background,
    this.nightBackground,
    this.nightInk,
    this.lineColor,
    this.nightLineColor,
    this.width = 1,
    this.ink = 0xffecac30,
    this.line = 0,
    bool bold = false,
    int? fontWeight,
    this.italic = false,
    this.fontSizeOffset = 0,
    this.borderColor,
    this.borderColorNight,
    this.borderWidth = 1,
    this.borderRadius = 4,
    this.underlineOffset = 2,
    this.underlineSvgPath,
    this.bgImage,
    this.bgImageFit = 0,
    this.bgImageScale = 1,
    this.manualNineSlice = true,
    this.npLeft = .1,
    this.npRight = .1,
    this.npTop = .1,
    this.npBottom = .1,
    this.bgLengthOffsetLeft = 0,
    this.bgLengthOffsetRight = 0,
    this.letterSpacingBefore = 0,
    this.letterSpacingAfter = 0,
    this.lineSpacingTop = 0,
    this.lineSpacingBottom = 0,
    this.fontPath,
  }) : fontWeight = switch (fontWeight ?? (bold ? 700 : 400)) {
         <= 300 => 300,
         >= 600 => 700,
         _ => 400,
       };
  final String name, pattern;
  final int scope, line;
  final int? background,
      ink,
      nightBackground,
      nightInk,
      lineColor,
      nightLineColor,
      borderColor,
      borderColorNight;
  final double width,
      borderWidth,
      borderRadius,
      underlineOffset,
      bgImageScale,
      npLeft,
      npRight,
      npTop,
      npBottom,
      bgLengthOffsetLeft,
      bgLengthOffsetRight,
      letterSpacingBefore,
      letterSpacingAfter,
      lineSpacingTop,
      lineSpacingBottom;
  final int fontSizeOffset, bgImageFit, fontWeight;
  final bool manualNineSlice;
  final String? underlineSvgPath, bgImage, fontPath;
  final bool enabled, regex, italic;
  bool get bold => fontWeight >= 600;
  late final Pattern matcher = regex
      ? LegadoRegex.resolve(pattern)?.expression ??
            RegExp(pattern, unicode: true)
      : pattern;
  static const scopes = ['全部', '标题', '正文'];
  static const lines = ['不加线', '实线', '虚线', '波浪线', '双下划线', '自定义线', '删除线', '荧光'];
  int? resolvedInk(bool night) => night ? nightInk ?? ink : ink;
  int? resolvedBackground(bool night) =>
      night ? nightBackground ?? background : background;
  int? resolvedLine(bool night) =>
      night ? nightLineColor ?? lineColor : lineColor;
  int? resolvedBorder(bool night) =>
      night ? borderColorNight ?? borderColor : borderColor;
  bool get paintsBackground =>
      bgImage != null || borderColor != null || borderColorNight != null;
  bool get paintsUnderline => line >= 1 && line <= 5;
  bool get affectsLayout =>
      fontSizeOffset != 0 ||
      fontWeight != 400 ||
      italic ||
      letterSpacingBefore != 0 ||
      letterSpacingAfter != 0 ||
      lineSpacingTop != 0 ||
      lineSpacingBottom != 0;
  TextStyle styleFor(bool night, {double? baseFontSize}) {
    final fg = resolvedInk(night);
    final bg = resolvedBackground(night);
    final stroke = resolvedLine(night);
    return TextStyle(
      color: fg == null ? null : Color(fg),
      // 命中字号是相对正文的偏移；竖排与页眉等未传基准字号的地方保持 null。
      fontSize: baseFontSize == null || fontSizeOffset == 0
          ? null
          : baseFontSize + fontSizeOffset,
      backgroundColor: line == 7
          ? Color(stroke ?? bg ?? 0xffecac30).withValues(alpha: .4)
          : bg == null
          ? null
          : Color(bg),
      fontWeight: switch (fontWeight) {
        300 => FontWeight.w300,
        700 => FontWeight.w700,
        _ => null,
      },
      fontStyle: italic ? FontStyle.italic : null,
      decoration: line == 0 || line == 7
          ? null
          : line == 6
          ? TextDecoration.lineThrough
          : TextDecoration.underline,
      decorationColor: stroke == null ? null : Color(stroke),
      decorationThickness: line == 0 ? null : width,
      decorationStyle: switch (line) {
        2 => TextDecorationStyle.dashed,
        3 => TextDecorationStyle.wavy,
        4 => TextDecorationStyle.double,
        _ => null,
      },
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'pattern': pattern,
    'enabled': enabled,
    'regex': regex,
    'targetScope': scope,
    'bgColor': _readerColorJson(background),
    'bgColorNight': _readerColorJson(nightBackground),
    'textColorNight': _readerColorJson(nightInk),
    'underlineColor': _readerColorJson(lineColor),
    'underlineColorNight': _readerColorJson(nightLineColor),
    'underlineWidth': width,
    'textColor': _readerColorJson(ink),
    'underlineMode': line,
    'fontWeight': fontWeight,
    'isItalic': italic,
    'fontSizeOffset': fontSizeOffset,
    'borderColor': _readerColorJson(borderColor),
    'borderColorNight': _readerColorJson(borderColorNight),
    'borderWidth': borderWidth,
    'borderRadius': borderRadius,
    'underlineOffset': underlineOffset,
    'underlineSvgPath': underlineSvgPath,
    'bgImage': bgImage,
    'bgImageFit': bgImageFit,
    'bgImageScale': bgImageScale,
    'manualNineSlice': manualNineSlice,
    'npLeft': npLeft,
    'npRight': npRight,
    'npTop': npTop,
    'npBottom': npBottom,
    'bgLengthOffsetLeft': bgLengthOffsetLeft,
    'bgLengthOffsetRight': bgLengthOffsetRight,
    'letterSpacingBefore': letterSpacingBefore,
    'letterSpacingAfter': letterSpacingAfter,
    'lineSpacingTop': lineSpacingTop,
    'lineSpacingBottom': lineSpacingBottom,
    'fontPath': fontPath,
  };
  factory ReaderHighlightRule.fromJson(Map raw) {
    final pattern = raw['pattern'];
    if (pattern is! String || pattern.trim().isEmpty || pattern.length > 512) {
      throw const FormatException('请填写 1–512 字的匹配内容');
    }
    final regex = raw['regex'] != false;
    if (regex) {
      if (RegExp(r'\)[+*{]|\\[1-9]').hasMatch(pattern)) {
        throw const FormatException('请避免量化分组或反向引用');
      }
      final problems = <String>[];
      final compiled = LegadoRegex.tryCompile(pattern, problems: problems);
      if (compiled == null) {
        throw FormatException(
          problems.isEmpty ? '正则表达式无法编译' : '表达式有误：${problems.first}',
        );
      }
      if (compiled.expression.hasMatch('')) {
        throw const FormatException('表达式不能匹配空字符串');
      }
    }
    final name = raw['name']?.toString().trim() ?? '';
    int number(String key, int fallback, int min, int max) {
      final value = raw[key];
      return value is num && value.isFinite
          ? value.toInt().clamp(min, max)
          : fallback;
    }
    double decimal(String key, double fallback, double min, double max) {
      final value = raw[key];
      return value is num && value.isFinite
          ? value.toDouble().clamp(min, max)
          : fallback;
    }
    String? text(String key) {
      final value = raw[key]?.toString().trim();
      return value == null || value.isEmpty ? null : value;
    }

    final width = raw['underlineWidth'];
    return ReaderHighlightRule(
      name: name.isEmpty ? pattern : name,
      pattern: pattern,
      regex: regex,
      enabled: raw['enabled'] != false,
      scope: number('targetScope', 0, 0, 2),
      // Legado 备份省略 null 字段。缺少背景色表示仅使用用户选择的其它样式。
      background: _readerColor(raw['bgColor']),
      ink: _readerColor(raw['textColor']),
      nightBackground: _readerColor(raw['bgColorNight']),
      nightInk: _readerColor(raw['textColorNight']),
      lineColor: _readerColor(raw['underlineColor']),
      nightLineColor: _readerColor(raw['underlineColorNight']),
      width: width is num && width.isFinite
          ? width.toDouble().clamp(.5, 10)
          : 1,
      line: number('underlineMode', 0, 0, 7),
      fontWeight: raw['fontWeight'] is num
          ? (raw['fontWeight'] as num).toInt()
          : 400,
      italic: raw['isItalic'] == true,
      fontSizeOffset: number('fontSizeOffset', 0, -10, 10),
      borderColor: _readerColor(raw['borderColor']),
      borderColorNight: _readerColor(raw['borderColorNight']),
      borderWidth: decimal('borderWidth', 1, 0, 20),
      borderRadius: decimal('borderRadius', 4, 0, 48),
      underlineOffset: decimal('underlineOffset', 2, 0, 24),
      underlineSvgPath: text('underlineSvgPath'),
      bgImage: text('bgImage'),
      bgImageFit: number('bgImageFit', 0, 0, 3),
      bgImageScale: decimal('bgImageScale', 1, .1, 10),
      manualNineSlice: raw['manualNineSlice'] != false,
      npLeft: decimal('npLeft', .1, 0, 1),
      npRight: decimal('npRight', .1, 0, 1),
      npTop: decimal('npTop', .1, 0, 1),
      npBottom: decimal('npBottom', .1, 0, 1),
      bgLengthOffsetLeft: decimal('bgLengthOffsetLeft', 0, -48, 48),
      bgLengthOffsetRight: decimal('bgLengthOffsetRight', 0, -48, 48),
      letterSpacingBefore: decimal('letterSpacingBefore', 0, 0, 24),
      letterSpacingAfter: decimal('letterSpacingAfter', 0, 0, 24),
      lineSpacingTop: decimal('lineSpacingTop', 0, 0, 24),
      lineSpacingBottom: decimal('lineSpacingBottom', 0, 0, 24),
      fontPath: text('fontPath'),
    );
  }
}

typedef RuleHit = ({
  int start,
  int end,
  ReaderHighlightRule rule,
  bool continuesBefore,
  bool continuesAfter,
});
List<RuleHit> readerRuleHits(
  String text,
  List<ReaderHighlightRule> rules, {
  bool title = false,
  int start = 0,
  int? length,
}) {
  final end = start + (length ?? text.length);
  final hits = <RuleHit>[];
  for (final rule in rules) {
    if (!rule.enabled || rule.scope == (title ? 2 : 1)) continue;
    for (final match in rule.matcher.allMatches(text)) {
      if (match.start >= end) break;
      if (match.end <= start || match.end == match.start) continue;
      final matchStart = match.start.clamp(start, end);
      final matchEnd = match.end.clamp(start, end);
      if (matchEnd <= matchStart) continue;
      hits.add((
        start: matchStart - start,
        end: matchEnd - start,
        rule: rule,
        continuesBefore: match.start < start,
        continuesAfter: match.end > end,
      ));
      if (hits.length >= 1024) return hits;
    }
  }
  return hits;
}

RuleHit? readerRuleAt(List<RuleHit> hits, int start, int end) => hits
    .where((hit) => hit.start <= start && hit.end >= end)
    .firstOrNull;

/// 命中字距只挂在命中前一个字和命中最后一个字之后，不拉宽整个关键词。
Set<int> readerRuleBoundaries(String text, List<RuleHit> hits) {
  final boundaries = <int>{0, text.length};
  if (hits.isEmpty) return boundaries;
  final graphemes = <(int, int)>[];
  var offset = 0;
  for (final glyph in text.characters) {
    final end = offset + glyph.length;
    graphemes.add((offset, end));
    offset = end;
  }
  for (final hit in hits) {
    boundaries
      ..add(hit.start)
      ..add(hit.end);
    if (hit.rule.letterSpacingBefore != 0 &&
        hit.start > 0 &&
        !hit.continuesBefore) {
      boundaries.add(
        graphemes
                .where((g) => g.$2 == hit.start)
                .firstOrNull
                ?.$1 ??
            hit.start,
      );
    }
    if (hit.rule.letterSpacingAfter != 0 &&
        hit.end > hit.start &&
        !hit.continuesAfter) {
      boundaries.add(
        graphemes
                .where((g) => g.$2 == hit.end)
                .firstOrNull
                ?.$1 ??
            hit.end,
      );
    }
  }
  return boundaries;
}

double readerRuleLetterSpacingAfter(
  String text,
  List<RuleHit> hits,
  int start,
  int end,
) {
  if (end <= start) return 0;
  final value = text.substring(start, end);
  if (value.characters.length != 1) return 0;
  var spacing = 0.0;
  for (final hit in hits) {
    if (hit.end == end && hit.start < end && !hit.continuesAfter) {
      spacing += hit.rule.letterSpacingAfter;
    }
    if (hit.start == end && hit.end > end && !hit.continuesBefore) {
      spacing += hit.rule.letterSpacingBefore;
    }
  }
  return spacing;
}

class ReaderExtras {
  const ReaderExtras({
    this.eye = const ReaderEye(),
    this.menu = const ReaderMenuConfig(),
    this.rules = const [],
  });
  final ReaderEye eye;
  final ReaderMenuConfig menu;
  final List<ReaderHighlightRule> rules;
  ReaderExtras copyWith({
    ReaderEye? eye,
    ReaderMenuConfig? menu,
    List<ReaderHighlightRule>? rules,
  }) => ReaderExtras(
    eye: eye ?? this.eye,
    menu: menu ?? this.menu,
    rules: rules ?? this.rules,
  );
  Map<String, dynamic> toJson() => {
    'eye': eye.toJson(),
    'menu': menu.toJson(),
    'rules': [for (final rule in rules) rule.toJson()],
  };
  factory ReaderExtras.fromJson(Object? raw) {
    if (raw is! Map) return const ReaderExtras();
    final rules = <ReaderHighlightRule>[];
    if (raw['rules'] is List) {
      for (final rule in raw['rules']) {
        if (rule is! Map) continue;
        try {
          rules.add(ReaderHighlightRule.fromJson(rule));
        } on Object {
          continue;
        }
      }
    }
    return ReaderExtras(
      eye: raw['eye'] is Map
          ? ReaderEye.fromJson(raw['eye'])
          : const ReaderEye(),
      menu: raw['menu'] is Map
          ? ReaderMenuConfig.fromJson(raw['menu'])
          : const ReaderMenuConfig(),
      rules: rules,
    );
  }
}

class ReaderRulesScope extends InheritedWidget {
  const ReaderRulesScope({
    super.key,
    required this.rules,
    this.night = false,
    required super.child,
  });
  final List<ReaderHighlightRule> rules;
  final bool night;
  static ReaderRulesScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReaderRulesScope>();
  static List<ReaderHighlightRule> of(BuildContext context) =>
      maybeOf(context)?.rules ?? const [];
  static bool nightOf(BuildContext context) =>
      maybeOf(context)?.night ??
      Theme.of(context).brightness == Brightness.dark;
  @override
  bool updateShouldNotify(ReaderRulesScope oldWidget) =>
      rules != oldWidget.rules || night != oldWidget.night;
}

class ReaderRuleTitle extends StatelessWidget {
  const ReaderRuleTitle(
    this.title, {
    super.key,
    this.maxLines,
    this.overflow,
    required this.textAlign,
    required this.style,
  });
  final String title;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign textAlign;
  final TextStyle style;
  @override
  Widget build(BuildContext context) {
    final text = appText(context, title);
    final scope = ReaderRulesScope.maybeOf(context);
    final hits = readerRuleHits(text, scope?.rules ?? const [], title: true);
    if (hits.isEmpty) {
      return AppText(
        title,
        maxLines: maxLines,
        overflow: overflow,
        textAlign: textAlign,
        style: style,
      );
    }
    final night =
        scope?.night ?? Theme.of(context).brightness == Brightness.dark;
    final effectiveStyle = DefaultTextStyle.of(context).style.merge(style);
    final points = readerRuleBoundaries(text, hits).toList()..sort();
    final spans = <InlineSpan>[];
    for (var i = 0; i + 1 < points.length; i++) {
      final start = points[i], end = points[i + 1];
      if (end <= start) continue;
      final hit = readerRuleAt(hits, start, end);
      final spacing = readerRuleLetterSpacingAfter(text, hits, start, end);
      final ruleStyle = hit == null
          ? const TextStyle()
          : readerRuleRenderStyle(
              hit.rule,
              night,
              baseFontSize: effectiveStyle.fontSize,
              baseLineHeight: effectiveStyle.height ?? 1.72,
            );
      spans.add(
        TextSpan(
          text: text.substring(start, end),
          style: spacing == 0
              ? ruleStyle
              : ruleStyle.copyWith(letterSpacing: spacing),
        ),
      );
    }
    final span = TextSpan(style: effectiveStyle, children: spans);
    final rendered = Text.rich(
      span,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
    );
    final painted = [
      for (final hit in hits)
        if (hit.rule.paintsBackground || hit.rule.paintsUnderline)
          ReaderRulePaintRange(hit.start, hit.end, hit.rule),
    ];
    if (painted.isEmpty) return rendered;
    return ReaderRuleDecoration(
      style: effectiveStyle,
      ranges: painted,
      night: night,
      child: rendered,
    );
  }
}
