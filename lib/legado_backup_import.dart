import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

import 'book_sources/book_source_library.dart';
import 'book_sources/book_source_store.dart';
import 'catalog.dart';
import 'book_shelf_content_preferences.dart';
import 'dict_rules/dict_rule.dart';
import 'dict_rules/dict_rule_store.dart';
import 'local_library_preferences.dart';
import 'replace_rules/replace_rule_store.dart';
import 'subscription_import.dart';
import 'subscription_store.dart';
import 'txt_toc_rules/txt_toc_rule_store.dart';

/// 一个 Legado 备份 zip 的导入结果。
class LegadoBackupReport {
  const LegadoBackupReport({
    required this.imported,
    required this.skipped,
    this.failed = const [],
  });

  /// 类别 → 成功写入的条数（新增 + 更新）。
  final Map<String, int> imported;

  /// 备份里存在、但本轮不导入的文件与原因。
  final List<String> skipped;

  /// 尝试导入但被拒绝的条目说明。
  final List<String> failed;

  int get total => imported.values.fold(0, (sum, value) => sum + value);

  /// 面向用户的摘要，可直接放进反馈条或报告页。
  String get summary {
    if (total == 0 && failed.isEmpty) return '备份里没有可自动导入的内容';
    final parts = [
      for (final entry in imported.entries)
        if (entry.value > 0) '${entry.key} ${entry.value} 条',
    ];
    final text = parts.isEmpty ? '未写入新的内容' : '已导入 ${parts.join('、')}';
    return failed.isEmpty ? text : '$text；${failed.length} 条被跳过';
  }
}

/// Legado 备份里支持的文件名与展示名。顺序即报告顺序。
const legadoBackupFiles = <String, String>{
  'bookSource.json': '书源',
  'homepageModules.json': '首页模块',
  'replaceRule.json': '替换净化',
  'highlightRule.json': '高亮规则',
  'dictRule.json': '字典规则',
  'txtTocRule.json': 'TXT 目录规则',
  'bookGroup.json': '分组',
  'rssSources.json': '订阅源',
  'searchHistory.json': '搜索历史',
};

/// 需要结合本机书目映射才能写入的阅读类文件。
const legadoBackupReadingFiles = <String, String>{
  'readRecord.json': '阅读记录',
  'readRecordDetail.json': '阅读时长明细',
};

/// 备份里存在但暂不导入的文件名与原因。
const _unsupportedBackupFiles = <String, String>{
  'bookshelf.json': '书目与阅读进度由当前导入入口处理',
  'bookmark.json': '书签依赖书目匹配，暂不导入',
  'bookMarking.json': '划线依赖书目匹配，暂不导入',
  'readRecordSession.json': '阅读时段已由日级时长明细覆盖，不单独导入',
  'bookSeries.json': '系列信息依赖书目匹配，暂不导入',
  'rssStar.json': '订阅收藏依赖订阅源匹配，暂不导入',
  'bubble.json': '段评气泡包尚未提供兼容的存储位置，暂不导入',
  'config.xml': 'Legado 应用设置与本机设置结构不同，暂不覆盖',
  'readConfig.json': 'Legado 阅读界面配置与本机阅读样式结构不同，暂不覆盖',
  'shareReadConfig.json': 'Legado 分享阅读配置与本机设置结构不同，暂不覆盖',
  'themeConfig.json': 'Legado 主题配置与本机主题结构不同，暂不覆盖',
  'coverRule.json': 'Legado 封面规则与本机封面来源不同，暂不覆盖',
  'httpTTS.json': '在线语音接口不在此备份导入范围',
  'httpTtsVoices.json': '在线音色不在此备份导入范围',
  'highlightTagRule.json': '标签高亮规则尚未在阅读器实现',
  'tagGroupRule.json': '分组标签规则尚未在阅读器实现',

  'keyboardAssists.json': '键盘辅助不在此备份导入范围',
  'servers.json': 'Web 服务配置不在此备份导入范围',
  'sourceSub.json': '订阅索引不在此备份导入范围',
};

