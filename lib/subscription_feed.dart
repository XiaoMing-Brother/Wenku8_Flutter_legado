import 'dart:convert';
import 'dart:io';

import 'package:html/parser.dart' as html;
import 'package:xml/xml.dart';

typedef SubscriptionFeed = ({String title, List<SubscriptionArticle> articles});
typedef SubscriptionArticle = ({
  String title,
  String summary,
  String image,
  String published,
  Uri? link,
});
Uri? subscriptionUri(String input) {
  final uri = Uri.tryParse(input.trim());
  if (uri == null ||
      (uri.scheme != 'https' && uri.scheme != 'http') ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  return uri.removeFragment();
}

Future<SubscriptionFeed> fetchSubscriptionFeed(
  Uri uri, {
  Map<String, String> headers = const {},
}) async {
  const timeout = Duration(seconds: 20);
  final client = HttpClient()..connectionTimeout = timeout;
  try {
    return await (() async {
      final request = await client.getUrl(uri);
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/rss+xml, application/atom+xml, application/xml, text/xml, */*;q=0.1',
      );
      for (final entry in headers.entries) {
        request.headers.set(entry.key, entry.value);
      }
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw FormatException('订阅源返回 HTTP ${response.statusCode}');
      }
      const maxBytes = 4 * 1024 * 1024;
      final bytes = <int>[];
      await for (final chunk in response) {
        if (bytes.length + chunk.length > maxBytes) {
          throw const FormatException('订阅源内容超过 4 MB');
        }
        bytes.addAll(chunk);
      }
      final responseUri = response.redirects.fold(
        uri,
        (url, redirect) => url.resolveUri(redirect.location),
      );
      if (subscriptionUri(responseUri.toString()) == null) {
        throw const FormatException('订阅重定向地址无效');
      }
      final encoding =
          Encoding.getByName(response.headers.contentType?.charset) ?? utf8;
      final feed = parseSubscriptionFeed(encoding.decode(bytes), responseUri);
      final rewrite =
          response.headers.value('x-content-location') ??
          response.headers.value('content-location');
      final contentLocation = rewrite == null
          ? responseUri
          : responseUri.resolve(rewrite);
      return (
        title: feed.title,
        articles: [
          for (final article in feed.articles)
            (
              title: article.title,
              summary: article.summary,
              image: article.image,
              published: article.published,
              link: article.link == null
                  ? null
                  : contentLocation.resolveUri(article.link!),
            ),
        ],
      );
    })().timeout(timeout);
  } finally {
    client.close(force: true);
  }
}

SubscriptionFeed parseSubscriptionFeed(String source, Uri base) {
  final XmlElement root;
  try {
    final document = XmlDocument.parse(source);
    if (document.children.any((node) => node is XmlDoctype)) {
      throw const FormatException('订阅源包含不支持的文档类型声明');
    }
    root = document.rootElement;
  } on XmlException {
    throw const FormatException('订阅地址未返回有效的 RSS 或 Atom 内容');
  }

  final atom = root.name.local == 'feed';
  final channel = switch (root.name.local) {
    'feed' => root,
    'rss' => _element(root, 'channel'),
    _ => null,
  };
  if (channel == null) {
    throw const FormatException('订阅地址未返回有效的 RSS 或 Atom 内容');
  }

  final title = _element(channel, 'title')?.innerText.trim() ?? '';
  final entries = _elements(channel, atom ? 'entry' : 'item');
  final articles = [
    for (final entry in entries.take(200)) _parseArticle(entry, atom, base),
  ];
  return (title: title.isEmpty ? base.host : title, articles: articles);
}

SubscriptionArticle _parseArticle(XmlElement entry, bool atom, Uri base) {
  final title = _element(entry, 'title')?.innerText.trim() ?? '';
  final content = atom
      ? _element(entry, 'content') ?? _element(entry, 'summary')
      : _element(entry, 'encoded') ??
            _element(entry, 'content') ??
            _element(entry, 'description');
  final markup = content?.innerText ?? '';
  final fragment = html.parseFragment(markup);
  final summary = fragment.text?.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
  final rawImage = fragment.querySelector('img')?.attributes['src'] ?? '';
  var image = _resolveUri(base, rawImage)?.toString() ?? '';
  Uri? link;
  for (final candidate in _elements(entry, 'link')) {
    final relation = candidate.getAttribute('rel');

    final value =
        (atom ? candidate.getAttribute('href') ?? '' : candidate.innerText)
            .trim();
    final reference = value.isEmpty ? null : Uri.tryParse(value);
    if (reference == null) continue;
    final resolved = base.resolveUri(reference);
    if (atom && relation != null && relation != 'alternate') {
      if (relation == 'enclosure' &&
          subscriptionUri(resolved.toString()) != null) {
        final type = candidate.getAttribute('type') ?? '';
        if (image.isEmpty && type.startsWith('image/')) {
          image = resolved.toString();
        }
      }
      continue;
    }
    if (subscriptionUri(resolved.toString()) != null) {
      link = resolved;
      break;
    }
  }
  if (!atom && (image.isEmpty || link == null)) {
    for (final enclosure in _elements(entry, 'enclosure')) {
      final value = enclosure.getAttribute('url') ?? '';
      final resolved = _resolveUri(base, value);
      if (resolved == null) continue;
      final type = enclosure.getAttribute('type') ?? '';
      if (image.isEmpty && type.startsWith('image/')) {
        image = resolved.toString();
      }
      if (link == null &&
          (type.startsWith('audio/') || type.startsWith('video/'))) {
        link = resolved;
      }
    }
    final media = _elements(
      entry,
      'thumbnail',
    ).followedBy(_elements(entry, 'content'));
    for (final item in media) {
      if (image.isEmpty) {
        final value =
            item.getAttribute('url') ?? item.getAttribute('href') ?? '';
        image = _resolveUri(base, value)?.toString() ?? '';
      }
    }
  }
  final published = atom
      ? _element(entry, 'published')?.innerText.trim() ??
            _element(entry, 'updated')?.innerText.trim() ??
            ''
      : _element(entry, 'pubDate')?.innerText.trim() ??
            _element(entry, 'date')?.innerText.trim() ??
            '';
  return (
    title: title.isEmpty ? '未命名文章' : title,
    summary: summary,
    image: image,
    published: published,
    link: link,
  );
}

Uri? _resolveUri(Uri base, String value) {
  final reference = value.trim().isEmpty ? null : Uri.tryParse(value.trim());
  if (reference == null) return null;
  final resolved = base.resolveUri(reference);
  return subscriptionUri(resolved.toString()) == null ? null : resolved;
}

Iterable<XmlElement> _elements(XmlElement parent, String name) =>
    parent.childElements.where((element) => element.name.local == name);

XmlElement? _element(XmlElement parent, String name) =>
    _elements(parent, name).firstOrNull;
