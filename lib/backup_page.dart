import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_interactions.dart';
import 'app_ui.dart';
import 'book_documents.dart';
import 'book_list_import.dart';
import 'catalog.dart';
import 'dict_rules/dict_rule_store.dart';
import 'feature_pages.dart';
import 'legado_backup_import.dart';
import 'reader_extras.dart';
import 'library_backup.dart';
import 'library_source_access.dart';
import 'library_state.dart';
import 'local_platform.dart';
import 'pending_book.dart';
import 'replace_rules/replace_rule_store.dart';
import 'subscription_store.dart';
import 'txt_toc_rules/txt_toc_rule_store.dart';

class LibraryBackupPage extends StatefulWidget {
  const LibraryBackupPage({
    super.key,
    required this.state,
    required this.repository,
  });
  final LibraryState state;
  final NovelRepository? repository;
  @override
  State<LibraryBackupPage> createState() => _LibraryBackupPageState();
}

class _LibraryBackupPageState extends State<LibraryBackupPage> {
  String? _busy;
  String? _error;
  LibraryBackup? _preview;
  bool _preferences = false;
  BookListDocument? _legadoPreview;
  String? _legadoSource;
  Uint8List? _legadoBackupBytes;
  List<String> _legadoBackupLabels = const [];
  _LegadoImportResult? _legadoResult;