final Map<String, String> _unsupportedLower = {
  for (final entry in _unsupportedBackupFiles.entries)
    entry.key.toLowerCase(): entry.value,
};

/// 读取备份 zip 里实际存在的条目名（小写 basename → 原始条目）。
Map<String, ArchiveFile> legadoBackupEntries(List<int> bytes) {
  final archive = ZipDecoder().decodeBytes(bytes, verify: true);
  final entries = <String, ArchiveFile>{};
  for (final file in archive.files) {
    if (!file.isFile) continue;
    final base = file.name.split('/').last.toLowerCase();
    entries.putIfAbsent(base, () => file);
  }
  return entries;
}

/// 备份预览只列出本入口会处理的类别，具体条数与失败原因在导入后报告。
List<String> legadoBackupPresentLabels(List<int> bytes) {
  final entries = legadoBackupEntries(bytes);
  return [
    if (entries.containsKey('bookshelf.json')) '书架',
    for (final entry in legadoBackupFiles.entries)
      if (entries.containsKey(entry.key.toLowerCase())) entry.value,
    for (final entry in legadoBackupReadingFiles.entries)
      if (entries.containsKey(entry.key.toLowerCase())) entry.value,
  ];
}

/// 把 Legado 备份 zip 里能安全映射的部分导入到本机对应库。
///
/// 规则、分组和订阅源会直接写入；书目由书单入口处理，进度、书签等依赖具体
/// 书源匹配的数据会出现在报告的 [LegadoBackupReport.skipped] 里。
Future<LegadoBackupReport> importLegadoBackup({
  required List<int> bytes,
  BookSourceStore? bookSources,
  BookSourceLibrary? bookSourceLibrary,
  required ReplaceRuleStore replaceRules,
  required DictRuleStore dictRules,
  required TxtTocRuleStore txtTocRules,
  LocalLibraryPreferences? organization,
  SubscriptionSourceStore? subscriptions,
  Future<int> Function(Iterable<String>)? searchHistoryImporter,
  Future<int> Function(String)? highlightImporter,
}) async {
  final Map<String, ArchiveFile> entries;
  try {
    entries = legadoBackupEntries(bytes);
  } catch (error) {
    throw FormatException('无法读取备份文件：$error');
  }
  final supportedNames = {
    for (final name in [
      ...legadoBackupFiles.keys,
      ...legadoBackupReadingFiles.keys,
    ])
      name.toLowerCase(),
  };
  final knownNames = {...supportedNames, ..._unsupportedLower.keys};
  if (!entries.keys.any(knownNames.contains)) {
    throw const FormatException('备份里没有找到可识别的 Legado 文件');
  }
  final imported = <String, int>{};
  final skipped = <String>[];
  final failed = <String>[];

  String textOf(ArchiveFile file) =>
      utf8.decode(file.content, allowMalformed: true);

  final highlights = entries['highlightrule.json'];
  if (highlights != null) {
    if (highlightImporter == null) {
      skipped.add('高亮规则：当前入口未连接阅读设置');
    } else {
      try {
        imported['高亮规则'] = await highlightImporter(textOf(highlights));
      } on Object catch (e) {
        failed.add('高亮规则：$e');
      }
    }
  }

  final bookSourceFile = entries['booksource.json'];
  if (bookSourceFile != null) {
    final importer =
        bookSources?.importText ?? bookSourceLibrary?.importSources;
    if (importer == null) {
      skipped.add('bookSource.json：当前没有可写入的书源库');
    } else {
      try {
        final result = await importer(textOf(bookSourceFile));
        imported[legadoBackupFiles['bookSource.json']!] = result.total;
        if (result.skipped > 0) {
          failed.add('书源 ${result.skipped} 条格式不符，已跳过');
        }
      } on FormatException catch (error) {
        failed.add('书源导入失败：${error.message}');
      }
    }
  }

  final homepage = entries['homepagemodules.json'];
  if (homepage != null) {
    if (organization == null) {
      skipped.add('首页模块：当前没有可写入的本地设置');
    } else {
      try {
        final sets = entries['homepagecustomsets.json'];
        final groups = <String,String>{
          if (sets != null)
            for (final group in (jsonDecode(textOf(sets)) as List).whereType<Map>())
              if (group['id'] is String && group['name'] is String) group['id']: group['name'],
        };
        final modules = jsonDecode(textOf(homepage)) as List;
        final count = await organization.mergeHomepageModules(modules, groups);
        imported['首页模块'] = count;
        if (modules.length > count) {
          skipped.add('首页模块：${modules.length - count} 条重复或缺少来源、标题');
        }
      } catch (_) {
        failed.add('首页模块格式无效或保存失败');
      }
    }
  }

  final replaceFile = entries['replacerule.json'];
  if (replaceFile != null) {
    try {
      final result = await replaceRules.importText(textOf(replaceFile));
      imported[legadoBackupFiles['replaceRule.json']!] =
          result.added + result.updated;
      if (result.skipped > 0) {
        failed.add('替换规则 ${result.skipped} 条格式不符，已跳过');
      }
    } on FormatException catch (error) {
      failed.add('替换规则导入失败：${error.message}');
    }
  }

  final tocFile = entries['txttocrule.json'];
  if (tocFile != null) {
    try {
      final result = await txtTocRules.importText(
        textOf(tocFile),
        preserveSerialNumber: true,
      );
      imported[legadoBackupFiles['txtTocRule.json']!] =
          result.added + result.updated;
      if (result.skipped > 0) {
        failed.add('TXT 目录规则 ${result.skipped} 条格式不符，已跳过');
      }
    } on FormatException catch (error) {
      failed.add('TXT 目录规则导入失败：${error.message}');
    }
  }

  final dictFile = entries['dictrule.json'];
  if (dictFile != null) {
    final valid = <DictRule>[];
    for (final rule in parseLegadoDictRules(textOf(dictFile))) {
      final error = rule.validationError;
      if (error != null) {
        failed.add('字典规则「${rule.name}」：$error');
        continue;
      }
      valid.add(rule);
    }
    try {
      final result = await dictRules.importRules(
        valid,
        preserveSortNumber: true,
      );
      imported[legadoBackupFiles['dictRule.json']!] =
          result.added + result.updated;
      if (result.skipped > 0) {
        failed.add('字典规则 ${result.skipped} 条格式不符，已跳过');
      }
    } on FormatException catch (error) {
      failed.add('字典规则导入失败：${error.message}');
    }
  }

  final groupFile = entries['bookgroup.json'];
  if (groupFile != null) {
    if (organization == null) {
      skipped.add('bookGroup.json：当前还没有可写入的分类库');
    } else {
      try {
        final written = await importLegadoGroups(
          parseLegadoGroups(textOf(groupFile)),
          organization,
        );
        imported[legadoBackupFiles['bookGroup.json']!] = written;
      } on FormatException catch (error) {
        failed.add('分组导入失败：${error.message}');
      }
    }
  }

  final rssFile = entries['rsssources.json'];
  if (rssFile != null) {
    try {
      final parsed = parseLegadoSubscriptions(textOf(rssFile));
      if (parsed.remoteUrls.isNotEmpty) {
        failed.add('订阅源使用远程索引，无法从离线备份导入');
      }
      if (parsed.sources.isNotEmpty) {
        if (subscriptions == null) {
          skipped.add('rssSources.json：当前没有可写入的订阅源库');
        } else {
          final result = await subscriptions.importSources(parsed.sources);
          imported[legadoBackupFiles['rssSources.json']!] = result.total;
        }
      }
      if (parsed.skipped.isNotEmpty) {
        final first = parsed.skipped.first;
        failed.add(
          '订阅源 ${parsed.skipped.length} 条被跳过'
          '（${first.name}：${first.reason}）',
        );
      }
    } on FormatException catch (error) {
      failed.add('订阅源导入失败：${error.message}');
    }
  }

  final searchFile = entries['searchhistory.json'];
  if (searchFile != null) {
    if (searchHistoryImporter == null) {
      skipped.add('searchHistory.json：当前没有可写入的搜索历史库');
    } else {
      try {
        final written = await searchHistoryImporter(
          parseLegadoSearchHistory(textOf(searchFile)),
        );
        imported[legadoBackupFiles['searchHistory.json']!] = written;
      } on FormatException catch (error) {
        failed.add('搜索历史导入失败：${error.message}');
      }
    }
  }

  for (final entry in entries.entries) {
    if (supportedNames.contains(entry.key)) continue;
    final reason = _unsupportedLower[entry.key];
    if (reason != null) {
      skipped.add('${entry.value.name}：$reason');
    } else {
      skipped.add('${entry.value.name}：暂不支持该备份项');
    }
  }
  return LegadoBackupReport(
    imported: Map.unmodifiable(imported),
    skipped: List.unmodifiable(skipped),
    failed: List.unmodifiable(failed),
  );
}

