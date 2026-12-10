part of 'pages.dart';

/// 正文修正、本章缓存与阅读中换源。
extension _ReaderEditing on _ReaderPageState {
  /// 人工修正当前章节的正文：只对已缓存的章节开放，保存后重新加载本章。
  Future<void> _editChapterContent() async {
    final repository = widget.repository;
    final book = _sourceBook;
    final content = _currentContent;
    if (content == null || book.chapters.isEmpty) return;
    if (repository is! OfflineNovelRepository) {
      showNovelFeedback(context, '本地书籍请到「本地书库」编辑', haptic: HapticCue.error);
      return;
    }
    final chapter = book.chapters[_chapter];
    final cached =
        repository.cache.book(book.id)?.chapterIds.contains(chapter.id) ??
        false;
    if (!cached) {
      showNovelFeedback(context, '本章尚未缓存，先缓存本章再编辑');
      return;
    }
    final paragraphs = await showJellySheet<List<String>>(
      context: context,
      reduceMotion: widget.state.reduceMotion,
      heightFactor: .9,
      builder: (_) => ReaderContentEditor(
        chapterTitle: chapter.title,
        paragraphs: content.paragraphs,
      ),
    );
    if (paragraphs == null || !mounted) return;
    final saved = await repository.saveEditedChapter(
      book.id,
      chapter.id,
      paragraphs,
    );
    if (!mounted) return;
    if (!saved) {
      showNovelFeedback(context, '保存失败，请重试', haptic: HapticCue.error);
      return;
    }
    showNovelFeedback(context, '已保存本章正文');
    final future = _loadContent(refresh: true);
    _rebuildReader(() => _content = future);
    await future;
  }

  /// 只缓存当前这一章：阅读中遇到需要留存的章节时不必回书架。
  void _cacheCurrentChapter() {
    final repository = widget.repository;
    final book = _sourceBook;
    if (repository is! OfflineNovelRepository) {
      showNovelFeedback(context, '本地书籍无需缓存', haptic: HapticCue.error);
      return;
    }
    if (book.chapters.isEmpty) return;
    final chapter = book.chapters[_chapter];
    final cached =
        repository.cache.book(book.id)?.chapterIds.contains(chapter.id) ??
        false;
    if (cached) {
      showNovelFeedback(context, '「${chapter.title}」已在缓存中');
      return;
    }
    // 单章任务会和整本任务共用同一条队列；已有任务在跑时直接提示。
    if (repository.jobFor(book.id)?.active == true) {
      showNovelFeedback(context, '正在缓存这本书，稍等片刻');
      return;
    }
    AppHaptics.play(context, HapticCue.action);
    repository.download(book, chapterIds: {chapter.id});
    showNovelFeedback(context, '正在缓存「${chapter.title}」');
  }

  Future<void> _readerSwitchSource() async {
    final repository = widget.repository;
    final library = repository is OfflineNovelRepository
        ? repository.bookSources
        : null;
    if (library == null) {
      showNovelFeedback(context, '当前版本未启用书源，无法换源', haptic: HapticCue.error);
      return;
    }
    final current = _sourceBook;
    Novel? candidate;
    try {
      await library.prepare();
      if (!mounted) return;
      candidate = await showJellySheet<Novel>(
        context: context,
        reduceMotion: widget.state.reduceMotion,
        heightFactor: .82,
        maxWidth: 720,
        builder: (_) => SourceSwitchSheet(
          novel: current,
          repository: repository,
          library: library,
        ),
      );
    } on Object catch (error) {
      if (mounted) {
        showNovelFeedback(
          context,
          error is FormatException ? error.message : '书源列表暂时无法打开',
          haptic: HapticCue.error,
        );
      }
      return;
    }
    if (!mounted || candidate == null) return;
    final chosen = candidate;
    _savePosition(notify: false);
    try {
      final Novel switched;
      if (repository is OfflineNovelRepository) {
        switched = await repository.switchSource(current, chosen);
      } else {
        switched = await library.switchSource(current, chosen);
      }
      _sourceChanged = true;
      await widget.state.applySourceSwitch(
        current,
        switched,
        includeActiveReader: true,
      );
      widget.onSourceSwitched?.call(switched);
      if (!mounted) return;
      showNovelFeedback(
        context,
        '已切换到「${switched.source?.sourceName ?? '新书源'}」',
        haptic: HapticCue.success,
      );
      await _exitReader();
    } on Object catch (error) {
      if (mounted) {
        showNovelFeedback(
          context,
          error is FormatException ? error.message : '换源失败，请稍后重试',
          haptic: HapticCue.error,
        );
      }
    }
  }
}
