import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'subscription_source.dart';

const subscriptionSourcesPreferenceKey = 'subscription.sources.v2';
const legacySubscriptionSourcesPreferenceKey = 'subscription.sources.v1';

class SubscriptionSourceImportResult {
  const SubscriptionSourceImportResult({
    required this.added,
    required this.updated,
  });

  final int added;
  final int updated;

  int get total => added + updated;
}

/// 订阅源在本机的统一读写入口，供订阅页与备份导入共用。
class SubscriptionSourceStore {
  SubscriptionSourceStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  Future<List<SubscriptionSource>> load() async {
    final current = await _preferences.getString(
      subscriptionSourcesPreferenceKey,
    );
    if (current != null) {
      final decoded = jsonDecode(current);
      if (decoded is! List) throw const FormatException('订阅数据格式错误');
      return [
        for (final row in decoded) ?SubscriptionSource.tryFromStorage(row),
      ];
    }
    final legacy = await _preferences.getString(
      legacySubscriptionSourcesPreferenceKey,
    );
    if (legacy == null) return const [];
    final migrated = _migrateLegacySources(legacy);
    await _preferences.setString(
      subscriptionSourcesPreferenceKey,
      _encodeSources(migrated),
    );
    return migrated;
  }

  Future<List<SubscriptionSource>> save(
    Iterable<SubscriptionSource> values,
  ) async {
    final ordered = <SubscriptionSource>[];
    final seen = <Uri>{};
    for (final source in values) {
      final uri = source.uri;
      if (uri == null || !seen.add(uri)) continue;
      ordered.add(source.copyWith(order: ordered.length + 1));
    }
    await _preferences.setString(
      subscriptionSourcesPreferenceKey,
      _encodeSources(ordered),
    );
    return List.unmodifiable(ordered);
  }

  Future<SubscriptionSourceImportResult> importSources(
    Iterable<SubscriptionSource> incoming,
  ) async {
    final merged = <Uri, SubscriptionSource>{};
    for (final source in await load()) {
      final uri = source.uri;
      if (uri != null) merged[uri] = source;
    }
    var added = 0;
    var updated = 0;
    for (final source in incoming) {
      final uri = source.uri;
      if (uri == null) continue;
      final current = merged[uri];
      if (current == null) {
        added++;
        merged[uri] = source;
        continue;
      }
      updated++;
      merged[uri] = source.copyWith(
        enabled: current.enabled,
        order: current.order,
      );
    }
    await save(merged.values);
    return SubscriptionSourceImportResult(added: added, updated: updated);
  }

  /// 旧版本把订阅源存成 `{uri: {title, legadoSource}}`，这里无损迁移。
  List<SubscriptionSource> _migrateLegacySources(String raw) {
    final decoded = jsonDecode(raw);
    final entries = switch (decoded) {
      Map<String, dynamic> map => map.entries,
      List<Object?> list => [
        for (final row in list.whereType<Map>())
          MapEntry('${row['uri'] ?? ''}', row),
      ],
      _ => throw const FormatException('订阅数据格式错误'),
    };
    final result = <SubscriptionSource>[];
    for (final entry in entries) {
      final row = entry.value is Map
          ? <String, dynamic>{
              for (final item in (entry.value as Map).entries)
                '${item.key}': item.value,
            }
          : <String, dynamic>{'uri': entry.key, 'title': entry.value};
      final config = row['legadoSource'] is Map
          ? <String, dynamic>{
              for (final item in (row['legadoSource'] as Map).entries)
                '${item.key}': item.value,
            }
          : <String, dynamic>{};
      if ('${config['sourceUrl'] ?? ''}'.trim().isEmpty) {
        config['sourceUrl'] = row['uri'] ?? entry.key;
      }
      if ('${config['sourceName'] ?? ''}'.trim().isEmpty) {
        config['sourceName'] = row['title'] ?? '';
      }
      final source = SubscriptionSource.tryFromStorage(config);
      if (source != null) result.add(source);
    }
    return result;
  }

  String _encodeSources(Iterable<SubscriptionSource> sources) =>
      jsonEncode([for (final source in sources) source.toJson()]);
}
