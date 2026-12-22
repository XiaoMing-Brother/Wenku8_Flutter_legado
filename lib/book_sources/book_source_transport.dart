import 'package:flutter/services.dart';

import 'book_source.dart';

class BookSourceEngineUnavailable implements Exception {
  const BookSourceEngineUnavailable();

  @override
  String toString() => '当前构建未接入 Android 书源引擎';
}

class BookSourceSearchPage {
  const BookSourceSearchPage({required this.items, required this.hasMore});

  final List<Map<String, Object?>> items;
  final bool hasMore;
}

class BookSourceImageAction {
  const BookSourceImageAction({
    this.url = '',
    this.html = '',
    this.title = '',
    this.message = '',
    this.paid = false,
  });

  final String url;

  /// 书源用 `showBrowser(url, html)` 直接给的内嵌页面。
  final String html;
  final String title;
  final String message;
  final bool paid;
}

/// Stable boundary to the Android Legado engine. Rule fields are never
/// interpreted on the Flutter side.
class BookSourceTransport {
  const BookSourceTransport({
    BookSource? draft,
    this.channel = const MethodChannel('org.mewx.wenku8/book_sources'),
  }) : _draft = draft;

  final BookSource? _draft;

  static const channelName = 'org.mewx.wenku8/book_sources';
  final MethodChannel channel;

