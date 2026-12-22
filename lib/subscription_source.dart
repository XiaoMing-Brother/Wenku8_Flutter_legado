import 'dart:convert';

import 'subscription_feed.dart';

/// Legado RSS 订阅源。
///
/// [raw] 保留导入文件中的全部字段（包括本应用还不认识的字段），导出时可以
/// 原样回到 Legado；这里只提供常用字段的视图，不裁剪数据。
class SubscriptionSource {
  SubscriptionSource._(Map<String, dynamic> raw)
    : raw = Map<String, dynamic>.unmodifiable(raw);

  final Map<String, dynamic> raw;

  factory SubscriptionSource.fromLegado(Map<String, dynamic> value) {
    final raw = <String, dynamic>{
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
    _mergeInlineRules(raw);
    final address = raw['sourceUrl']?.toString().trim() ?? '';
    raw['sourceUrl'] =
        Uri.tryParse(address)?.removeFragment().toString() ?? address;
    raw['sourceName'] = '${raw['sourceName'] ?? ''}'.trim();
    raw['sourceGroup'] = raw['sourceGroup'] is String
        ? (raw['sourceGroup'] as String).trim()
        : '';
    raw['sourceComment'] = raw['sourceComment'] is String
        ? raw['sourceComment'] as String
        : '';
    raw['type'] = _intValue(raw['type']);
    raw['customOrder'] = _intValue(raw['customOrder']);
    raw['lastUpdateTime'] = _intValue(raw['lastUpdateTime']);
    raw.putIfAbsent('enabled', () => true);
    return SubscriptionSource._(raw);
  }

  factory SubscriptionSource.url(Uri uri, String title) =>
      SubscriptionSource.fromLegado({
        'sourceUrl': uri.toString(),
        'sourceName': title.trim().isEmpty ? uri.host : title.trim(),
        'sourceGroup': '',
        'enabled': true,
        'type': 0,
      });

  static SubscriptionSource? tryFromStorage(Object? value) {
    if (value is Map) {
      final source = SubscriptionSource.fromLegado({
        for (final entry in value.entries) '${entry.key}': entry.value,
      });
      return source.uri == null ? null : source;
    }
    if (value is String) {
      final uri = subscriptionUri(value);
      return uri == null ? null : SubscriptionSource.url(uri, '');
    }
    return null;
  }

  String get address => '${raw['sourceUrl'] ?? ''}'.trim();

  Uri? get uri => subscriptionUri(address);

  String get title {
    final name = '${raw['sourceName'] ?? ''}'.trim();
    return name.isEmpty ? (uri?.host ?? address) : name;
  }

  String get icon => '${raw['sourceIcon'] ?? ''}'.trim();

  String get comment => '${raw['sourceComment'] ?? ''}'.trim();

  /// Legado 的 `sourceGroup` 允许用逗号分隔多个分组。
  List<String> get groups {
    final value = '${raw['sourceGroup'] ?? ''}'.trim();
    if (value.isEmpty) return const [];
    return List.unmodifiable(
      value
          .split(RegExp(r'[,;，；]'))
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toSet(),
    );
  }

  String get groupLabel => groups.join(' / ');

  /// RSS 源类型：0 网页、1 图片、2 视频（音频同样使用 2）。
  int get type => _intValue(raw['type']);

  bool get isAudioVideo => type == 2;

  /// Legado 的整页订阅源：点击后直接在网页视图打开，不解析文章列表。
  bool get singleUrl {
    final value = raw['singleUrl'];
    if (value is bool) return value;
    return '${value ?? ''}'.trim().toLowerCase() == 'true';
  }

  /// 整页订阅源的目标地址；`sortUrl` 里的 `名称::地址` 取地址部分。
  Uri? get singleUrlTarget {
    var value = address;
    final sort = '${raw['sortUrl'] ?? ''}'.trim();
    final lower = sort.toLowerCase();
    if (sort.isNotEmpty &&
        !lower.startsWith('<js>') &&
        !lower.startsWith('@js:')) {
      final separator = sort.indexOf('::');
      value = separator >= 0 ? sort.substring(separator + 2).trim() : sort;
    }
    return subscriptionUri(value);
  }

  bool get enabled {
    final value = raw['enabled'];
    if (value is bool) return value;
    if (value == null) return true;
    final text = '$value'.trim().toLowerCase();
    return text != 'false' && text != '0' && text != 'null';
  }

  int get order => _intValue(raw['customOrder']);

  int get lastUpdateTime => _intValue(raw['lastUpdateTime']);

  String get loginUrl => '${raw['loginUrl'] ?? ''}'.trim();

  bool get needsLogin {
    if (loginUrl.isNotEmpty) return true;
    final value = '${raw['loginUi'] ?? ''}'.trim();
    return value.isNotEmpty &&
        value != '[]' &&
        value != '{}' &&
        value.toLowerCase() != 'null';
  }

  /// 是否必须交给 Android 的 Legado 规则引擎执行。
  bool get usesRuleEngine => usesLegadoSubscriptionEngine(raw);

  Map<String, dynamic> toJson() => Map<String, dynamic>.from(raw);

  SubscriptionSource copyWith({
    String? title,
    List<String>? groups,
    String? icon,
    String? comment,
    bool? enabled,
    int? order,
  }) {
    final next = Map<String, dynamic>.from(raw);
    if (title != null) next['sourceName'] = title.trim();
    if (groups != null) {
      next['sourceGroup'] = groups
          .map((group) => group.trim())
          .where((group) => group.isNotEmpty)
          .toSet()
          .join(',');
    }
    if (icon != null) next['sourceIcon'] = icon.trim();
    if (comment != null) next['sourceComment'] = comment.trim();
    if (enabled != null) next['enabled'] = enabled;
    if (order != null) next['customOrder'] = order;
    return SubscriptionSource._(next);
  }

  /// `sourceUrl` 里内联的规则 JSON（`url,{...}`）合并回字段，避免规则丢失。
  static void _mergeInlineRules(Map<String, dynamic> raw) {
    final address = '${raw['sourceUrl'] ?? ''}';
    final match = RegExp(r'\s*,\s*(?=\{)').firstMatch(address);
    if (match == null) return;
    final Object? decoded;
    try {
      decoded = jsonDecode(address.substring(match.end));
    } on FormatException {
      return;
    }
    if (decoded is! Map) return;
    raw['sourceUrl'] = address.substring(0, match.start).trim();
    for (final entry in decoded.entries) {
      final key = '${entry.key}';
      if (key == 'sourceUrl' || key == 'sourceName' || key == 'sourceGroup') {
        continue;
      }
      final current = raw[key];
      if (current == null || (current is String && current.trim().isEmpty)) {
        raw[key] = entry.value;
      }
    }
  }
}

int _intValue(Object? value) {
  if (value is int) return value;
  return int.tryParse('${value ?? ''}'.trim()) ?? 0;
}

bool usesLegadoSubscriptionEngine(Map<String, dynamic> source) =>
    const [
      'ruleArticles',
      'ruleTitle',
      'ruleDescription',
      'ruleImage',
      'ruleLink',
      'rulePubDate',
      'ruleContent',
      'ruleNextPage',
      'searchUrl',
      'loginUrl',
      'loginUi',
      'coverDecodeJs',
      'sourceRegex',
      'contentWhitelist',
      'contentBlacklist',
      'shouldOverrideUrlLoading',
      'style',
      'injectJs',
      'preloadJs',
      'startHtml',
      'startStyle',
      'startJs',
      'header',
      'charset',
      'loginCheckJs',
    ].any((key) => '${source[key] ?? ''}'.trim().isNotEmpty) ||
    '${source['sourceUrl'] ?? ''}'.contains(RegExp(r'\s*,\s*\{')) ||
    '${source['sortUrl'] ?? ''}'.trimLeft().startsWith('@js:') ||
    '${source['sortUrl'] ?? ''}'.trimLeft().toLowerCase().startsWith('<js>');

List<({String title, String url})> legadoSubscriptionCategories(String value) {
  if (RegExp(
    r'^(?:@js:|<js>)',
    caseSensitive: false,
  ).hasMatch(value.trimLeft())) {
    return const [];
  }
  return [
    for (final part in value.split(RegExp(r'(?:&&|\r?\n)+')))
      if (part.indexOf('::') case final separator when separator >= 0)
        if (part.substring(separator + 2).trim() case final url
            when url.isNotEmpty)
          (title: part.substring(0, separator).trim(), url: url),
  ];
}
