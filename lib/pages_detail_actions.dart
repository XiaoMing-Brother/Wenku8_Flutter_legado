part of 'pages.dart';

/// 详情页顶部栏与操作菜单：返回、分享、缓存、换源等入口。
extension _DetailActions on _DetailPageState {
  Widget _header(BuildContext context) => ArchiveHeaderBar(
    leading: GlassIconButton(
      icon: CupertinoIcons.back,
      label: '返回',
      onPressed: _sourceSwitching
          ? null
          : () {
              if (!LibraryWorkspace.close(context)) Navigator.pop(context);
            },
    ),
    // 极简皮肤不在页眉重复书名：首屏已有大标题，滚动后由内容自身说明。
    title: UiSkinTokens.of(context).modern
        ? const SizedBox.shrink()
        : ArchiveRouteTitle(
            title: _displayTitle.trim().isEmpty ? '图书详情' : _displayTitle,
            code: 'LIBRARY / BOOK DETAIL',
          ),
    actions: [
      GlassIconButton(
        key: const ValueKey('detail-share-button'),
        icon: CupertinoIcons.share,
        label: '分享书籍',
        onPressed: _shareBook,
      ),
      const SizedBox(width: 6),
      if (_sourceSwitching || _refreshing)
        GlassIconButton.custom(
          key: const ValueKey('detail-busy'),
          label: _sourceSwitching ? '正在换源，轻点查看进度' : '正在刷新详情，轻点查看进度',
          onPressed: () => showNovelFeedback(
            context,
            _sourceSwitching ? '正在换源，请稍候' : '正在刷新详情，请稍候',
          ),
          child: const SizedBox(
            width: 18,
            height: 18,
            child: CupertinoActivityIndicator(radius: 9),
          ),
        )
      else
        GlassMenuAnchor(
          child: Builder(
            builder: (anchor) => GlassIconButton(
              key: const ValueKey('detail-actions'),
              icon: CupertinoIcons.ellipsis,
              label: '更多',
              onPressed: () => _openDetailActions(anchor),
            ),
          ),
        ),
    ],
  );

