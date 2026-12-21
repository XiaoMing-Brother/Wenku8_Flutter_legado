part of 'pages.dart';

/// 详情页书架与分享动作：入架提示、分类选择、分享与复制链接。
extension _DetailShelf on _DetailPageState {

  Future<void> _openReadRecord() async {
    await showJellySheet<void>(
      context: context,
      reduceMotion: _reduceMotion,
      heightFactor: .82,
      maxWidth: 620,
      builder: (_) => BookReadRecordSheet(
        state: state,
        bookId: novel.id,
        title: _displayTitle.trim(),
      ),
    );
  }

  Future<void> _shareBook() async {
    final author = _displayAuthor.trim();
    final source = novel.source;
    final url = source?.bookUrl.trim() ?? '';
    final text = [
      _displayTitle.trim(),
      if (author.isNotEmpty) '作者：$author',
      if (_sourceName.trim().isNotEmpty) '书源：$_sourceName',
      if (url.isNotEmpty) url,
    ].join('\n');
    try {
      await LocalPlatform.shareText(text);
    } on Object {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) {
        showNovelFeedback(context, '分享未完成，书籍信息已复制', haptic: HapticCue.error);
      }
    }
  }

  Future<void> _copyChapterLink() async {
    final bookUrl = novel.source?.bookUrl.trim() ?? '';
    final chapter = _resumeChapter;
    if (bookUrl.isEmpty || chapter == null) {
      showNovelFeedback(context, '还没有可复制的章节', haptic: HapticCue.error);
      return;
    }
    final chapterId = novel.chapters[chapter].id;
    await Clipboard.setData(ClipboardData(text: '$bookUrl#$chapterId'));
    if (mounted) {
      showNovelFeedback(context, '本章链接已复制', haptic: HapticCue.success);
    }
  }

  Future<void> _copyTocLink(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) {
      showNovelFeedback(context, '目录链接已复制', haptic: HapticCue.success);
    }
  }

  void _scrollToTop() {
    if (!_detailScroll.hasClients) return;
    if (_reduceMotion) {
      _detailScroll.jumpTo(0);
      return;
    }
    _detailScroll.animateTo(
      0,
      duration: NovelMotion.enter,
      curve: NovelMotion.ease,
    );
  }

  /// 书架里同名同作者的其它副本：只在未入架时用于冲突提示。
  List<int> get _shelfCopies {
    final signature = Object.hash(
      state.shelf.length,
      state.shelfRevision(novel.id),
      novel.title,
      novel.author,
    );
    if (signature != _shelfCopySignature) {
      _shelfCopySignature = signature;
      _shelfCopyCache = _collectShelfCopies();
    }
    return _shelfCopyCache;
  }

  List<int> _collectShelfCopies() {
    final title = novel.title.trim();
    final author = novel.author.trim();
    if (title.isEmpty || state.contains(novel.id)) return const [];
    final copies = <int>[];
    for (final id in state.shelf) {
      if (id == novel.id || isLocalBook(id)) continue;
      final other = state.cachedNovel(id);
      if (other == null) continue;
      if (other.title.trim() == title && other.author.trim() == author) {
        copies.add(id);
      }
    }
    return List.unmodifiable(copies);
  }

  /// 加入书架后依次提示「点击移出」→「长按分类」，两条各停一拍。
  void _runShelfHints() {
    _shelfHintTimer?.cancel();
    _rebuild(() {
      _shelfHintRemove = true;
      _shelfHintGroup = false;
    });
    _shelfHintTimer = Timer(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      _rebuild(() {
        _shelfHintRemove = false;
        _shelfHintGroup = true;
      });
      _shelfHintTimer = Timer(const Duration(milliseconds: 1400), () {
        if (!mounted) return;
        _rebuild(() => _shelfHintGroup = false);
      });
    });
  }

  Future<void> _chooseShelfCategory() async {
    if (isLocalBook(novel.id)) return;
    final group = await chooseBookCategory(
      context,
      state.organization,
      bookId: novel.id,
      reduceMotion: _reduceMotion,
    );
    if (group == null || !mounted) return;
    try {
      await state.organization.assign(novel.id, group);
      if (mounted) {
        showNovelFeedback(
          context,
          '已归入「${state.organization.nameOf(group)}」',
          haptic: HapticCue.success,
        );
      }
    } catch (_) {
      if (mounted) {
        showNovelFeedback(context, '分类保存失败，请重试', haptic: HapticCue.error);
      }
    }
  }

  /// 已入架的移出流程：先确认，缓存存在时再让用户选择是否一并清除。
  Future<void> _removeBookFromShelf() async {
    final offline = repository is OfflineNovelRepository
        ? repository as OfflineNovelRepository
        : null;
    final saved = offline?.cache.book(novel.id);
    final copies = _shelfCopies;
    var clearCache = false;
    if (saved != null && saved.bytes > 0) {
      final choice = await showGlassMenu<String>(
        context: context,
        reduceMotion: _reduceMotion,
        builder: (menu) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlassMenuItem(
              label: '移出书架（保留缓存 ${formatCacheBytes(saved.bytes)}）',
              icon: CupertinoIcons.book,
              onPressed: () => Navigator.pop(menu, 'keep'),
            ),
            GlassMenuItem(
              order: 1,
              label: '移出并清除缓存',
              icon: CupertinoIcons.trash,
              onPressed: () => Navigator.pop(menu, 'clear'),
            ),
          ],
        ),
      );
      if (!mounted || choice == null) return;
      clearCache = choice == 'clear';
    }
    final cacheLine = clearCache
        ? '离线正文与插图缓存会一并清除。'
        : saved != null && saved.bytes > 0
        ? '离线缓存会保留。'
        : '';
    final copyLine = copies.isEmpty
        ? ''
        : '书架里还有 ${copies.length} 个同名同作者的副本，只移出当前这本。';
    final confirmed = await confirmNovelAction(
      context,
      title: '移出书架？',
      message: '「${novel.title}」会从书架移除，阅读进度、书签与笔记保留。$cacheLine$copyLine',
      destructive: true,
      confirmLabel: '移出书架',
      reduceMotion: _reduceMotion,
    );
    if (!confirmed || !mounted) return;
    final addedAt = state.addedAt(novel.id);
    try {
      await state.setShelfMembership(novel.id, false);
      if (clearCache) {
        offline?.cancel(novel.id);
        await offline?.cache.removeBook(novel.id);
      }
    } catch (_) {
      if (mounted) {
        showNovelFeedback(context, '书架操作保存失败，请重试', haptic: HapticCue.error);
      }
      return;
    }
    _shelfHintTimer?.cancel();
    if (mounted) {
      _rebuild(() {
        _shelfHintRemove = false;
        _shelfHintGroup = false;
      });
    }
    final revision = state.shelfRevision(novel.id);
    if (!mounted) return;
    showNovelFeedback(
      context,
      clearCache ? '已移出书架并清除缓存' : '已移出书架，缓存和阅读进度保留',
      actionLabel: '撤销',
      action: () async {
        if (!state.contains(novel.id) &&
            state.shelfRevision(novel.id) == revision) {
          await state.setShelfMembership(
            novel.id,
            true,
            novel: novel,
            restoredAddedAt: addedAt,
          );
        }
      },
    );
  }

  Future<void> _toggleShelf() async {
    if (_shelfChanging) return;
    final wasInShelf = state.contains(novel.id);
    _rebuild(() => _shelfChanging = true);
    try {
      await state.toggleShelf(novel.id, novel: novel);
      if (!wasInShelf && state.contains(novel.id)) _runShelfHints();
    } catch (_) {
      if (mounted) {
        showNovelFeedback(context, '书架操作保存失败，请重试', haptic: HapticCue.error);
      }
    } finally {
      if (mounted) _rebuild(() => _shelfChanging = false);
    }
  }

  Future<void> _configureLocalBook() async {
    final local = repository is OfflineNovelRepository
        ? (repository as OfflineNovelRepository).local
        : null;
    if (local == null) return;
    final result = await pushNovelPage<LocalBookEditResult>(
      context,
      LocalBookEditor(book: novel, books: local, library: state),
      reduceMotion: _reduceMotion,
    );
    if (!mounted) return;
    if (result == LocalBookEditResult.hidden ||
        result == LocalBookEditResult.deleted ||
        result == LocalBookEditResult.regrouped) {
      if (!LibraryWorkspace.close(context)) Navigator.pop(context);
    } else if (result == LocalBookEditResult.saved) {
      _rebuild(() => _coverNovel = novel);
    }
  }
}