  Future<bool> available() async {
    try {
      return await channel.invokeMethod<bool>('available') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> upsertSource(BookSource source) =>
      _invoke<void>('upsertSource', {'source': source.toJson()});

  Future<void> upsertTransientRssSource(Map<String, dynamic> source) =>
      _invoke<void>('upsertTransientRssSource', {'source': source});

  Future<List<({String title, String url})>> loadRssCategories({
    required String sourceKey,
    required String requestUrl,
  }) async {
    final value = await _invoke<List<Object?>>('loadRssCategories', {
      'sourceKey': sourceKey,
      'requestUrl': requestUrl,
    });
    return [
      for (final row in value ?? const <Object?>[])
        if (row is Map)
          (title: '${row['title'] ?? ''}', url: '${row['url'] ?? ''}'),
    ];
  }

  Future<Map<String, Object?>> loadRssArticles({
    required String sourceKey,
    required String requestUrl,
    required Map<String, dynamic> rule,
    required int page,
  }) async {
    final result = await _invoke<Map<Object?, Object?>>('loadRssArticles', {
      'sourceKey': sourceKey,
      'requestUrl': requestUrl,
      'rule': rule,
      'page': page,
    });
    return result == null ? const {} : _stringMap(result);
  }

  Future<Map<String, Object?>> loadRssArticleContent({
    required String sourceKey,
    required String url,
    required String title,
    required Map<String, dynamic> rule,
  }) async {
    final result = await _invoke<Map<Object?, Object?>>(
      'loadRssArticleContent',
      {'sourceKey': sourceKey, 'url': url, 'title': title, 'rule': rule},
    );
    return result == null ? const {} : _stringMap(result);
  }

  /// 执行正文图片（段评气泡）点击脚本：脚本看不到 UI，只把
  /// `java.startBrowser/openUrl/showBrowser` 的目标地址带回来。
  Future<BookSourceImageAction> imageAction({
    required String sourceKey,
    required String action,
    String actionKind = '',
    String? readerAction,
    required String src,
    required String bookUrl,
    required String chapterUrl,
    String bookTitle = '',
    String bookAuthor = '',
    String chapterTitle = '',
    int chapterIndex = 0,
  }) async {
    final value = await _invoke<Map<Object?, Object?>>(
      readerAction == null ? 'imageAction' : 'readerAction',
      {
        'readerAction': ?readerAction,
        'sourceKey': sourceKey,
        'action': action,
        'actionKind': actionKind,
        'src': src,
        'bookUrl': bookUrl,
        'chapterUrl': chapterUrl,
        'bookTitle': bookTitle,
        'bookAuthor': bookAuthor,
        'chapterTitle': chapterTitle,
        'chapterIndex': chapterIndex,
      },
    );
    if (value == null) return const BookSourceImageAction();
    return BookSourceImageAction(
      paid: value['paid'] == true,
      url: '${value['url'] ?? ''}'.trim(),
      html: '${value['html'] ?? ''}',
      title: '${value['title'] ?? ''}'.trim(),
      message: '${value['message'] ?? ''}'.trim(),
    );
  }

  /// 把书源的 SVG 气泡栅格化为 PNG，交给正文里的气泡槽位显示。
  Future<Uint8List?> renderBubble({
    required String src,
    required int width,
    required int height,
  }) async {
    if (src.isEmpty || width <= 0 || height <= 0) return null;
    try {
      return await channel.invokeMethod<Uint8List>('renderBubble', {
        'src': src,
        'width': width,
        'height': height,
      });
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// 让原生 Rhino 执行净化规则里的 `@js:` 替换，语义与 Legado 一致。
  Future<String?> applyReplaceRules({
    void Function(int, String)? trace,
    required String text,
    required List<Map<String, Object?>> rules,
    String bookTitle = '',
    String bookAuthor = '',
    String origin = '',
    String chapterUrl = '',
    String chapterTitle = '',
    int chapterIndex = 0,
  }) async {
    final value = await _invoke<Map<Object?, Object?>>('applyReplaceRules', {
      'text': text,
      'rules': rules,
      'bookTitle': bookTitle,
      'bookAuthor': bookAuthor,
      'origin': origin,
      'chapterUrl': chapterUrl,
      'chapterTitle': chapterTitle,
      'chapterIndex': chapterIndex,
    });
    if (value?['trace'] case final Map info) {
      trace?.call(info['hits'] as int? ?? 0, info['error'] as String? ?? '');
    }
    final result = value?['text'];
    return result is String ? result : null;
  }

  /// 批量版本：整本书的章节标题一次过原生，避免目录刷新时几百次通道往返。
  Future<List<String>?> applyReplaceRulesBatch({
    required List<String> texts,
    required List<Map<String, Object?>> rules,
    String bookTitle = '',
    String bookAuthor = '',
    String origin = '',
    String chapterUrl = '',
    String chapterTitle = '',
    int chapterIndex = 0,
  }) async {
    final value =
        await _invoke<Map<Object?, Object?>>('applyReplaceRulesBatch', {
          'texts': texts,
          'rules': rules,
          'bookTitle': bookTitle,
          'bookAuthor': bookAuthor,
          'origin': origin,
          'chapterUrl': chapterUrl,
          'chapterTitle': chapterTitle,
          'chapterIndex': chapterIndex,
        });
    final result = value?['texts'];
    return result is List
        ? [for (final item in result) item is String ? item : '${item ?? ''}']
        : null;
  }

  Future<void> removeSource(String sourceKey) =>
      _invoke<void>('removeSource', {'sourceKey': sourceKey});

  Future<void> removeTransientSource(String sourceKey) =>
      _invoke<void>('removeTransientSource', {'sourceKey': sourceKey});

  Future<void> cancelSearches() async {
    try {
      await channel.invokeMethod<void>('cancelSearches');
    } on MissingPluginException {
      // Older builds do not expose cancellation; the request timeout still
      // releases their native worker threads.
    } on PlatformException {
      // Cancellation is best-effort and must never block a new search.
    }
  }

  Future<BookSourceSearchPage> search({
    required String sourceKey,
    required String keyword,
    required int page,
  }) async {
    final value = await _invoke<Map<Object?, Object?>>('search', {
      'sourceKey': sourceKey,
      'keyword': keyword,
      'page': page,
    });
    final items = value?['items'];
    return BookSourceSearchPage(
      items: items is List
          ? [
              for (final item in items)
                if (item is Map) _stringMap(item),
            ]
          : const [],
      hasMore: value?['hasMore'] == true,
    );
  }

  Future<List<Map<String, Object?>>> exploreKinds(
    String sourceKey, {
    Map<String, String> values = const {},
  }) async {
    final value = await _invoke<List<Object?>>('exploreKinds', {
      'sourceKey': sourceKey,
      'values': values,
    });
    return [
      for (final item in value ?? const <Object?>[])
        if (item is Map) _stringMap(item),
    ];
  }

  Future<BookSourceSearchPage> explore({
    required String sourceKey,
    required String url,
    required int page,
    String keyword = '',
    Map<String, String> values = const {},
  }) async {
    final value = await _invoke<Map<Object?, Object?>>('explore', {
      'sourceKey': sourceKey,
      'url': url,
      'page': page,
      'keyword': keyword,
      'values': values,
    });
    final items = value?['items'];
    return BookSourceSearchPage(
      items: items is List
          ? [
              for (final item in items)
                if (item is Map) _stringMap(item),
            ]
          : const [],
      hasMore: value?['hasMore'] == true,
    );
  }

  Future<BookSourceExploreAction> exploreAction({
    required String sourceKey,
    required String action,
    Map<String, String> values = const {},
  }) async {
    final value = await _invoke<Map<Object?, Object?>>('exploreAction', {
      'sourceKey': sourceKey,
      'action': action,
      'values': values,
    });
    final rawValues = value?['values'];
    final searchKeyword = '${value?['search'] ?? ''}'.trim();
    return BookSourceExploreAction(
      values: rawValues is Map ? _stringValues(rawValues) : const {},
      searchKeyword: searchKeyword,
      searchRequested:
          value?['searchRequested'] == true || searchKeyword.isNotEmpty,
      refreshRequested: value?['refresh'] == true,
      loginRequested: value?['login'] == true,
      openUrl: '${value?['openUrl'] ?? ''}'.trim(),
      message: '${value?['toast'] ?? ''}'.trim(),
    );
  }

  Future<Map<String, Object?>?> detail({
    Map<String, Object?> book = const {},
    required String sourceKey,
    required String bookUrl,
  }) async {
    final value = await _invoke<Map<Object?, Object?>>('detail', {
      if (book.isNotEmpty) 'book': book,
      'sourceKey': sourceKey,
      'bookUrl': bookUrl,
    });
    return value == null ? null : _stringMap(value);
  }

  Future<List<Map<String, Object?>>> chapters({
    Map<String, Object?> book = const {},
    required String sourceKey,
    required String bookUrl,
    String? tocUrl,
  }) async {
    final value = await _invoke<List<Object?>>('chapters', {
      if (book.isNotEmpty) 'book': book,
      'sourceKey': sourceKey,
      'bookUrl': bookUrl,
      if (tocUrl != null && tocUrl.isNotEmpty) 'tocUrl': tocUrl,
    });
    return [
      for (final item in value ?? const <Object?>[])
        if (item is Map) _stringMap(item),
    ];
  }

  Future<String?> content({
    Map<String, Object?> book = const {},
    required String sourceKey,
    required String bookUrl,
    required String chapterUrl,
    String? nextChapterUrl,
    String? chapterTitle,
    int? chapterIndex,
  }) => _invoke<String>('content', {
    if (book.isNotEmpty) 'book': book,
    'sourceKey': sourceKey,
    'bookUrl': bookUrl,
    'chapterUrl': chapterUrl,
    if (nextChapterUrl != null && nextChapterUrl.isNotEmpty)
      'nextChapterUrl': nextChapterUrl,
    if (chapterTitle != null && chapterTitle.isNotEmpty)
      'chapterTitle': chapterTitle,
    if (chapterIndex != null && chapterIndex >= 0) 'chapterIndex': chapterIndex,
  });

  /// 抓取本章段评。native 引擎实现 `review` 方法后返回解析好的段评列表；
  /// 未实现（旧构建 / 非 Android）时优雅返回空，不影响阅读。
  Future<List<Map<String, Object?>>> review({
    required String sourceKey,
    required String bookUrl,
    required String chapterUrl,
    Map<String, Object?> rule = const {},
  }) async {
    try {
      final value = await channel.invokeMethod<List<Object?>>('review', {
        'sourceKey': sourceKey,
        'bookUrl': bookUrl,
        'chapterUrl': chapterUrl,
        'rule': rule,
      });
      return [
        for (final item in value ?? const <Object?>[])
          if (item is Map) _stringMap(item),
      ];
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Future<Uint8List> image({
    required String sourceKey,
    required String url,
    bool cover = false,
    String? bookUrl,
  }) async {
    final value = await _invoke<Uint8List>('fetchImage', {
      'sourceKey': sourceKey,
      'url': url,
      if (cover) 'cover': true,
      if (bookUrl != null && bookUrl.isNotEmpty) 'bookUrl': bookUrl,
    });
    if (value == null || value.isEmpty) {
      throw const FormatException('书源图片为空');
    }
    return value;
  }

  Future<BookSourceLoginState> loginInfo(String sourceKey) async {
    final value = await _invoke<Map<Object?, Object?>>('loginInfo', {
      'sourceKey': sourceKey,
    });
    return _loginState(value);
  }

  Future<BookSourceLoginState> login(
    String sourceKey,
    Map<String, String> values,
  ) async {
    final value = await _invoke<Map<Object?, Object?>>('login', {
      'sourceKey': sourceKey,
      'values': values,
    });
    return _loginState(value);
  }

  Future<BookSourceLoginState> logout(String sourceKey) async {
    final value = await _invoke<Map<Object?, Object?>>('logout', {
      'sourceKey': sourceKey,
    });
    return _loginState(value);
  }

  Future<BookSourceLoginState?> webLogin(
    String sourceKey, {
    String url = '',
  }) async {
    final value = await _invoke<Map<Object?, Object?>>('webLogin', {
      'sourceKey': sourceKey,
      if (url.isNotEmpty) 'url': url,
    });
    if (value == null) return null;
    return _loginState(value);
  }

  Future<BookSourceLoginState> checkLogin(String sourceKey) async {
    final value = await _invoke<Map<Object?, Object?>>('checkLogin', {
      'sourceKey': sourceKey,
    });
    return _loginState(value);
  }

  /// 书源级变量：与规则里 `source.getVariable()/putVariable()` 共用同一存储。
  Future<String> sourceVariable(String sourceKey) async =>
      await _invoke<String>('sourceVariable', {'sourceKey': sourceKey}) ?? '';

  Future<void> setSourceVariable(String sourceKey, String value) =>
      _invoke<void>('setSourceVariable', {
        'sourceKey': sourceKey,
        'value': value,
      });

  /// 书籍级变量：对应 Legado 的 `book.getVariable("custom")`。
  Future<String> bookVariable({
    required String sourceKey,
    required String bookUrl,
  }) async =>
      await _invoke<String>('bookVariable', {
        'sourceKey': sourceKey,
        'bookUrl': bookUrl,
      }) ??
      '';

  Future<void> setBookVariable({
    required String sourceKey,
    required String bookUrl,
    required String value,
  }) => _invoke<void>('setBookVariable', {
    'sourceKey': sourceKey,
    'bookUrl': bookUrl,
    'value': value,
  });

  Future<BookSourceLoginAction> loginAction({
    required String sourceKey,
    required String action,
    Map<String, String> values = const {},
  }) async {
    final value = await _invoke<Map<Object?, Object?>>('loginAction', {
      'sourceKey': sourceKey,
      'action': action,
      'values': values,
    });
    return BookSourceLoginAction(
      openUrl: '${value?['openUrl'] ?? ''}'.trim(),
      message: '${value?['toast'] ?? ''}'.trim(),
      values: _stringValues(
        (value?['values'] as Map?)?.cast<Object?, Object?>() ?? const {},
      ),
      fields: switch (value?['loginUi']) {
        final List rows => [
          for (final row in rows)
            if (row is Map && '${row['name'] ?? ''}'.trim().isNotEmpty)
              BookSourceLoginField.fromMap({
                for (final entry in row.entries) '${entry.key}': entry.value,
              }),
        ],
        _ => const [],
      },
    );
  }

  Future<T?> _invoke<T>(String method, Map<String, Object?> arguments) async {
    try {
      final draft = _draft;
      if (draft != null && arguments['sourceKey'] == draft.key) {
        arguments = {...arguments, 'sourceDraft': draft.raw};
      }
      return await channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      throw const BookSourceEngineUnavailable();
    }
  }

  static Map<String, Object?> _stringMap(Map<Object?, Object?> value) => {
    for (final entry in value.entries)
      if (entry.key is String) entry.key as String: entry.value,
  };

  static Map<String, String> _stringValues(Map<Object?, Object?> value) => {
    for (final entry in value.entries)
      if (entry.key is String && entry.value != null)
        entry.key as String: '${entry.value}',
  };

  static BookSourceLoginState _loginState(Map<Object?, Object?>? value) =>
      BookSourceLoginState.fromMap(
        value == null ? const {} : _stringMap(value),
      );
}
