import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_interactions.dart';
import 'app_search_field.dart';
import 'app_ui.dart';
import 'book_categories.dart';
import 'book_collection_layout.dart';
import 'book_identity.dart';
import 'book_shelf_content_preferences.dart';
import 'book_shelf_content_projection.dart';
import 'book_sources/batch_change_source_page.dart';
import 'book_tags_sheet.dart';
import 'bookshelf_scope.dart';
import 'catalog.dart';
import 'dock_layout.dart';
import 'feature_pages.dart';
import 'library_source_access.dart';
import 'library_state.dart';
import 'local_library_preferences.dart';
import 'offline_repository.dart';
import 'shelf_selection.dart';

/// 书架批量整理独立成页。
///
/// 书架页只负责浏览与打开书籍；勾选、搜索、分类、换源、标签、缓存与移出都在
/// 这个页面里完成，返回后书架按原来的分类与布局继续显示，不再被浮起的操作条
/// 压住底部空间。
Future<void> openShelfBatch(
  BuildContext context, {
  required LibraryState state,
  required NovelRepository repository,
  List<Novel> books = const [],
  Set<int> selected = const {},
  bool readableOnly = false,
}) => pushNovelPage<void>(
  context,
  ShelfBatchPage(
    state: state,
    repository: repository,
    books: books,
    selected: selected,
    readableOnly: readableOnly,
  ),
  reduceMotion: state.reduceMotion,
);

class ShelfBatchPage extends StatefulWidget {
  const ShelfBatchPage({
    super.key,
    required this.state,
    required this.repository,
    this.books = const [],
    this.selected = const {},
    this.readableOnly = false,
  });
  final LibraryState state;
  final NovelRepository repository;

  /// 书架已经解析过的书目，用来避免首帧空白。
  final List<Novel> books;
  final Set<int> selected;

  /// 书架当前是否只显示可离线阅读的书；批量页沿用同一可见范围。
  final bool readableOnly;

  @override
  State<ShelfBatchPage> createState() => _ShelfBatchPageState();
}

class _ShelfBatchPageState extends State<ShelfBatchPage> {
  final _query = TextEditingController();
  late final ShelfSelection _selection = ShelfSelection()
    ..selectAll(widget.selected);
  late final Map<int, Novel> _index = {
    for (final book in widget.books) book.id: book,
  };
  final Map<int, Novel> _resolved = {};
  final Set<int> _pending = {};
  late String _scope = widget.state.organization.shelfSelected;
  Set<int> _batchCache = const {};
  bool _busy = false;
  String? _error;

  LibraryState get state => widget.state;

  OfflineNovelRepository? get _offline =>
      widget.repository is OfflineNovelRepository
      ? widget.repository as OfflineNovelRepository
      : null;

  late final Listenable _changes = Listenable.merge([
    state,
    state.historyChanges,
    state.shelfViewChanges,
    state.organization,
    _selection,
    ?_offline,
  ]);

  @override
  void initState() {
    super.initState();
    final offline = _offline;
    if (offline != null &&
        state.combinedShelf &&
        offline.cache.loaded == false) {
      unawaited(offline.loadCache().catchError((Object _) {}));
    }
  }

  @override
  void dispose() {
    _offline?.removeListener(_tickCache);
    _selection.dispose();
    _query.dispose();
    super.dispose();
  }

  Novel? _known(int id) =>
      _offline?.local?.book(id) ??
      _offline?.cache.book(id)?.novel ??
      state.cachedNovel(id) ??
      _resolved[id] ??
      _index[id];

  /// 书架里可能有尚未解析的书目：拿到后再刷新一次列表，避免整页停在占位态。
  void _ensure(int id) {
    if (_known(id) != null || !_pending.add(id)) return;
    unawaited(() async {
      try {
        final book = await widget.repository.find(id);
        if (book == null) return;
        await state.rememberNovel(book);
        if (mounted) setState(() => _resolved[id] = book);
      } catch (_) {
        // 解析失败的书目仍留在列表里，可用书名与 ID 识别。
      } finally {
        _pending.remove(id);
      }
    }());
  }