/// 解析 `searchHistory.json`，按最后使用时间从新到旧去重。
List<String> parseLegadoSearchHistory(String text) {
  final Object? decoded;
  try {
    decoded = jsonDecode(text.trim().replaceFirst('\uFEFF', ''));
  } on FormatException {
    throw const FormatException('搜索历史不是有效的 JSON');
  }
  final List<Object?> values;
  if (decoded is List) {
    values = decoded;
  } else if (decoded is Map) {
    final nested =
        decoded['searchHistory'] ?? decoded['keywords'] ?? decoded['data'];
    values = nested is List ? nested : [decoded];
  } else {
    throw const FormatException('搜索历史格式有误');
  }
  final rows = <({String word, int lastUseTime})>[];
  final seen = <String>{};
  for (final value in values) {
    final String word;
    final int lastUseTime;
    if (value is String) {
      word = value.trim();
      lastUseTime = 0;
    } else if (value is Map) {
      word = '${value['word'] ?? value['keyword'] ?? value['query'] ?? ''}'
          .trim();
      lastUseTime = value['lastUseTime'] is num
          ? (value['lastUseTime'] as num).toInt()
          : 0;
    } else {
      continue;
    }
    if (word.isEmpty || word.length > 120 || !seen.add(word.toLowerCase())) {
      continue;
    }
    rows.add((word: word, lastUseTime: lastUseTime));
  }
  rows.sort((a, b) => b.lastUseTime.compareTo(a.lastUseTime));
  return List.unmodifiable(rows.map((row) => row.word));
}

