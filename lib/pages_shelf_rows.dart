part of 'pages.dart';

/// 列表行可选显示项：key 对应 [ShelfRowDisplay]，其后是标题与说明。
const _shelfRowDisplayOptions = <(String, String, String)>[
  ('author', '作者', '书名下方显示作者'),
  ('category', '分类', '与作者同一行，显示书架分类'),
  ('progressBar', '阅读进度条', '每本书下方的细进度条'),
  ('progressLabel', '章节位置', '进度条右侧的 12/340 或已读完'),
  ('latestChapter', '最新章节', '追加一行：最新章节标题'),
  ('unreadCount', '未读章节数', '追加一行：还剩多少章未读'),
  ('wordCount', '字数', '追加一行：全书字数'),
  ('lastRead', '最近阅读', '追加一行：上次读到的时间'),
  ('source', '书籍来源', '追加一行：书源名或本地'),
];

/// 书架页列表与宫格行：书行、分类副信息、进度与行显示设置。
extension _ShelfRows on _ShelfPageState {
  Widget _unresolvedRow(int id, {required bool pending, required bool grid}) {
    if (pending) {
      return grid
          ? BookGridSkeleton(label: '正在载入书籍 $id')
          : BookRowSkeleton(label: '正在载入书籍 $id');
    }
    void retry() {
      _rebuild(() {
        _requests[id] = _resolve(id);
      });
    }

    if (grid) {
      return BookGridFailure(id: id, onRetry: retry);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Row(
        children: [
          const ArchiveIcon(CupertinoIcons.book, size: 26),
          const SizedBox(width: 15),
          Expanded(child: AppText('书籍 $id 暂未载入')),
          GlassTextButton(onPressed: retry, child: const AppText('重试')),
        ],
      ),
    );
  }

  String _progressLabel(Novel book) => isPendingBook(book.id)
      ? state.pendingBook(book.id)?.shelfLabel ?? '待匹配'
      : !state.hasRead(book.id)
      ? '未读'
      : state.finishedReading(book)
      ? '已读完'
      : (book.chapters.isNotEmpty || book.chapterCount > 0)
      ? '${state.chapterForNovel(book) + 1}/${book.chapters.isNotEmpty ? book.chapters.length : book.chapterCount}'
      : '第 ${state.chapterFor(book.id) + 1} 章';

  Widget _gridRow(BuildContext context, Novel book) => BookGridTile(
    key: ValueKey('shelf-grid-book-${book.id}'),
    book: book,
    sourceLabel: isPendingBook(book.id)
        ? state.pendingBook(book.id)?.shelfLabel ?? '待匹配'
        : state.combinedShelf
        ? bookshelfSource(book.id, _offline)
        : null,
    coverHeroTag: CoverHeroTag(this, book.id),
    progress: _progressLabel(book),
    onTap: () => openDetail(
      context,
      book,
      state,
      widget.repository,
      coverHeroTag: CoverHeroTag(this, book.id),
      fromCache: _cacheOnly,
      entry: ReadingEntry.shelf,
    ),
  );

  Widget _row(BuildContext context, Novel book) {
    final display = state.shelfRowDisplay;
    final progress = _readingProgress(book);
    return NovelRow(
      key: ValueKey('shelf-book-${book.id}'),
      novel: book,
      sourceLabel: isPendingBook(book.id)
          ? state.pendingBook(book.id)?.shelfLabel ?? '待匹配'
          : state.combinedShelf
          ? bookshelfSource(book.id, _offline)
          : null,
      supportingText: switch (state.pendingBook(book.id)?.isLocalReference) {
        true => '点开选择原文件',
        false => '点开自动搜索书源',
        null => null,
      },
      code: isPendingBook(book.id) ? 'PENDING' : null,
      showAuthor: display.author,
      sourceText: display.category ? _shelfCategoryLabel(book.id) : null,
      meta: _metaLine(book),
      coverHeroTag: CoverHeroTag(this, book.id),
      onTap: () => openDetail(
        context,
        book,
        state,
        widget.repository,
        coverHeroTag: CoverHeroTag(this, book.id),
        fromCache: _cacheOnly,
        entry: ReadingEntry.shelf,
      ),
      progress: display.progressBar || display.progressLabel ? progress : null,
      progressBar: display.progressBar,
      progressLabel: display.progressLabel && progress != null
          ? _progressLabel(book)
          : null,
      reduceMotion: state.reduceMotion,
    );
  }

  /// 分类只作为可选信息出现：未分类、阅读状态（已由进度条表达）与作者派生
  /// 分组都不标注。
  String? _shelfCategoryLabel(int id) {
    final group = state.organization.groupOf(id);
    if (group == LocalLibraryPreferences.unfiled) return null;
    if (LocalLibraryPreferences.isReadingFilter(group)) return null;
    if (LocalLibraryPreferences.categoryAuthor(group) != null) return null;
    return state.organization.nameOf(group);
  }