  int _addedAt(int id) => isLocalBook(id) && state.addedAt(id) == 0
      ? _offline?.local?.importedAt(id) ?? 0
      : state.addedAt(id);

  /// 本页可见的书目：书架全部书目 → 整理范围 → 搜索词 → 置顶优先 + 最近加入。
  List<int> _visibleIds(Set<int> all) {
    final term = _query.text.trim().toLowerCase();
    final pinned = <int>[], rest = <int>[];
    for (final id in all) {
      if (!bookshelfMatchesCategory(
        id,
        state,
        book: _known(id),
        category: _scope,
      )) {
        continue;
      }
      if (term.isNotEmpty) {
        final book = _known(id);
        if (!'$id ${book?.title ?? ''} ${book?.author ?? ''}'
            .toLowerCase()
            .contains(term)) {
          continue;
        }
      }
      (state.bookOverrides.isPinned(id) ? pinned : rest).add(id);
    }
    void sort(List<int> ids) => sortShelfContentIds(
      ids,
      BookShelfContentSort.recentAdded,
      readAt: state.lastReadAt,
      addedAt: _addedAt,
      title: (id) => _known(id)?.title ?? '$id',
    );
    sort(pinned);
    sort(rest);
    return [...pinned, ...rest];
  }

  Set<int> _shelfIds() => bookshelfIds(
    state,
    _offline,
    readableOnly: widget.readableOnly,
    filterSource: false,
    filterCategory: false,
  );

  Map<String, int> _categoryCounts() =>
      countShelfCategories(_shelfIds(), state, bookOf: _known);

  String get _scopeName => state.organization.nameOf(_scope);

  // ── 范围与选择 ─────────────────────────────────────────────────────────