  Future<void> _openDetailActions(BuildContext anchor) async {
    final offline = repository is OfflineNovelRepository
        ? repository as OfflineNovelRepository
        : null;
    final saved = offline?.cache.book(novel.id);
    final caching = offline?.jobFor(novel.id)?.active == true;
    final source = novel.source;
    final bookUrl = source?.bookUrl.trim() ?? '';
    final tocUrl = source?.tocUrl?.trim() ?? '';
    final online = !isLocalBook(novel.id);
    final pinned = state.bookOverrides.isPinned(novel.id);
    final action = await showGlassMenu<String>(
      context: anchor,
      reduceMotion: _reduceMotion,
      builder: (menu) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (online && !isLoading && loadError == null)
            GlassMenuItem(
              key: const ValueKey('detail-refresh'),
              order: 1,
              label: '刷新详情',
              icon: CupertinoIcons.refresh,
              onPressed: () => Navigator.pop(menu, 'refresh'),
            ),
          if (online && novel.chapters.isNotEmpty)
            GlassMenuItem(
              key: const ValueKey('detail-cache'),
              order: 1,
              label: '缓存图书',
              icon: CupertinoIcons.cloud_download,
              onPressed: () => Navigator.pop(menu, 'cache'),
            ),
          if (online && offline != null && (saved != null || caching))
            GlassMenuItem(
              key: const ValueKey('detail-clear-cache'),
              order: 2,
              label: saved == null || saved.bytes <= 0
                  ? '清除缓存'
                  : '清除缓存 · ${formatCacheBytes(saved.bytes)}',
              icon: CupertinoIcons.trash,
              onPressed: () => Navigator.pop(menu, 'clear'),
            ),
          if (online && source != null)
            GlassMenuItem(
              key: const ValueKey('detail-switch-source'),
              order: 3,
              label: '换源',
              icon: CupertinoIcons.arrow_swap,
              onPressed: () => Navigator.pop(menu, 'source'),
            ),
          if (source != null)
            GlassMenuItem(
              key: const ValueKey('detail-source-variable'),
              order: 3,
              label: '设置书源变量',
              icon: CupertinoIcons.slider_horizontal_3,
              onPressed: () => Navigator.pop(menu, 'sourceVariable'),
            ),
          if (source != null && bookUrl.isNotEmpty)
            GlassMenuItem(
              key: const ValueKey('detail-book-variable'),
              order: 3,
              label: '设置书籍变量',
              icon: CupertinoIcons.square_list,
              onPressed: () => Navigator.pop(menu, 'bookVariable'),
            ),
          if (bookUrl.isNotEmpty)
            GlassMenuItem(
              order: 4,
              label: '复制书籍链接',
              icon: CupertinoIcons.doc_on_doc,
              onPressed: () => Navigator.pop(menu, 'copy'),
            ),
          if (bookUrl.isNotEmpty)
            GlassMenuItem(
              key: const ValueKey('detail-copy-chapter'),
              order: 5,
              label: '复制本章链接',
              icon: CupertinoIcons.link,
              onPressed: () => Navigator.pop(menu, 'copyChapter'),
            ),
          if (tocUrl.isNotEmpty && tocUrl != bookUrl)
            GlassMenuItem(
              order: 6,
              label: '复制目录链接',
              icon: CupertinoIcons.list_bullet,
              onPressed: () => Navigator.pop(menu, 'copyToc'),
            ),
          GlassMenuItem(
            key: const ValueKey('detail-read-record'),
            order: 6,
            label: '阅读记录',
            icon: CupertinoIcons.time,
            onPressed: () => Navigator.pop(menu, 'readRecord'),
          ),
          if (state.contains(novel.id) || isLocalBook(novel.id))
            GlassMenuItem(
              key: const ValueKey('detail-category'),
              order: 7,
              label:
                  '分类 · ${state.organization.nameOf(state.organization.groupOf(novel.id))}',
              icon: CupertinoIcons.folder,
              onPressed: () => Navigator.pop(menu, 'category'),
            ),
          if (state.contains(novel.id) && !isLocalBook(novel.id))
            GlassMenuItem(
              key: const ValueKey('detail-pin'),
              order: 8,
              label: pinned ? '取消置顶' : '置顶到书架顶部',
              icon: CupertinoIcons.pin,
              selected: pinned,
              onPressed: () => Navigator.pop(menu, 'pin'),
            ),
          GlassMenuItem(
            key: const ValueKey('detail-change-cover'),
            order: 9,
            label: '更换封面',
            icon: CupertinoIcons.photo,
            onPressed: () => Navigator.pop(menu, 'cover'),
          ),
          if (state.contains(novel.id) || isLocalBook(novel.id))
            GlassMenuItem(
              key: const ValueKey('detail-edit-info'),
              order: 10,
              label: '编辑书籍信息',
              icon: CupertinoIcons.pencil,
              onPressed: () => Navigator.pop(menu, 'info'),
            ),
          GlassMenuItem(
            key: const ValueKey('detail-read-state'),
            order: 11,
            label: '标记阅读状态',
            icon: CupertinoIcons.checkmark_seal,
            onPressed: () => Navigator.pop(menu, 'readState'),
          ),
          GlassMenuItem(
            key: const ValueKey('detail-to-top'),
            order: 12,
            label: '回到顶部',
            icon: CupertinoIcons.arrow_up,
            onPressed: () => Navigator.pop(menu, 'top'),
          ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'refresh':
        await _refreshDetail();
      case 'cache':
        await _openCache();
      case 'clear':
        await _clearCache();
      case 'source':
        await _openSourceSwitch();
      case 'sourceVariable':
        await _editSourceVariable();
      case 'bookVariable':
        await _editBookVariable();
      case 'copy':
        await _copyBookLink(bookUrl);
      case 'copyToc':
        await _copyTocLink(tocUrl);
      case 'copyChapter':
        await _copyChapterLink();
      case 'readRecord':
        await _openReadRecord();
      case 'category':
        await _chooseCategory();
      case 'pin':
        await _togglePinned();
      case 'cover':
        await _changeCover();
      case 'info':
        await _editBookInfo();
      case 'readState':
        await _markReadState();
      case 'top':
        _scrollToTop();
    }
  }
}