/// 解析 `dictRule.json`：Legado 写成数组，也允许包一层 `dictRules`。
List<DictRule> parseLegadoDictRules(String text) {
  final Object? decoded;
  try {
    decoded = jsonDecode(text.trim().replaceFirst('\uFEFF', ''));
  } on FormatException {
    throw const FormatException('字典规则不是有效的 JSON');
  }
  final List<Object?> values;
  if (decoded is List) {
    values = decoded;
  } else if (decoded is Map) {
    final nested = decoded['dictRules'] ?? decoded['data'];
    values = nested is List ? nested : [decoded];
  } else {
    throw const FormatException('字典规则格式有误');
  }
  final rules = <DictRule>[];
  for (final value in values) {
    if (value is! Map) continue;
    final name = '${value['name'] ?? ''}'.trim();
    final urlRule = '${value['urlRule'] ?? ''}'.trim();
    if (name.isEmpty || urlRule.isEmpty) continue;
    rules.add(
      DictRule(
        name: name,
        urlRule: urlRule,
        showRule: '${value['showRule'] ?? ''}',
        enabled: value['enabled'] != false,
        sortNumber: value['sortNumber'] is num
            ? (value['sortNumber'] as num).toInt()
            : 0,
      ),
    );
  }
  return rules;
}

/// Legado 分组骨架：只保留本机能复现的字段（书名归属随书目导入另议）。
typedef LegadoGroupSkeleton = ({
  int groupId,
  int order,
  String name,
  bool show,
  BookShelfContentSort? sort,
  String? cover,
});