  Future<void> _pickScope() async {
    final organization = state.organization;
    final options = <String, String>{
      for (final entry in organization.enabledCategories.entries)
        if (entry.key != LocalLibraryPreferences.local) entry.key: entry.value,
    };
    if (!options.containsKey(_scope)) {
      options[_scope] = organization.nameOf(_scope);
    }
    final chosen = await showJellySheet<String>(
      context: context,
      reduceMotion: state.reduceMotion,
      size: ArchiveSheetSize.medium,
      builder: (sheet) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ArchiveSection(title: '整理范围', code: 'LIBRARY / SCOPE'),
            const SizedBox(height: 12),
            for (final (index, entry) in options.entries.indexed)
              GlassMenuItem(
                order: index,
                label: entry.value,
                selected: entry.key == _scope,
                onPressed: () => Navigator.pop(sheet, entry.key),
              ),
          ],
        ),
      ),
    );
    if (chosen == null || !mounted || chosen == _scope) return;
    setState(() {
      _scope = chosen;
      _selection.clear();
    });
  }

  // ── 批量动作 ───────────────────────────────────────────────────────────

  Future<void> _openMenu(
    BuildContext anchor, {
    required List<int> visible,
    required Set<int> picked,
  }) async {
    final offline = _offline;
    final canSwitchSource = bookSourceLibraryOf(widget.repository) != null;
    final allSelected = visible.isNotEmpty && visible.every(picked.contains);
    final action = await showGlassMenu<String>(
      context: anchor,
      reduceMotion: state.reduceMotion,
      builder: (menu) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (visible.isNotEmpty)
            GlassMenuItem(
              label: allSelected ? '取消全选' : '全选结果',
              icon: allSelected
                  ? CupertinoIcons.xmark_circle
                  : CupertinoIcons.checkmark_circle,
              onPressed: () => Navigator.pop(menu, 'select-all'),
            ),
          if (picked.isNotEmpty)
            GlassMenuItem(
              order: 1,
              label: '清空选择',
              icon: CupertinoIcons.xmark,
              onPressed: () => Navigator.pop(menu, 'clear'),
            ),
          if (picked.isNotEmpty)
            GlassMenuItem(
              order: 2,
              label: '移动到分类',
              icon: CupertinoIcons.folder,
              onPressed: () => Navigator.pop(menu, 'category'),
            ),
          if (picked.isNotEmpty && canSwitchSource)
            GlassMenuItem(
              order: 3,
              label: '批量换源',
              icon: CupertinoIcons.arrow_swap,
              onPressed: () => Navigator.pop(menu, 'source'),
            ),
          if (picked.isNotEmpty)
            GlassMenuItem(
              order: 4,
              label: '标签与备注',
              icon: CupertinoIcons.tag,
              onPressed: () => Navigator.pop(menu, 'tags'),
            ),
          if (picked.isNotEmpty && offline != null)
            GlassMenuItem(
              order: 5,
              label: '缓存全部章节',
              icon: CupertinoIcons.cloud_download,
              onPressed: () => Navigator.pop(menu, 'download'),
            ),
          if (_batchCache.isNotEmpty)
            GlassMenuItem(
              order: 6,
              label: '停止缓存（${_batchCache.length} 本）',
              icon: CupertinoIcons.stop_circle,
              onPressed: () => Navigator.pop(menu, 'stop-cache'),
            ),
          if (picked.isNotEmpty && offline != null)
            GlassMenuItem(
              order: 7,
              label: '只删除缓存',
              icon: CupertinoIcons.arrow_counterclockwise,
              onPressed: () => Navigator.pop(menu, 'cache'),
            ),
          if (picked.isNotEmpty)
            GlassMenuItem(
              order: 8,
              label: '移出书架（保留缓存）',
              icon: CupertinoIcons.book,
              onPressed: () => Navigator.pop(menu, 'remove'),
            ),
          if (picked.isNotEmpty && offline != null)
            GlassMenuItem(
              order: 9,
              label: '移出并清除缓存',
              icon: CupertinoIcons.trash,
              onPressed: () => Navigator.pop(menu, 'remove-cache'),
            ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'select-all':
        if (allSelected) {
          _selection.clear();
        } else {
          _selection.selectAll(visible);
        }
      case 'clear':
        _selection.clear();
      case 'category':
        await _move(picked);
      case 'source':
        await _switchSource(picked);
      case 'tags':
        await _editTags(picked);
      case 'download':
        await _download(picked);
      case 'stop-cache':
        _stopCache();
      case 'cache':
        await _clearCache(picked);
      case 'remove':
        await _remove(picked, clearCache: false);
      case 'remove-cache':
        await _remove(picked, clearCache: true);
    }
  }

  Future<void> _move(Set<int> ids) async {
    if (_busy || ids.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final organization = state.organization;
      final group = await chooseBookCategory(
        context,
        organization,
        bookIds: ids,
        counts: _categoryCounts(),
        reduceMotion: state.reduceMotion,
      );
      if (group == null || !mounted) return;
      await organization.assignMany(ids, group);
      if (!mounted) return;
      _selection.clear();
      showNovelFeedback(
        context,
        '已将 ${ids.length} 本书移至「${organization.nameOf(group)}」',
      );
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is FormatException
              ? '${error.message}，选择已保留'
              : '分类保存失败，选择已保留，请重试',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _switchSource(Set<int> ids) async {
    final books = [
      for (final id in ids)
        if (!isLocalBook(id) && state.pendingBook(id)?.isLocalReference != true)
          ?_known(id),
    ];
    if (books.isEmpty) {
      showNovelFeedback(context, '没有可换源的联网书籍');
      return;
    }
    final library = bookSourceLibraryOf(widget.repository);
    if (library == null) {
      showNovelFeedback(context, '当前书库不支持书源换源');
      return;
    }
    _selection.clear();
    await pushNovelPage<void>(
      context,
      BatchChangeSourcePage(
        books: books,
        library: library,
        repository: widget.repository,
      ),
      reduceMotion: state.reduceMotion,
    );
  }

  Future<void> _editTags(Set<int> ids) async {
    if (ids.isEmpty) return;
    setState(() => _busy = true);
    final result = await showBookTagsSheet(
      context,
      library: state,
      ids: ids,
      reduceMotion: state.reduceMotion,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (result == null) return;
    showNovelFeedback(
      context,
      result.failed == 0
          ? '已更新 ${result.updated} 本书的标签与备注'
          : '已更新 ${result.updated} 本，${result.failed} 本未保存',
    );
  }

  /// 逐本排队缓存全部章节；进度写在状态行上，可随时停止。
  Future<void> _download(Set<int> ids) async {
    final repository = _offline;
    if (repository == null) {
      showNovelFeedback(context, '当前书库不支持缓存');
      return;
    }
    final targets = {
      for (final id in ids)
        if (!isLocalBook(id) && repository.jobFor(id)?.active != true) id,
    };
    if (targets.isEmpty) {
      showNovelFeedback(context, '所选书籍已在缓存中或无法缓存');
      return;
    }
    final confirmed = await confirmNovelAction(
      context,
      title: '缓存 ${targets.length} 本书？',
      message: '将逐本缓存全部章节，进度显示在列表上方，可随时停止；已缓存章节会保留。',
      confirmLabel: '开始缓存',
      reduceMotion: state.reduceMotion,
    );
    if (!confirmed || !mounted) return;
    setState(() => _batchCache = targets);
    repository.addListener(_tickCache);
    for (final id in targets) {
      final book = _known(id);
      if (book == null) continue;
      repository.download(book);
    }
    if (!targets.any((id) => repository.jobFor(id) != null)) {
      _finishCache('缓存任务未能启动，请稍后重试');
      return;
    }
    setState(() {});
  }

  void _tickCache() {
    if (_batchCache.isEmpty) return;
    final repository = _offline;
    if (repository == null) {
      _finishCache(null);
      return;
    }
    if (_batchCache.every((id) => repository.jobFor(id)?.active != true)) {
      final failed = _batchCache
          .where((id) => repository.jobFor(id)?.phase == DownloadPhase.failed)
          .length;
      _finishCache(
        failed == 0 ? '缓存完成：${_batchCache.length} 本' : '缓存结束，$failed 本失败可重试',
      );
      return;
    }
    if (mounted) setState(() {});
  }

  void _stopCache() {
    final repository = _offline;
    if (repository != null) {
      for (final id in _batchCache) {
        if (repository.jobFor(id)?.active == true) repository.cancel(id);
      }
    }
    _finishCache('已停止缓存，保留已缓存章节');
  }

  void _finishCache(String? message) {
    _offline?.removeListener(_tickCache);
    if (!mounted) return;
    setState(() => _batchCache = const {});
    if (message != null) showNovelFeedback(context, message);
  }

  /// 批量缓存进度；为空表示当前没有批量任务。
  String? get _cacheLabel {
    if (_batchCache.isEmpty) return null;
    final repository = _offline;
    if (repository == null) return null;
    final done = _batchCache
        .where((id) => repository.jobFor(id)?.active != true)
        .length;
    final running = _batchCache
        .map(repository.jobFor)
        .where((job) => job?.active == true)
        .toList();
    final current = running.isEmpty ? null : running.first;
    return current == null
        ? '缓存 $done/${_batchCache.length} 本'
        : '缓存 $done/${_batchCache.length} 本 · ${current.label}';
  }

  Future<void> _clearCache(Set<int> ids) async {
    final cache = _offline?.cache;
    if (cache == null) {
      showNovelFeedback(context, '当前没有可用的缓存目录');
      return;
    }
    final cached = {
      for (final id in ids)
        if (cache.book(id) != null) id,
    };
    if (cached.isEmpty) {
      showNovelFeedback(context, '所选书籍没有缓存');
      return;
    }
    final confirmed = await confirmNovelAction(
      context,
      title: '删除离线缓存？',
      message: '将从本机删除 ${cached.length} 本书的离线正文与插图。书架和阅读进度保留，离线阅读需重新缓存。',
      destructive: true,
      confirmLabel: '删除离线缓存',
      reduceMotion: state.reduceMotion,
    );
    if (!confirmed || !mounted) return;
    try {
      await cache.removeBooks(cached);
    } catch (_) {
      if (mounted) showNovelFeedback(context, '删除缓存失败，请重试');
      return;
    }
    if (!mounted) return;
    showNovelFeedback(context, '已删除 ${cached.length} 本书的缓存');
  }

  /// 批量移出书架；本地导入书交给本地书库流程处理。
  Future<void> _remove(Set<int> ids, {required bool clearCache}) async {
    if (_busy || ids.isEmpty) return;
    FocusScope.of(context).unfocus();
    final removable = {
      for (final id in ids)
        if (state.contains(id) && !isLocalBook(id)) id,
    };
    final skippedLocal = ids.length - removable.length;
    if (removable.isEmpty) {
      showNovelFeedback(context, '本地导入书请点开书籍，在「书籍配置」中移除');
      return;
    }
    final cache = _offline?.cache;
    final confirmed = await confirmNovelAction(
      context,
      title: '移出 ${removable.length} 本书？',
      message: clearCache
          ? '书籍会从书架移除，同时删除本机缓存的正文与插图；阅读进度与标签保留。'
          : '书籍会从书架移除，缓存与阅读进度保留，之后可以重新加入书架。',
      destructive: true,
      confirmLabel: clearCache ? '移出并清除缓存' : '移出书架',
      reduceMotion: state.reduceMotion,
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await state.removeShelfIds(removable);
      if (clearCache) await cache?.removeBooks(removable);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '书架操作保存失败，选择已保留，请重试。';
        });
      }
      return;
    }
    if (!mounted) return;
    _selection.clear();
    final suffix = skippedLocal > 0 ? '；$skippedLocal 本本地书未处理' : '';
    setState(() => _busy = false);
    showNovelFeedback(
      context,
      clearCache
          ? '已移出 ${removable.length} 本并清除缓存$suffix'
          : '已移出 ${removable.length} 本，缓存和阅读进度保留$suffix',
    );
  }

  // ── 构建 ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _changes,
    builder: (context, _) {
      final all = _shelfIds();
      final ids = _visibleIds(all);
      final picked = _selection.intersect(ids);
      final searching = _query.text.trim().isNotEmpty;
      final removeLabel = picked.isEmpty ? '请选择书籍' : '移出 ${picked.length} 本书';
      final geometry = glassActionDockGeometry(
        context,
        primary: removeLabel,
        secondary: '移动到分类',
      );
      final safe = MediaQuery.viewPaddingOf(context);
      final cacheLabel = _cacheLabel;
      return PopScope(
        canPop: !_busy,
        child: ArchiveFeaturePage(
          title: '整理书架',
          code: 'LIBRARY / BATCH',
          canPop: !_busy,
          actions: [
            GlassMenuAnchor(
              child: Builder(
                builder: (anchor) => GlassIconButton(
                  key: const ValueKey('shelf-batch-actions'),
                  icon: CupertinoIcons.ellipsis,
                  label: '整理操作',
                  onPressed: _busy
                      ? null
                      : () => _openMenu(anchor, visible: ids, picked: picked),
                ),
              ),
            ),
          ],
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: featurePadding(context).copyWith(bottom: 12),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppSearchField(
                            inputKey: const ValueKey('shelf-batch-search'),
                            controller: _query,
                            hint: '搜索书名、作者或 ID',
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: AppText(
                                  '共 ${ids.length} 本 · 已选 ${picked.length} 本',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              Flexible(
                                child: GlassTextButton(
                                  key: const ValueKey('shelf-batch-scope'),
                                  compact: true,
                                  onPressed: _busy ? null : _pickScope,
                                  child: AppText(
                                    '范围 · $_scopeName',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (cacheLabel != null) ...[
                            const SizedBox(height: 4),
                            AppText(
                              cacheLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                height: 1.3,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          FeatureError(_error),
                          if (ids.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 24),
                              child: ContentNotice(
                                icon: all.isEmpty
                                    ? CupertinoIcons.tray
                                    : CupertinoIcons.search,
                                title: all.isEmpty ? '书架里还没有书' : '这个范围没有书',
                                message: all.isEmpty
                                    ? '在发现页收藏喜欢的书，或导入本地书籍后再来整理。'
                                    : searching
                                    ? '调整搜索词，或切换到「全部书籍」继续。'
                                    : '切换整理范围，或回到书架查看当前分类。',
                                secondaryAction: all.isEmpty
                                    ? null
                                    : GlassTextButton(
                                        compact: true,
                                        onPressed: () => setState(() {
                                          _query.clear();
                                          _scope = LocalLibraryPreferences.all;
                                        }),
                                        child: const AppText('查看全部书籍'),
                                      ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    sliver: BookCollectionSliver(
                      itemCount: ids.length,
                      itemBuilder: (context, index) {
                        final id = ids[index];
                        final book = _known(id);
                        if (book == null) _ensure(id);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: _row(
                            context,
                            id: id,
                            book: book,
                            chosen: picked.contains(id),
                          ),
                        );
                      },
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(height: geometry.extent + 20),
                  ),
                ],
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: DockUnderlay(contentHeight: geometry.height),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    DockLayout.actionSideInset + safe.left,
                    0,
                    DockLayout.actionSideInset + safe.right,
                    DockLayout.bottomPaddingOf(context, viewPadding: true),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: DockLayout.actionMaxWidth,
                    ),
                    child: _dockActions(context, picked, removeLabel, geometry),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _dockActions(
    BuildContext context,
    Set<int> selected,
    String removeLabel,
    ({bool stacked, double height, double extent}) geometry,
  ) {
    final category = GlassPillButton(
      key: const ValueKey('shelf-batch-category'),
      icon: CupertinoIcons.folder,
      label: '移动到分类',
      height: DockLayout.heightOf(context),
      iconSize: DockLayout.iconSize,
      fontSize: DockLayout.labelFontSize,
      floatingDock: true,
      tonal: true,
      onPressed: _busy || selected.isEmpty ? null : () => _move(selected),
    );
    final remove = GlassPillButton(
      key: const ValueKey('shelf-batch-remove'),
      icon: CupertinoIcons.trash,
      label: removeLabel,
      height: DockLayout.heightOf(context),
      iconSize: DockLayout.iconSize,
      fontSize: DockLayout.labelFontSize,
      floatingDock: true,
      onPressed: _busy || selected.isEmpty
          ? null
          : () => _remove(selected, clearCache: false),
    );
    return ControlMaterialScope.chrome(
      child: SizedBox(
        key: const ValueKey('shelf-batch-action-dock'),
        height: geometry.height,
        child: geometry.stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  remove,
                  const SizedBox(height: DockLayout.actionGap),
                  category,
                ],
              )
            : Row(
                children: [
                  Expanded(flex: 5, child: category),
                  const SizedBox(width: DockLayout.actionGap),
                  Expanded(flex: 7, child: remove),
                ],
              ),
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    required int id,
    required Novel? book,
    required bool chosen,
  }) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final organization = state.organization;
    final category = organization.nameOf(organization.groupOf(id));
    final author = book?.author ?? '';
    final source = state.combinedShelf ? bookshelfSource(id, _offline) : null;
    final cached = (_offline?.cache.book(id)?.cachedCount ?? 0) > 0;
    final meta = [category, ?source, if (cached) '已缓存'].join(' · ');
    return Semantics(
      selected: chosen,
      child: ContentPanel(
        key: ValueKey('shelf-batch-book-$id'),
        onTap: _busy ? null : () => _selection.toggle(id),
        child: Row(
          children: [
            book != null
                ? NovelCover(book, width: 40, height: 56)
                : const SizedBox(width: 40, height: 56),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    book?.title ?? '书籍 #$id',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  AppText(
                    author.isEmpty ? '作者未知' : author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, height: 1.4, color: muted),
                  ),
                  const SizedBox(height: 4),
                  AppText(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, height: 1.4, color: muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ArchiveSelectionMark(selected: chosen),
          ],
        ),
      ),
    );
  }
}