  Future<void> _run(String label, Future<void> Function() action) async {
    if (_busy != null) return;
    setState(() {
      _busy = label;
      _error = null;
    });
    // Present the progress state before serializing/merging an explicit backup.
    await WidgetsBinding.instance.endOfFrame;
    try {
      await action();
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = '操作未完成，请检查文件或本地存储后重试');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _export() => _run('正在生成备份…', () async {
    final text = await (await widget.state.createBackup()).encode();
    final date = DateTime.now().toIso8601String().substring(0, 10);
    final saved = await LocalPlatform.exportBackup(
      text,
      'wenku8-backup-$date.json',
    );
    if (mounted && saved) showNovelFeedback(context, '备份文件已保存');
  });

  Future<void> _import() => _run('正在读取备份…', () async {
    final text = await LocalPlatform.importBackup();
    if (text == null) return; // System picker cancellation is not an error.
    final backup = await LibraryBackup.parse(text);
    if (mounted) {
      setState(() {
        _preview = backup;
        _preferences = false;
        _clearLegado();
      });
    }
  });

  void _clearLegado() {
    _legadoPreview = null;
    _legadoResult = null;
    _legadoSource = null;
    _legadoBackupBytes = null;
    _legadoBackupLabels = const [];
  }

  Future<void> _restore() => _run('正在合并本地记录…', () async {
    final backup = _preview;
    if (backup == null) return;
    await widget.state.restoreBackup(backup, importPreferences: _preferences);
    if (mounted) {
      setState(() => _preview = null);
      showNovelFeedback(context, '备份已合并，较新的阅读进度已保留');
    }
  });

  Future<void> _chooseLegadoBackup() => _run('正在读取 Legado 备份…', () async {
    final documents = BookDocuments();
    BookDocumentSelection? selected;
    try {
      selected = await documents.pickBookList();
      if (selected == null) return;
      final path = selected.path;
      if (path == null) {
        throw FormatException(selected.error ?? '无法读取所选文件');
      }
      final file = File(path);
      final length = await file.length();
      if (length <= 0) throw const FormatException('备份文件为空');
      final bytes = await file.readAsBytes();
      final text = decodeBookListFile(bytes);
      final isBackup = isLegadoBackupZip(bytes);
      final preview = parseBookList(text);
      if (!mounted) return;
      setState(() {
        _preview = null;
        _legadoPreview = preview;
        _legadoSource = selected!.name;
        _legadoResult = null;
        _legadoBackupBytes = isBackup ? bytes : null;
        _legadoBackupLabels = isBackup
            ? legadoBackupPresentLabels(bytes)
            : const <String>[];
      });
    } finally {
      if (selected != null) {
        try {
          await documents.releaseBooks([selected]);
        } catch (_) {
          // The parsed preview is already in memory; cache cleanup is best effort.
        }
      }
    }
  });

  Future<void> _startLegadoImport() => _run('正在导入 Legado 备份…', () async {
    final preview = _legadoPreview;
    final repository = widget.repository;
    if (preview == null || repository == null) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final shelfKeys = <String, int>{};
    final localReferences = <(String, String, String), int>{};
    for (final id in widget.state.shelf) {
      final book = widget.state.cachedNovel(id);
      if (book == null) continue;
      final key = _bookKey(book.title, book.author);
      final reference = widget.state.pendingBook(id);
      if (reference != null && reference.isLocalReference) {
        localReferences[(key, reference.origin, reference.bookUrl)] = id;
      } else {
        shelfKeys[key] = id;
      }
    }
    final recordedKeys = <String, int>{};
    for (final id in widget.state.recordedReadingIds) {
      final book = widget.state.cachedNovel(id);
      if (book != null) {
        recordedKeys.putIfAbsent(_bookKey(book.title, book.author), () => id);
      }
    }
    final pendingIds = <int>{};
    final pending = <PendingBook>[];
    final resolved = <String, int>{};
    final positions = <int, ReadingPosition>{};
    var skipped = 0;

    int allocatePendingId(String title, String author, String key) {
      var id = pendingBookIdFor(title, author);
      for (var attempt = 0; attempt < 4096; attempt++) {
        final existing = widget.state.cachedNovel(id);
        final available =
            !pendingIds.contains(id) &&
            !widget.state.contains(id) &&
            (existing == null ||
                _bookKey(existing.title, existing.author) == key);
        if (available) break;
        id = nextPendingBookId(id);
      }
      pendingIds.add(id);
      return id;
    }

    for (final entry in preview.entries) {
      final key = _bookKey(entry.title, entry.author);
      final existingId = PendingBook.isLocalOrigin(entry.origin, entry.bookUrl)
          ? localReferences[(key, entry.origin, entry.bookUrl)]
          : shelfKeys[key];
      final int id;
      if (existingId != null) {
        skipped++;
        id = existingId;
      } else {
        id = allocatePendingId(entry.title, entry.author, key);
        pending.add(
          PendingBook(
            id: id,
            title: entry.title,
            author: entry.author,
            coverUrl: entry.coverUrl,
            customCoverUrl: entry.customCoverUrl,
            origin: entry.origin,
            originName: entry.originName,
            bookUrl: entry.bookUrl,
            addedAt: now - pending.length,
            lastChapter: entry.durChapterIndex,
            lastCharOffset: entry.durChapterPos,
            lastReadAt: entry.durChapterTime,
            lastChapterTitle: entry.durChapterTitle,
          ),
        );
      }
      resolved[key] = id;
      final position = ReadingPosition.fromLegado(
        chapter: entry.durChapterIndex,
        charOffset: entry.durChapterPos,
        readAt: entry.durChapterTime,
        chapterTitle: entry.durChapterTitle,
      );
      if (position != null) positions[id] = position;
    }
    final added = pending.isEmpty
        ? 0
        : await widget.state.addPendingShelfBooks(pending);
    final appliedProgress = await widget.state.mergeImportedReadingPositions(
      positions,
    );
    LegadoBackupReport? backup;
    String? backupError;
    final extraImported = <String, int>{
      if (appliedProgress > 0) '阅读进度': appliedProgress,
    };
    final extraFailed = <String>[];
    if (_legadoBackupBytes case final bytes?) {
      try {
        backup = await importLegadoBackup(
          bytes: bytes,
          bookSourceLibrary: bookSourceLibraryOf(repository),
          replaceRules: ReplaceRuleStore.shared,
          dictRules: DictRuleStore.shared,
          txtTocRules: TxtTocRuleStore.shared,
          organization: widget.state.organization,
          subscriptions: SubscriptionSourceStore(),
          searchHistoryImporter: widget.state.mergeRecentSearches,
          highlightImporter: (text) async {
            final prefs = widget.state.readerPreferences;
            final rules = [...prefs.extras.rules];
            final keys = {
              for (final rule in rules) (rule.name, rule.pattern, rule.scope),
            };
            final before = rules.length;
            for (final raw in jsonDecode(text) as List) {
              final rule = ReaderHighlightRule.fromJson(raw as Map);
              if (keys.add((rule.name, rule.pattern, rule.scope))) {
                rules.add(rule);
              }
            }
            if (rules.length != before) {
              await widget.state.setReaderPreferences(
                prefs.copyWith(extras: prefs.extras.copyWith(rules: rules)),
              );
            }
            return rules.length - before;
          },
        );
        try {
          final entries = legadoBackupEntries(bytes);
          final groupFile = entries['bookgroup.json'];
          if (groupFile != null) {
            final groups = parseLegadoGroups(
              utf8.decode(groupFile.content, allowMalformed: true),
            );
            final byBook = <int, int>{};
            for (final entry in preview.entries) {
              if (entry.legadoGroup <= 0) continue;
              final id = resolved[_bookKey(entry.title, entry.author)];
              if (id != null) byBook[id] = entry.legadoGroup;
            }
            final grouped = await applyLegadoBookGroups(
              bookGroups: byBook,
              groups: groups,
              organization: widget.state.organization,
            );
            if (grouped > 0) extraImported['书架分组'] = grouped;
          }
        } on FormatException catch (error) {
          extraFailed.add('书架分组归属导入失败：${error.message}');
        } on Object {
          extraFailed.add('书架分组归属导入失败，请稍后重试');
        }
      } on Object catch (error) {
        backupError = error is FormatException && error.message.isNotEmpty
            ? error.message
            : '其他备份内容导入失败，请稍后重试';
      }
      try {
        final entries = legadoBackupEntries(bytes);
        String readText(String name) =>
            utf8.decode(entries[name]!.content, allowMalformed: true);
        final readRecords = entries['readrecord.json'] == null
            ? const <LegadoReadRecord>[]
            : parseLegadoReadRecords(readText('readrecord.json'));
        final details = entries['readrecorddetail.json'] == null
            ? const <LegadoReadRecordDetail>[]
            : parseLegadoReadRecordDetails(readText('readrecorddetail.json'));
        final localKeys = {
          for (final entry in localReferences.entries)
            entry.key.$1: entry.value,
          ...shelfKeys,
          ...recordedKeys,
          ...resolved,
        };
        final historyPending = <PendingBook>[];
        final recordPositions = <int, ReadingPosition>{};

        int idForRecord(String title, String author, int readAt) {
          final key = legadoBookKey(title, author);
          var id = localKeys[key];
          if (id != null) return id;
          id = allocatePendingId(title, author, key);
          historyPending.add(
            PendingBook(
              id: id,
              title: title,
              author: author,
              addedAt: readAt > 0 ? readAt : now,
              lastReadAt: readAt,
            ),
          );
          localKeys[key] = id;
          resolved[key] = id;
          return id;
        }

        var readRecordCount = 0;
        final detailSums = <String, int>{};
        for (final detail in details) {
          final key = legadoBookKey(detail.title, detail.author);
          detailSums.update(
            key,
            (value) => value + detail.readTime,
            ifAbsent: () => detail.readTime,
          );
        }
        for (final record in readRecords) {
          final id = idForRecord(
            record.title,
            record.author,
            record.lastRead > 0 ? record.lastRead : now,
          );
          readRecordCount++;
          final base = recordPositions[id] ?? widget.state.positionFor(id);
          final position = _withLegadoLastRead(base, record.lastRead);
          if (position != null) recordPositions[id] = position;
          // 新加入的仅历史书目没有旧进度，补一条零章节进度用于展示。
          if (base == null && record.lastRead <= 0) {
            recordPositions[id] = ReadingPosition.fromLegado(
              chapter: 0,
              charOffset: 0,
              readAt: now,
              chapterTitle: '',
            )!;
          }
        }
        for (final detail in details) {
          final key = legadoBookKey(detail.title, detail.author);
          if (localKeys.containsKey(key)) continue;
          final readAt = detail.lastReadTime > 0
              ? detail.lastReadTime
              : detail.firstReadTime > 0
              ? detail.firstReadTime
              : (DateTime.tryParse(detail.date)?.millisecondsSinceEpoch ?? now);
          final id = idForRecord(detail.title, detail.author, readAt);
          final position = ReadingPosition.fromLegado(
            chapter: 0,
            charOffset: 0,
            readAt: readAt,
            chapterTitle: '',
          );
          if (position != null) recordPositions[id] = position;
        }
        if (historyPending.isNotEmpty) {
          await widget.state.addPendingHistoryBooks(historyPending);
        }
        await widget.state.mergeImportedReadingPositions(recordPositions);
        if (readRecordCount > 0) extraImported['阅读记录'] = readRecordCount;

        final samples = <LegadoReadingActivitySample>[];
        var activityCount = 0;
        for (final detail in details) {
          final key = legadoBookKey(detail.title, detail.author);
          final id = localKeys[key];
          if (id == null) continue;
          samples.add(
            LegadoReadingActivitySample(
              bookKey: key,
              bookId: id,
              date: detail.date,
              milliseconds: detail.readTime,
            ),
          );
          activityCount++;
        }
        for (final record in readRecords) {
          final key = legadoBookKey(record.title, record.author);
          final remaining = record.readTime - (detailSums[key] ?? 0);
          final id = localKeys[key];
          if (id == null || remaining <= 0 || record.lastRead <= 0) continue;
          samples.add(
            LegadoReadingActivitySample(
              bookKey: key,
              bookId: id,
              date: _legadoDate(
                DateTime.fromMillisecondsSinceEpoch(record.lastRead).toLocal(),
              ),
              milliseconds: remaining,
            ),
          );
          activityCount++;
        }
        final activityRecord = buildLegadoReadingActivityRecord(samples);
        if (activityRecord != null) {
          await widget.state.readingActivity.mergeRecord(activityRecord);
        }
        if (activityCount > 0) extraImported['阅读时长'] = activityCount;
      } on FormatException catch (error) {
        extraFailed.add('阅读记录导入失败：${error.message}');
      } on Object {
        extraFailed.add('阅读记录导入失败，请稍后重试');
      }
    }
    if (backup != null) {
      backup = LegadoBackupReport(
        imported: {...backup.imported, ...extraImported},
        skipped: backup.skipped,
        failed: [...backup.failed, ...extraFailed],
      );
    } else if (extraImported.isNotEmpty || extraFailed.isNotEmpty) {
      backup = LegadoBackupReport(
        imported: Map.unmodifiable(extraImported),
        skipped: const [],
        failed: List.unmodifiable(extraFailed),
      );
    }
    if (!mounted) return;
    setState(() {
      _legadoResult = _LegadoImportResult(
        added: added,
        local: pending.where((book) => book.isLocalReference).length,
        skipped: skipped,
        total: preview.entries.length,
        backup: backup,
        backupError: backupError,
      );
    });
    showNovelFeedback(
      context,
      backup != null && backup.total > 0
          ? '已导入书架和其他备份内容'
          : added > 0
          ? '已加入书架，点开书目即可继续导入'
          : '书单中的书都已在书架',
      haptic: HapticCue.selection,
    );
  });

  ReadingPosition? _withLegadoLastRead(ReadingPosition? base, int lastRead) {
    if (lastRead <= 0) return base;
    if (base == null) {
      return ReadingPosition(
        chapter: 0,
        chapterId: 0,
        offset: 0,
        fraction: 0,
        fontSize: 19,
        width: 0,
        updatedAt: lastRead,
      );
    }
    if (lastRead <= base.updatedAt) return base;
    return ReadingPosition.fromJson({...base.toJson(), 'updatedAt': lastRead});
  }

  String _legadoDate(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)}';
  }

  String _bookKey(String title, String author) =>
      '${sourceSearchTitleKey(title)}\u0000${_authorKey(author)}';

  String _authorKey(String value) => sourceAuthorName(
    value,
  ).replaceAll(RegExp(r'[\s\u3000]+'), '').toLowerCase();

  @override
  Widget build(BuildContext context) => PopScope<void>(
    canPop: _busy == null,
    child: ArchiveFeaturePage(
      title: '备份与恢复',
      code: 'SYSTEM / DATA TRANSFER',
      canPop: _busy == null,
      child: LoadedContentSequence(
        generation: (_preview, _legadoPreview, _legadoResult),
        child: ListView(
          key: const ValueKey('backup-scroll'),
          padding: featurePadding(context),
          children: [
            const ArchiveSection(title: '带走你的阅读记录', code: 'SYSTEM / BACKUP'),
            const SizedBox(height: 12),
            const AppText('备份书架、阅读进度、书签、阅读历史、最近搜索和偏好。离线正文不包含在备份中。'),
            const SizedBox(height: 24),
            FeatureEntry(
              key: const ValueKey('backup-export'),
              title: '导出备份',
              icon: CupertinoIcons.arrow_up_doc,
              showIconBackground: false,
              subtitle: '将阅读记录保存为 JSON 备份文件',
              onTap: _busy == null ? _export : null,
            ),
            const SizedBox(height: 14),
            FeatureEntry(
              key: const ValueKey('backup-import'),
              title: '导入备份',
              icon: CupertinoIcons.arrow_down_doc,
              showIconBackground: false,
              subtitle: '选择本应用导出的备份文件并合并恢复',
              onTap: _busy == null ? _import : null,
            ),
            if (widget.repository != null) ...[
              const SizedBox(height: 14),
              FeatureEntry(
                key: const ValueKey('backup-legado-import'),
                title: '导入 Legado 备份',
                icon: CupertinoIcons.square_arrow_down,
                showIconBackground: false,
                subtitle:
                    '选择 backup.zip 或 bookshelf.json，同时导入书源、净化、规则、分类、订阅源、阅读进度与阅读记录',
                onTap: _busy == null ? _chooseLegadoBackup : null,
              ),
            ],
            if (_busy != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Row(
                  children: [
                    Expanded(child: AppText(_busy!)),
                    const SizedBox(width: 12),
                    const SizedBox(
                      width: 120,
                      height: 64,
                      child: LoadingSkeleton(layout: SkeletonLayout.actions),
                    ),
                  ],
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Semantics(
                  liveRegion: true,
                  child: AppText(
                    _error!,
                    key: const ValueKey('backup-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            if (_preview case final backup?) ...[
              const SizedBox(height: 24),
              LoadedContentItem(
                index: 0,
                child: sectionHeader(
                  context,
                  '恢复预览',
                  '',
                  code: 'SYSTEM / RESTORE PREVIEW',
                ),
              ),
              const SizedBox(height: 14),
              LoadedContentItem(
                index: 1,
                child: ContentPanel(
                  key: const ValueKey('backup-preview'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppText('备份时间 ${_date(backup.createdAt)}'),
                      const SizedBox(height: 12),
                      AppText(
                        '${backup.shelfCount} 本书架收藏 · ${backup.positionCount} 条阅读进度\n${backup.bookmarkCount} 个书签 · ${backup.historyCount} 本阅读记录',
                      ),
                      const SizedBox(height: 14),
                      const AppText('恢复将合并到本机，不清空已有书架和书签；同一本书保留更新时间较新的进度。'),
                      const Divider(height: 24),
                      Row(
                        children: [
                          const Expanded(child: AppText('同时恢复外观与阅读偏好')),
                          AppControls.toggle(
                            context,
                            key: const ValueKey('backup-import-preferences'),
                            value: _preferences,
                            onChanged: _busy == null
                                ? (value) =>
                                      setState(() => _preferences = value)
                                : null,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      GlassTextButton(
                        key: const ValueKey('backup-confirm'),
                        onPressed: _busy == null ? _restore : null,
                        child: const AppText('确认合并恢复'),
                      ),
                      GlassTextButton(
                        onPressed: _busy == null
                            ? () => setState(() => _preview = null)
                            : null,
                        child: const AppText('取消恢复'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (_legadoPreview case final preview?) ...[
              const SizedBox(height: 24),
              LoadedContentItem(
                index: 0,
                child: sectionHeader(
                  context,
                  'Legado 识别结果',
                  '',
                  code: 'MIGRATION / LEGADO PREVIEW',
                ),
              ),
              const SizedBox(height: 14),
              LoadedContentItem(
                index: 1,
                child: ContentPanel(
                  key: const ValueKey('legado-preview'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppText(
                        '${preview.entries.length} 本可加入书架'
                        '${preview.ignored > 0 ? ' · 跳过 ${preview.ignored} 条无效或重复记录' : ''}',
                      ),
                      if (_legadoSource case final source?) ...[
                        const SizedBox(height: 6),
                        AppText(
                          '来源：$source',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (_legadoBackupLabels.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        AppText(
                          '完整备份包含：${_legadoBackupLabels.join('、')}',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      AppText(
                        _legadoInstructions(
                          preview.entries
                              .where(
                                (entry) => PendingBook.isLocalOrigin(
                                  entry.origin,
                                  entry.bookUrl,
                                ),
                              )
                              .length,
                          preview.entries.length,
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.6,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),
                      AppText('书单预览', style: appListTitleStyle(context)),
                      const SizedBox(height: 6),
                      for (final entry in preview.entries.take(12))
                        AppText(
                          '· 《${entry.title}》'
                          '${entry.author.isEmpty ? '' : ' / ${entry.author}'}',
                          style: appListDetailStyle(context),
                        ),
                      if (preview.entries.length > 12)
                        AppText(
                          '还有 ${preview.entries.length - 12} 本',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      const SizedBox(height: 18),
                      GlassTextButton(
                        key: const ValueKey('legado-start'),
                        onPressed: _busy == null ? _startLegadoImport : null,
                        child: AppText(
                          _legadoResult == null ? '加入书架并导入' : '再次加入书架并导入',
                        ),
                      ),
                      GlassTextButton(
                        onPressed: _busy == null
                            ? () => setState(() {
                                _legadoPreview = null;
                                _legadoResult = null;
                                _legadoSource = null;
                                _legadoBackupBytes = null;
                                _legadoBackupLabels = const [];
                              })
                            : null,
                        child: const AppText('取消导入'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (_legadoResult case final result?) ...[
              const SizedBox(height: 24),
              LoadedContentItem(
                index: 0,
                child: sectionHeader(
                  context,
                  '导入结果',
                  '',
                  code: 'MIGRATION / RESULT',
                ),
              ),
              const SizedBox(height: 14),
              LoadedContentItem(
                index: 1,
                child: ContentPanel(
                  key: const ValueKey('legado-result'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppText(
                        '已加入 ${result.added} 本 · 已在书架 ${result.skipped} 本'
                        '${result.added + result.skipped == result.total ? '' : ' · 共 ${result.total} 本'}',
                      ),
                      const SizedBox(height: 6),
                      AppText(
                        _legadoInstructions(result.local, result.added),
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.6,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (result.backup case final backup?) ...[
                        const SizedBox(height: 18),
                        _backupResult(context, backup),
                      ],
                      if (result.backupError case final error?) ...[
                        const SizedBox(height: 14),
                        AppText(
                          error,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );

  String _date(int timestamp) {
    try {
      return DateTime.fromMillisecondsSinceEpoch(
        timestamp,
      ).toLocal().toString().substring(0, 16);
    } catch (_) {
      return '未记录';
    }
  }

  Widget _backupResult(BuildContext context, LegadoBackupReport report) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final skipped = [
      for (final item in report.skipped)
        if (!item.toLowerCase().contains('bookshelf.json')) item,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText('其他备份内容', style: appListTitleStyle(context)),
        const SizedBox(height: 6),
        AppText(
          report.summary,
          style: appListDetailStyle(context, color: muted),
        ),
        if (skipped.isNotEmpty) ...[
          const SizedBox(height: 10),
          AppText('未写入的备份项', style: appListDetailStyle(context, color: muted)),
          const SizedBox(height: 4),
          for (final item in skipped)
            AppText(
              '· $item',
              style: appListDetailStyle(context, color: muted),
            ),
        ],
        if (report.failed.isNotEmpty) ...[
          const SizedBox(height: 10),
          AppText(
            '部分条目未导入',
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
          const SizedBox(height: 4),
          for (final item in report.failed)
            AppText(
              '· $item',
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
        ],
      ],
    );
  }
}

String _legadoInstructions(int local, int total) => [
  if (total == 0) '没有新增书籍。',
  if (local > 0) '本地书显示「待导入原文件」，点开书目选择对应的原文件。',
  if (total > local) '联网书显示「待匹配」，点开书目选择书源。',
].join('\n');

class _LegadoImportResult {
  const _LegadoImportResult({
    required this.added,
    required this.local,
    required this.skipped,
    required this.total,
    this.backup,
    this.backupError,
  });

  final int added;
  final int local;
  final int skipped;
  final int total;
  final LegadoBackupReport? backup;
  final String? backupError;
}