/// Legado `BookGroup.bookSort` → 本机排序。
///
/// Legado 的取值见 `res/values/arrays.xml` 的 `book_sort`（选项值从 -1 开始，
/// 0=按阅读时间、1=按更新时间、2=按书名、3=手动排序、4=综合、5=作者、6=文件大小）
/// 与 `BookshelfRepository.sortByStandard`。本机只有阅读时间、添加时间、书名三档，
/// 只映射语义完全一致的 0 和 2，其余返回 null 跟随书架当前排序。
const _legadoGroupSorts = <int, BookShelfContentSort>{
  0: BookShelfContentSort.recentRead,
  2: BookShelfContentSort.title,
};

/// 解析 `bookGroup.json`：只取自定义分组（groupId > 0），按 order 升序。
List<LegadoGroupSkeleton> parseLegadoGroups(String text) {
  final Object? decoded;
  try {
    decoded = jsonDecode(text.trim().replaceFirst('\uFEFF', ''));
  } on FormatException {
    throw const FormatException('分组数据不是有效的 JSON');
  }
  if (decoded is! List) throw const FormatException('分组数据格式有误');
  final groups = <LegadoGroupSkeleton>[];
  for (final value in decoded) {
    if (value is! Map) continue;
    final id = value['groupId'];
    if (id is! num || id <= 0) continue;
    final name = '${value['groupName'] ?? ''}'.trim();
    if (name.isEmpty || name.length > 30) continue;
    final cover = '${value['cover'] ?? ''}'.trim();
    final sortIndex = value['bookSort'] is num
        ? (value['bookSort'] as num).toInt()
        : -1;
    groups.add((
      groupId: id.toInt(),
      order: value['order'] is num ? (value['order'] as num).toInt() : 0,
      name: name,
      show: value['show'] != false,
      sort: _legadoGroupSorts[sortIndex],
      cover: cover.startsWith('http://') || cover.startsWith('https://')
          ? cover
          : null,
    ));
  }
  groups.sort((a, b) => a.order.compareTo(b.order));
  return groups;
}

/// 把分组骨架写成本机分类；已存在的同名分类跳过，返回新增数量。
Future<int> importLegadoGroups(
  List<LegadoGroupSkeleton> groups,
  LocalLibraryPreferences organization,
) async {
  var added = 0;
  for (final group in groups) {
    if (_legadoBuiltinGroupId(group.name) != null ||
        organization.allGroups.values.contains(group.name)) {
      continue;
    }
    final String id;
    try {
      id = await organization.addGroup(group.name);
    } on FormatException {
      // 分类数量上限或名称冲突：跳过这一条，其余继续。
      continue;
    }
    if (group.sort case final sort?) {
      await organization.setCategorySort(id, sort);
    }
    if (group.cover case final cover?) {
      try {
        await organization.setCategoryCover(id, cover);
      } on FormatException {
        // 地址无效时保留无封面分类，不影响分组本身。
      }
    }
    if (!group.show) await organization.setGroupVisible(id, false);
    added++;
  }
  return added;
}

/// Legado 中与阅读完成状态对应的自定义分组直接并入本机内置分类。
String? _legadoBuiltinGroupId(String name) =>
    name == '已读完' ? LocalLibraryPreferences.finished : null;

/// 从 Legado `Book.group` 位掩码中取出命中的自定义分组名，按分组顺序返回。
///
/// Legado 每个自定义分组的 `groupId` 是一个独立的二进制位，书籍的 `group`
/// 是这些位的按位或，因此一本书可以同时属于多个分组。
List<String> legadoGroupNamesForBook(
  int groupMask,
  Iterable<LegadoGroupSkeleton> groups,
) => [
  for (final group in groups)
    if (group.groupId > 0 && (groupMask & group.groupId) != 0) group.name,
];

