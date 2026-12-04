import 'dart:convert';

/// 书架行里的字数：`12.3 万字` / `8600 字`；无效值返回 null，调用方据此跳过。
String? formatShelfWordCount(int? value) {
  if (value == null || value <= 0) return null;
  if (value < 10000) return '$value 字';
  final text = (value / 10000)
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
  return '$text 万字';
}

/// Which facts a bookshelf list row shows.
///
/// Mirrors the configurable bookshelf item of the reference project
/// (`legado-with-MD3` `BookshelfSettings`: `showUnread`, `bookshelfShowTag`,
/// `bookshelfShowLatestChapter`, `showLastUpdateTime`, `bookshelfShowWordCount`),
/// but stays inside this app's two-line sub-info budget: the author and the
/// category share the first line, everything else is joined into one meta line.
class ShelfRowDisplay {
  const ShelfRowDisplay({
    this.author = true,
    this.category = false,
    this.progressBar = true,
    this.progressLabel = true,
    this.latestChapter = false,
    this.wordCount = false,
    this.lastRead = false,
    this.unreadCount = false,
    this.source = false,
  });

  const ShelfRowDisplay.defaults() : this();

  /// 作者：与分类共用第一行副信息。
  final bool author;

  /// 书架分类：默认关闭，分类仍可在分类选择器和书籍详情查看。
  final bool category;

  /// 阅读进度条与章位标签。
  final bool progressBar, progressLabel;

  /// 追加信息行（只用一行，按下面的顺序拼接）。
  final bool latestChapter, wordCount, lastRead, unreadCount, source;

  static const _keys = <String>[
    'author',
    'category',
    'progressBar',
    'progressLabel',
    'latestChapter',
    'wordCount',
    'lastRead',
    'unreadCount',
    'source',
  ];

  bool valueOf(String key) => switch (key) {
    'author' => author,
    'category' => category,
    'progressBar' => progressBar,
    'progressLabel' => progressLabel,
    'latestChapter' => latestChapter,
    'wordCount' => wordCount,
    'lastRead' => lastRead,
    'unreadCount' => unreadCount,
    'source' => source,
    _ => false,
  };

  ShelfRowDisplay withValue(String key, bool value) => switch (key) {
    'author' => copyWith(author: value),
    'category' => copyWith(category: value),
    'progressBar' => copyWith(progressBar: value),
    'progressLabel' => copyWith(progressLabel: value),
    'latestChapter' => copyWith(latestChapter: value),
    'wordCount' => copyWith(wordCount: value),
    'lastRead' => copyWith(lastRead: value),
    'unreadCount' => copyWith(unreadCount: value),
    'source' => copyWith(source: value),
    _ => this,
  };

  ShelfRowDisplay copyWith({
    bool? author,
    bool? category,
    bool? progressBar,
    bool? progressLabel,
    bool? latestChapter,
    bool? wordCount,
    bool? lastRead,
    bool? unreadCount,
    bool? source,
  }) => ShelfRowDisplay(
    author: author ?? this.author,
    category: category ?? this.category,
    progressBar: progressBar ?? this.progressBar,
    progressLabel: progressLabel ?? this.progressLabel,
    latestChapter: latestChapter ?? this.latestChapter,
    wordCount: wordCount ?? this.wordCount,
    lastRead: lastRead ?? this.lastRead,
    unreadCount: unreadCount ?? this.unreadCount,
    source: source ?? this.source,
  );

  Map<String, Object> toJson() => {
    for (final key in _keys) key: valueOf(key),
  };

  String get record => jsonEncode(toJson());

  static ShelfRowDisplay? tryParse(Object? value) {
    if (value is String) {
      try {
        value = jsonDecode(value);
      } on FormatException {
        return null;
      }
    }
    if (value is! Map) return null;
    for (final key in _keys) {
      final stored = value[key];
      if (stored != null && stored is! bool) return null;
    }
    return ShelfRowDisplay(
      author: value['author'] as bool? ?? true,
      category: value['category'] as bool? ?? false,
      progressBar: value['progressBar'] as bool? ?? true,
      progressLabel: value['progressLabel'] as bool? ?? true,
      latestChapter: value['latestChapter'] as bool? ?? false,
      wordCount: value['wordCount'] as bool? ?? false,
      lastRead: value['lastRead'] as bool? ?? false,
      unreadCount: value['unreadCount'] as bool? ?? false,
      source: value['source'] as bool? ?? false,
    );
  }

  static ShelfRowDisplay parseOrDefault(Object? value) =>
      tryParse(value) ?? const ShelfRowDisplay.defaults();

  @override
  bool operator ==(Object other) {
    if (other is! ShelfRowDisplay) return false;
    for (final key in _keys) {
      if (valueOf(key) != other.valueOf(key)) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll([for (final key in _keys) valueOf(key)]);
}
