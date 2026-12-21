import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'book_sources/book_source_reference.dart';

const int maxBookListBytes = 16 * 1024 * 1024;
const int maxBookListBackupBytes = 64 * 1024 * 1024;
const int maxBookListChars = maxBookListBytes;
const int maxBookListEntries = 5000;

class BookListEntry {
  const BookListEntry({
    required this.title,
    this.author = '',
    this.summary = '',
    this.bookUrl = '',
    this.origin = '',
    this.originName = '',
    this.coverUrl = '',
    this.customCoverUrl = '',
    this.durChapterIndex,
    this.durChapterPos = 0,
    this.durChapterTime = 0,
    this.totalChapterNum = 0,
    this.durChapterTitle = '',
    this.legadoGroup = 0,
  });

  final String title;
  final String author;
  final String summary;
  final String bookUrl;
  final String origin;
  final String originName;
  final String coverUrl;
  final String customCoverUrl;
  final int? durChapterIndex;
  final int durChapterPos;
  final int durChapterTime;
  final int totalChapterNum;
  final String durChapterTitle;

  /// Legado `Book.group`：各分组 `groupId` 组成的位掩码，0 表示未分组。
  final int legadoGroup;
}

class BookListDocument {
  const BookListDocument({
    required this.entries,
    required this.ignored,
    required this.hasSourceCoordinates,
  });

  final List<BookListEntry> entries;
  final int ignored;
  final bool hasSourceCoordinates;
}

bool _isZip(List<int> bytes) {
  if (bytes.length < 4 || bytes[0] != 0x50 || bytes[1] != 0x4B) return false;
  return (bytes[2] == 0x03 && bytes[3] == 0x04) ||
      (bytes[2] == 0x05 && bytes[3] == 0x06) ||
      (bytes[2] == 0x07 && bytes[3] == 0x08);
}

bool isLegadoBackupZip(List<int> bytes) => _isZip(bytes);

/// 支持直接读取 Legado 备份 zip 里的 bookshelf.json。
String decodeBookListFile(Uint8List bytes) {
  if (!_isZip(bytes)) {
    if (bytes.length > maxBookListBytes) {
      throw const FormatException('书籍列表超过 16 MB，请分批导入');
    }
    try {
      return utf8.decode(bytes);
    } on FormatException {
      throw const FormatException('书籍列表不是 UTF-8 编码的 JSON');
    }
  }
  if (bytes.length > maxBookListBackupBytes) {
    throw const FormatException('备份文件超过 64 MB，请解压后单独导入 bookshelf.json');
  }
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes, verify: true);
  } on Object {
    throw const FormatException('无法读取 Legado 备份文件');
  }
  ArchiveFile? bookshelf;
  for (final file in archive.files) {
    if (!file.isFile) continue;
    if (file.name.split('/').last.toLowerCase() == 'bookshelf.json') {
      bookshelf = file;
      break;
    }
  }
  if (bookshelf == null) {
    throw const FormatException('备份里没有找到 bookshelf.json');
  }
  if (bookshelf.size > maxBookListBytes) {
    throw const FormatException('备份中的书籍列表超过 16 MB，请分批导入');
  }
  try {
    return utf8.decode(bookshelf.content);
  } on FormatException {
    throw const FormatException('备份中的 bookshelf.json 不是 UTF-8 编码');
  }
}