  /// 追加信息行：按用户启用的项拼接，全部关闭时返回 null。
  String? _metaLine(Novel book) {
    final display = state.shelfRowDisplay;
    final parts = <String>[];
    if (display.latestChapter && book.chapters.isNotEmpty) {
      final title = book.chapters.last.title.trim();
      if (title.isNotEmpty) parts.add(title);
    }
    if (display.unreadCount) {
      final count = _unreadChapters(book);
      if (count > 0) parts.add('未读 $count 章');
    }
    if (display.wordCount) {
      final words = formatShelfWordCount(book.wordCount);
      if (words != null) parts.add(words);
    }
    if (display.lastRead) {
      final at = state.lastReadAt(book.id);
      if (at > 0) parts.add(_lastReadLabel(at));
    }
    if (display.source) {
      final source = bookshelfSource(book.id, _offline).trim();
      if (source.isNotEmpty) parts.add(source);
    }
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// 未读章节数：没读过的书整本都算未读。
  int _unreadChapters(Novel book) {
    if (isPendingBook(book.id)) return 0;
    final count = book.chapters.isEmpty
        ? book.chapterCount
        : book.chapters.length;
    if (count <= 0) return 0;
    if (!state.hasRead(book.id)) return count;
    return (count - state.chapterForNovel(book) - 1).clamp(0, count);
  }

  String _lastReadLabel(int millis) {
    final at = DateTime.fromMillisecondsSinceEpoch(millis);
    final delta = DateTime.now().difference(at);
    if (delta.inMinutes < 1) return '刚刚读过';
    if (delta.inMinutes < 60) return '${delta.inMinutes} 分钟前读过';
    if (delta.inHours < 24) return '${delta.inHours} 小时前读过';
    if (delta.inDays < 30) return '${delta.inDays} 天前读过';
    final month = at.month.toString().padLeft(2, '0');
    final day = at.day.toString().padLeft(2, '0');
    return '${at.year}-$month-$day 读过';
  }

  Widget _rowDisplaySection(BuildContext context) {
    final display = state.shelfRowDisplay;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (key, label, hint) in _shelfRowDisplayOptions)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppText(
                        label,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      AppText(
                        hint,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.3,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                AppControls.toggle(
                  context,
                  key: ValueKey('shelf-row-display-$key'),
                  value: display.valueOf(key),
                  onChanged: (value) => unawaited(
                    state
                        .setShelfRowDisplay(display.withValue(key, value))
                        .catchError((Object _) {
                          if (mounted) {
                            showNovelFeedback(this.context, '列表显示保存失败，请重试');
                          }
                        }),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// 章位置 + 章内 fraction 折算成整本进度；未读、待匹配返回 null。
  double? _readingProgress(Novel book) {
    if (isPendingBook(book.id) || !state.hasRead(book.id)) return null;
    if (state.finishedReading(book)) return 1;
    final count = book.chapters.isEmpty
        ? book.chapterCount
        : book.chapters.length;
    if (count <= 0) return null;
    final within = state.positionFor(book.id)?.fraction ?? 0;
    return ((state.chapterForNovel(book) + within) / count).clamp(0.0, 1.0);
  }

  /// 书架为空或筛选后无结果时占满内容区，避免只剩一行提示或被工具栏切碎。
  Widget _emptyShelfBody(BuildContext context, {required bool hasAny}) {
    final filtered = !_cacheOnly && hasAny;
    final showToolbar = filtered || _standaloneSearch;
    final top =
        MediaQuery.paddingOf(context).top + FrostedHeader.toolbarHeight + 20;
    final bottom = DockLayout.scrollPaddingOf(context);
    return CustomScrollView(
      key: const PageStorageKey('shelf-empty'),
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (showToolbar)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(24, top, 24, 0),
            sliver: SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _lowerShelfToolbar(0),
              ),
            ),
          ),
        SliverFillRemaining(
          // ContentNotice 内部带 LayoutBuilder，不能让 SliverFillRemaining 走
          // intrinsic 高度计算；这里按滚动体分配剩余高度。
          hasScrollBody: true,
          child: Padding(
            padding: EdgeInsets.fromLTRB(24, showToolbar ? 0 : top, 24, bottom),
            child: _emptyShelfNotice(filtered: filtered),
          ),
        ),
      ],
    );
  }

  Widget _emptyShelfNotice({required bool filtered}) {
    final searching = _query.text.trim().isNotEmpty;
    if (searching || filtered) {
      return ContentNotice(
        icon: CupertinoIcons.search,
        title: '没有符合条件的书',
        message: '换个关键词、分类或阅读状态再试。',
        actionLabel: searching ? '清除搜索' : '清除筛选',
        onRetry: searching
            ? () => _rebuild(_query.clear)
            : () => unawaited(_clearShelfFilters()),
      );
    }
    if (_cacheOnly) {
      return const ContentNotice(
        icon: CupertinoIcons.book,
        title: '没有可离线阅读的书',
        message: '已缓存的收藏和本地导入书籍会显示在这里。',
      );
    }
    return ContentNotice(
      icon: CupertinoIcons.book,
      title: '书架还空着',
      message: '收藏喜欢的书，或点击右上角更多按钮导入书籍。',
      onRetry: _openShelfSearch,
      actionLabel: '搜索图书',
    );
  }

  void _openShelfSearch() {
    final search = widget.onSearch;
    if (search != null) {
      search();
      return;
    }
    _rebuild(() => _standaloneSearch = true);
  }

  Future<void> _clearShelfFilters() async {
    _query.clear();
    try {
      await state.organization.select(LocalLibraryPreferences.all, shelf: true);
    } on FormatException {
      // 「全部」分类始终可用；单次保存失败不影响其它筛选复位。
    }
    await state.setShelfView(filter: 'all', source: 'all');
    if (mounted) _rebuild();
  }
}