/// 把 Legado `bookshelf.json` 的分组归属写成本机分类。
///
/// 命中的多个 Legado 分组会全部写入本机的多分类归属；已有分类的书目不会被覆盖。
/// 返回改动书目数。
Future<int> applyLegadoBookGroups({
  required Map<int, int> bookGroups,
  required List<LegadoGroupSkeleton> groups,
  required LocalLibraryPreferences organization,
}) async {
  if (bookGroups.isEmpty || groups.isEmpty) return 0;
  final localIds = {
    for (final entry in organization.allGroups.entries) entry.value: entry.key,
  };
  final targets = <int, Set<String>>{};
  for (final entry in bookGroups.entries) {
    final bookId = entry.key;
    if (bookId <= 0 ||
        entry.value <= 0 ||
        organization.groupOf(bookId) != LocalLibraryPreferences.unfiled) {
      continue;
    }
    final categories = <String>{};
    for (final name in legadoGroupNamesForBook(entry.value, groups)) {
      final category = _legadoBuiltinGroupId(name) ?? localIds[name];
      if (category == null) continue;
      categories.add(category);
    }
    if (categories.isNotEmpty) targets[bookId] = categories;
  }
  return organization.assignGroups(targets);
}

/// Legado `readRecord.json` 中的单书累计记录。
class LegadoReadRecord {
  const LegadoReadRecord({
    required this.title,
    required this.author,
    this.lastRead = 0,
    this.readTime = 0,
  });

  final String title;
  final String author;
  final int lastRead;
  final int readTime;
}

/// Legado `readRecordDetail.json` 中按天、按书统计的阅读时长。
class LegadoReadRecordDetail {
  const LegadoReadRecordDetail({
    required this.title,
    required this.author,
    required this.date,
    required this.readTime,
    this.firstReadTime = 0,
    this.lastReadTime = 0,
    this.readWords = 0,
  });

  final String title;
  final String author;
  final String date;
  final int readTime;
  final int firstReadTime;
  final int lastReadTime;
  final int readWords;
}

class LegadoReadingActivitySample {
  const LegadoReadingActivitySample({
    required this.bookKey,
    required this.bookId,
    required this.date,
    required this.milliseconds,
  });

  final String bookKey;
  final int bookId;
  final String date;
  final int milliseconds;
}

String legadoBookKey(String title, String author) =>
    '${sourceSearchTitleKey(title)}\u0000'
    '${sourceAuthorName(author).replaceAll(RegExp(r'[\s\u3000]+'), '').toLowerCase()}';

List<LegadoReadRecord> parseLegadoReadRecords(String text) {
  final rows = _legadoRows(text, '阅读记录');
  final records = <String, LegadoReadRecord>{};
  for (final row in rows) {
    final title = _legadoText(
      row['bookName'] ?? row['name'] ?? row['title'],
      500,
    );
    if (title.isEmpty) continue;
    final author = _legadoText(row['bookAuthor'] ?? row['author'], 500);
    final record = LegadoReadRecord(
      title: title,
      author: author,
      lastRead: _legadoInt(row['lastRead'], 1000000000000000) ?? 0,
      readTime: _legadoInt(row['readTime'], 1000000000000000) ?? 0,
    );
    final key = legadoBookKey(title, author);
    final previous = records[key];
    if (previous == null) {
      records[key] = record;
    } else {
      records[key] = LegadoReadRecord(
        title: title,
        author: author,
        lastRead: record.lastRead > previous.lastRead
            ? record.lastRead
            : previous.lastRead,
        readTime: record.readTime > previous.readTime
            ? record.readTime
            : previous.readTime,
      );
    }
  }
  return List.unmodifiable(records.values);
}

