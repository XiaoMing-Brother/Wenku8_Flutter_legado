part of 'pages.dart';

/// 卷首插图选择、布局与移除。
extension _ReaderArtwork on _ReaderPageState {
  Future<void> _volumeIllustrations() async {
    _cancelExitRequest();
    _selection.clear();
    _stopAutoScroll();
    _suspendListeningFollow();
    await pushNovelPage<void>(
      context,
      _readerSurface(
        ReaderVolumeIllustrationsPage(
          novel: _sourceBook,
          chapter: _chapter,
          repository: widget.repository,
          known: {..._preparedContent, _chapter: ?_currentContent},
          reduceMotion: widget.state.reduceMotion,
        ),
      ),
      slot: ReaderVolumeIllustrationsPage,
      reduceMotion: widget.state.reduceMotion,
    );
  }

  void _illustrationLayoutChanged() {
    _illustrationGeneration++;
    final source = _preparedContent[_chapter];
    if (!mounted || source == null) return;
    final position = _currentPosition(bookmark: true);
    if (position != null) _prepareRestore(position);
    final localized = placeIllustrations(
      _automaticContent[_chapter]?.$2 ?? source,
      widget.state.illustrationsFor(
        widget.novel.id,
        chapterId: _sourceBook.chapters[_chapter].id,
      ),
    ).localized(Locale('zh', _readerTextRegion));
    final content = localized.withHiddenLanguages(
      widget.state.hiddenReaderLanguagesFor(widget.novel.id),
      onlyLanguage: widget.state.onlyReaderLanguageFor(widget.novel.id),
    );
    _rebuildReader(() {
      _currentContent = content;
      _unfilteredContent = localized;
      _preparedDisplay[_chapter] = (
        spec: _displaySpec,
        chapter: (content: content, unfiltered: localized),
      );
      _content = Future.value((content: content, error: null));
    });
    _prefetchAdjacent();
  }

  Future<void> _openIllustrationLayout([ReaderQuoteSelection? selected]) async {
    final source = _preparedContent[_chapter];
    final anchor = selected?.anchor;
    if (selected != null &&
        (source == null ||
            anchor == null ||
            anchor.paragraph >= source.paragraphs.length)) {
      return;
    }
    _selection.clear();
    _stopAutoScroll();
    _suspendListeningFollow();
    final inserted = await pushNovelPage<bool>(
      context,
      _readerSurface(
        IllustrationLayoutPage(
          novel: _sourceBook,
          chapter: _chapter,
          state: widget.state,
          repository: widget.repository,
          source: source,
          paragraph: anchor?.paragraph,
        ),
      ),
      slot: IllustrationLayoutPage,
      reduceMotion: widget.state.reduceMotion,
    );
    if (mounted && inserted == true) {
      showNovelFeedback(context, '已嵌入段落之后，长按插图可移除');
    }
  }

  Future<void> _removePlacedIllustration(String id) async {
    if (!await confirmNovelAction(
      context,
      title: '删除插图位置？',
      message: '仅从正文移除这处排版位置，卷末原图和正文保留。',
      destructive: true,
      confirmLabel: '删除插图位置',
      reduceMotion: widget.state.reduceMotion,
    )) {
      return;
    }
    try {
      await widget.state.removeIllustration(widget.novel.id, id);
    } catch (_) {
      if (mounted) showNovelFeedback(context, '插图位置移除失败，请重试');
    }
  }
}