/// Accepts the full bookshelf array exported by Legado and the compact
/// name/author/intro array exported by legado_md3.
BookListDocument parseBookList(String input) {
  var text = input.trimLeft();
  if (text.startsWith('\uFEFF')) text = text.substring(1);
  text = text.trim();
  if (text.isEmpty) throw const FormatException('书籍列表为空');
  if (text.length > maxBookListChars) {
    throw const FormatException('书籍列表超过 16 MB，请分批导入');
  }

  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException {
    throw const FormatException('书籍列表不是有效的 JSON');
  }

  final List<Object?> items;
  if (decoded is List) {
    items = decoded;
  } else if (decoded is Map) {
    items = _booksFromObject(decoded);
  } else {
    throw const FormatException('书籍列表必须是 JSON 数组或包含 books 的对象');
  }

  final entries = <BookListEntry>[];
  final seen = <String>{};
  var ignored = 0;
  for (final item in items) {
    if (item is! Map) {
      ignored++;
      continue;
    }
    final title = _bounded(
      _text(item, const ['name', 'title', 'bookName', 'bookTitle']),
      500,
    );
    if (title.isEmpty) {
      ignored++;
      continue;
    }
    final author = _bounded(
      _text(item, const ['author', 'bookAuthor', 'authorName']),
      500,
    );
    final key = '${_normalize(title)}\u0000${_normalize(author)}';
    if (!seen.add(key)) {
      ignored++;
      continue;
    }
    if (entries.length >= maxBookListEntries) {
      throw const FormatException('书籍列表超过 5000 本，请分批导入');
    }
    entries.add(
      BookListEntry(
        title: title,
        author: author,
        summary: _bounded(
          _text(item, const [
            'intro',
            'summary',
            'description',
            'desc',
            'bookIntro',
          ]),
          20000,
        ),
        bookUrl: _boundedOrEmpty(
          _text(item, const ['bookUrl', 'book_url', 'url', 'bookUri']),
          4096,
        ),
        origin: _boundedOrEmpty(
          _text(item, const [
            'origin',
            'originUrl',
            'sourceUrl',
            'bookSourceUrl',
          ]),
          4096,
        ),
        originName: _bounded(
          _text(item, const ['originName', 'sourceName', 'bookSourceName']),
          500,
        ),
        coverUrl: _boundedOrEmpty(
          _text(item, const ['coverUrl', 'cover', 'imageUrl']),
          4096,
        ),
        customCoverUrl: BookSourceRef.webCover(item['customCoverUrl']),
        durChapterIndex: _boundedInt(item['durChapterIndex'], 1000000),
        durChapterPos: _boundedInt(item['durChapterPos'], 100000000) ?? 0,
        durChapterTime:
            _boundedInt(item['durChapterTime'], 1000000000000000) ?? 0,
        totalChapterNum: _boundedInt(item['totalChapterNum'], 1000000) ?? 0,
        durChapterTitle: _bounded(_text(item, const ['durChapterTitle']), 500),
        legadoGroup:
            _boundedInt(item['group'], 0x7fffffffffffffff) ??
            _boundedInt(item['groupId'], 0x7fffffffffffffff) ??
            0,
      ),
    );
  }
  if (entries.isEmpty) throw const FormatException('没有可导入的书籍');
  return BookListDocument(
    entries: List.unmodifiable(entries),
    ignored: ignored,
    hasSourceCoordinates: entries.any((entry) => entry.bookUrl.isNotEmpty),
  );
}

List<Object?> _booksFromObject(Map<dynamic, dynamic> value) {
  for (final key in const [
    'books',
    'bookList',
    'booklist',
    'data',
    'items',
    'list',
    'result',
  ]) {
    final candidate = value[key];
    if (candidate is List) return candidate;
  }
  final title = _text(value, const ['name', 'title', 'bookName', 'bookTitle']);
  final author = _text(value, const ['author', 'bookAuthor', 'authorName']);
  final bookUrl = _text(value, const ['bookUrl', 'book_url', 'url', 'bookUri']);
  if (title.isNotEmpty && (author.isNotEmpty || bookUrl.isNotEmpty)) {
    return [value];
  }
  throw const FormatException('JSON 中没有书籍数组');
}

String _text(Map<dynamic, dynamic> value, List<String> keys) {
  for (final key in keys) {
    final item = value[key];
    final text = switch (item) {
      String() => item.trim(),
      null => '',
      _ => '$item'.trim(),
    };
    if (text.isNotEmpty) return text;
  }
  return '';
}

String _normalize(String value) =>
    value.replaceAll(RegExp(r'[\s\u3000]+'), '').toLowerCase();

String _bounded(String value, int limit) =>
    value.length <= limit ? value : value.substring(0, limit);

String _boundedOrEmpty(String value, int limit) =>
    value.length <= limit ? value : '';

int? _boundedInt(Object? value, int max) {
  if (value is! num) return null;
  final number = value.toInt();
  return number < 0 || number > max ? null : number;
}