List<LegadoReadRecordDetail> parseLegadoReadRecordDetails(String text) {
  final rows = _legadoRows(text, '阅读时长明细');
  final details = <LegadoReadRecordDetail>[];
  for (final row in rows) {
    final title = _legadoText(
      row['bookName'] ?? row['name'] ?? row['title'],
      500,
    );
    final date = _legadoText(row['date'], 10);
    final readTime = _legadoInt(row['readTime'], 1000000000000000) ?? 0;
    if (title.isEmpty || readTime <= 0 || !_legadoDateKey(date)) continue;
    details.add(
      LegadoReadRecordDetail(
        title: title,
        author: _legadoText(row['bookAuthor'] ?? row['author'], 500),
        date: date,
        readTime: readTime,
        firstReadTime: _legadoInt(row['firstReadTime'], 1000000000000000) ?? 0,
        lastReadTime: _legadoInt(row['lastReadTime'], 1000000000000000) ?? 0,
        readWords: _legadoInt(row['readWords'], 1000000000000) ?? 0,
      ),
    );
  }
  return List.unmodifiable(details);
}

/// 生成可交给 [ReadingActivityStore.mergeRecord] 的日级台账。
///
/// 每本书的每一天使用由书名/日期派生的稳定 sourceId，重复导入同一份备份
/// 只会取较大值，不会把阅读时长翻倍。
String? buildLegadoReadingActivityRecord(
  Iterable<LegadoReadingActivitySample> samples,
) {
  final grouped = <String, LegadoReadingActivitySample>{};
  for (final sample in samples) {
    if (sample.bookId <= 0 ||
        sample.milliseconds <= 0 ||
        !_legadoDateKey(sample.date)) {
      continue;
    }
    final key = '${sample.date}\u0000${sample.bookKey}';
    final previous = grouped[key];
    if (previous == null) {
      grouped[key] = sample;
    } else {
      grouped[key] = LegadoReadingActivitySample(
        bookKey: sample.bookKey,
        bookId: previous.bookId,
        date: sample.date,
        milliseconds: previous.milliseconds + sample.milliseconds,
      );
    }
  }
  if (grouped.isEmpty) return null;
  final ordered = grouped.values.toList()
    ..sort((a, b) {
      final date = a.date.compareTo(b.date);
      return date != 0 ? date : a.bookKey.compareTo(b.bookKey);
    });
  final earliest = DateTime.parse(ordered.first.date);
  final sources = <String, Object>{};
  for (final sample in ordered) {
    final sourceId = md5
        .convert(
          utf8.encode(
            'legado-read-record\u0000${sample.date}\u0000${sample.bookKey}',
          ),
        )
        .toString();
    sources[sourceId] = {
      sample.date: {
        'milliseconds': sample.milliseconds,
        'books': [sample.bookId],
        'bookMilliseconds': {'${sample.bookId}': sample.milliseconds},
      },
    };
  }
  return jsonEncode({
    'version': 1,
    'sourceId': md5.convert(utf8.encode('legado-read-record')).toString(),
    'startedAt': earliest.millisecondsSinceEpoch,
    'sources': sources,
  });
}

List<Map<dynamic, dynamic>> _legadoRows(String text, String label) {
  final Object? decoded;
  try {
    decoded = jsonDecode(text.trim().replaceFirst('\uFEFF', ''));
  } on FormatException {
    throw FormatException('$label不是有效的 JSON');
  }
  final List<Object?> values;
  if (decoded is List) {
    values = decoded;
  } else if (decoded is Map) {
    final nested =
        decoded['records'] ??
        decoded['details'] ??
        decoded['readRecords'] ??
        decoded['data'];
    values = nested is List ? nested : [decoded];
  } else {
    throw FormatException('$label格式有误');
  }
  return [
    for (final value in values)
      if (value is Map) value,
  ];
}

String _legadoText(Object? value, int max) {
  if (value is! String) return '';
  final text = value.trim();
  return text.length <= max ? text : text.substring(0, max);
}

int? _legadoInt(Object? value, int max) {
  if (value is! num) return null;
  final number = value.toInt();
  return number < 0 || number > max ? null : number;
}

bool _legadoDateKey(String value) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return false;
  String two(int number) => number.toString().padLeft(2, '0');
  return '${parsed.year}-${two(parsed.month)}-${two(parsed.day)}' == value;
}
