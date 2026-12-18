import 'dart:convert';
import 'dart:io';

import 'subscription_source.dart';

export 'subscription_source.dart'
    show legadoSubscriptionCategories, usesLegadoSubscriptionEngine;

typedef LegadoSubscriptionImport = ({
  List<SubscriptionSource> sources,
  List<({String name, String reason})> skipped,
  List<String> remoteUrls,
});

/// 解析 Legado 订阅源 JSON（数组、单个对象或 `sourceUrls` 远程索引）。
///
/// 与 Legado 的 `RssSourceImporter` 保持一致：
/// - 数组按顺序逐条解析；
/// - 对象带 `sourceUrls` 时返回远程索引地址，由 [loadLegadoSubscriptions] 拉取；
/// - 单个对象直接作为一条订阅源。
LegadoSubscriptionImport parseLegadoSubscriptions(String text) {
  final trimmed = text.replaceFirst('\uFEFF', '').trim();
  if (trimmed.isEmpty) throw const FormatException('订阅源内容为空');
  final Object? document;
  try {
    document = jsonDecode(trimmed);
  } on FormatException {
    throw const FormatException('请选择 Legado 导出的订阅源 JSON 文件');
  }

  if (document is Map<String, dynamic>) {
    final urls = document['sourceUrls'];
    if (urls is List) {
      final remote = [
        for (final value in urls)
          if (value is String && value.trim().isNotEmpty) value.trim(),
      ];
      if (remote.isEmpty) {
        throw const FormatException('远程订阅源索引为空');
      }
      return (sources: const [], skipped: const [], remoteUrls: remote);
    }
  }
  final entries = switch (document) {
    List<Object?> items => items,
    Map<String, dynamic> item => [item],
    _ => throw const FormatException('未检测到 Legado 订阅源数据'),
  };
  if (entries.isEmpty) throw const FormatException('文件中没有 Legado 订阅源');

  final sources = <Uri, SubscriptionSource>{};
  final skipped = <({String name, String reason})>[];
  for (final (index, entry) in entries.indexed) {
    if (entry is! Map) {
      skipped.add((name: '第 ${index + 1} 条', reason: '不是订阅源对象'));
      continue;
    }
    final source = SubscriptionSource.fromLegado({
      for (final item in entry.entries) '${item.key}': item.value,
    });
    final uri = source.uri;
    final name = source.title;
    final reason = switch (source) {
      _ when uri == null => '订阅地址无效',
      _ when source.isAudioVideo => '视频或音频订阅源暂不支持',
      _ when sources.containsKey(uri) => '订阅地址重复',
      _ => null,
    };
    if (reason != null) {
      skipped.add((name: name, reason: reason));
      continue;
    }
    sources[uri!] = source;
  }
  return (
    sources: sources.values.toList(),
    skipped: skipped,
    remoteUrls: const <String>[],
  );
}

/// 读取 Legado 订阅源：支持本地 JSON、网络 JSON 以及 `sourceUrls` 远程索引。
Future<LegadoSubscriptionImport> loadLegadoSubscriptions(
  String input, {
  Future<String> Function(String url)? fetch,
}) async {
  final text = input.replaceFirst('\uFEFF', '').trim();
  if (text.isEmpty) throw const FormatException('订阅源内容为空');
  final download = fetch ?? fetchLegadoSourceText;
  final isUrl =
      (text.startsWith('http://') || text.startsWith('https://')) &&
      !text.contains('\n');
  final body = isUrl
      ? await download(text.replaceFirst(RegExp(r'#requestWithoutUA$'), ''))
      : text;
  final parsed = parseLegadoSubscriptions(body);
  if (parsed.remoteUrls.isEmpty) return parsed;

  final sources = <Uri, SubscriptionSource>{};
  final skipped = <({String name, String reason})>[...parsed.skipped];
  final visited = <String>{};
  for (final rawUrl in parsed.remoteUrls) {
    final url = rawUrl.replaceFirst(RegExp(r'#requestWithoutUA$'), '').trim();
    if (!visited.add(url)) continue;
    try {
      final remote = parseLegadoSubscriptions(await download(url));
      for (final source in remote.sources) {
        final uri = source.uri;
        if (uri == null) continue;
        if (sources.containsKey(uri)) {
          skipped.add((name: source.title, reason: '订阅地址重复'));
          continue;
        }
        sources[uri] = source;
      }
      skipped.addAll(remote.skipped);
    } on Object catch (error) {
      skipped.add((name: url, reason: '远程索引读取失败：${_errorMessage(error)}'));
    }
  }
  return (
    sources: sources.values.toList(),
    skipped: skipped,
    remoteUrls: const <String>[],
  );
}

/// 读取 Legado 订阅源 JSON；与 Legado 一样跟随重定向并限制 16 MB。
Future<String> fetchLegadoSourceText(String input) async {
  final uri = Uri.tryParse(input.trim());
  if (uri == null ||
      (uri.scheme != 'http' && uri.scheme != 'https') ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    throw const FormatException('订阅源地址无效');
  }
  const timeout = Duration(seconds: 20);
  const maxBytes = 16 * 1024 * 1024;
  final client = HttpClient()..connectionTimeout = timeout;
  try {
    return await (() async {
      final request = await client.getUrl(uri);
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/json, text/plain, */*',
      );
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36',
      );
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw FormatException('订阅源返回 HTTP ${response.statusCode}');
      }
      final bytes = <int>[];
      await for (final chunk in response) {
        if (bytes.length + chunk.length > maxBytes) {
          throw const FormatException('订阅源内容超过 16 MB');
        }
        bytes.addAll(chunk);
      }
      return utf8.decode(bytes, allowMalformed: true);
    })().timeout(timeout);
  } finally {
    client.close(force: true);
  }
}

String _errorMessage(Object error) => switch (error) {
  FormatException(:final message) => message,
  _ => '$error',
};
