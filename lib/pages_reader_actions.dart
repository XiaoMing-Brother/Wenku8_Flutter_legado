part of 'pages.dart';

/// 阅读页的工具面板、工具栏动作、交接与查找入口。
extension _ReaderActions on _ReaderPageState {
  Future<void> _settings({
    bool bookmarks = false,
    String? initialTab,
    ReaderToolsScope scope = ReaderToolsScope.all,
    bool fromDock = true,
  }) async {
    _cancelExitRequest();
    if (_toolsOpen || _catalogueOpen || _findOpen) return;
    _selection.clear();
    _stopAutoScroll();
    _toolsOpen = true;
    _followTicket++;
    _followScroll.cancel();
    final preview = ValueNotifier(false);

    try {
      final position = _currentPosition();
      final action = await showJellySheet<ReaderToolAction>(
        context: context,
        anchor: fromDock ? _readerDockAnchor : null,
        sourceContext: !fromDock || _chrome.value == 0
            ? null
            : _readerDockKey.currentContext,
        reduceMotion: widget.state.reduceMotion,
        previewing: preview,
        navigable: true,
        maxWidth: 720,
        maxHeight: math.min(760, MediaQuery.sizeOf(context).height * .86),
        surfaceWrapper: _readerSurface,
        builder: (sheetContext) => ReaderTools(
          pausedReplaceIds: _pausedReplaceIds,
          onReaderExtra: (kind) =>
              _readerExtra(kind, hostContext: sheetContext),
          novel: _sourceBook,
          state: widget.state,
          position: position,
          onAddBookmark: _addBookmark,
          rangeContextResolver: _annotationRangeContext,
          onFontSize: (value) => _applyTypography(fontSize: value),
          onLineHeight: (value) => _applyTypography(lineHeight: value),
          onFontPreview: (value) =>
              _applyTypography(fontSize: value, persist: false),
          onLineHeightPreview: (value) =>
              _applyTypography(lineHeight: value, persist: false),
          onPreviewChanged: (value) {
            _typographyPreviewing = value;
            preview.value = value;
          },
          onReset: _resetTypography,
          initialBookmarks: bookmarks,
          initialTab: initialTab,
          scope: scope,
          canHandoff: _canHandoff(sheetContext),
          listeningBuilder: _listening == null
              ? null
              : (sheetContext) => ListeningPanel(
                  controller: _listening!,
                  novel: _sourceBook,
                  chapter: _chapter,
                  paragraph: position?.paragraphIndex ?? 0,
                  embedded: true,
                  languages: _unfilteredContent?.languages ?? const {},
                  onOpenReader: (target) async {
                    final route = ModalRoute.of(sheetContext);
                    Navigator.pop(sheetContext);
                    if (route != null) await route.completed;
                    if (mounted) await _openListeningReader(target);
                  },
                ),
          onPreferencesChanged: _applyReaderPreferences,
          onStyleScopeChanged: _applyStyleScope,
          onReaderTypefaceChanged: _applyReaderTypeface,
          onUsePublisherFont: _setUsePublisherFont,
          languages: _unfilteredContent?.languages ?? const {},
          onHiddenLanguagesChanged: _applyHiddenLanguages,
          onIllustrations: isLocalBook(widget.novel.id)
              ? null
              : () => Navigator.pop(
                  sheetContext,
                  const ReaderOpenIllustrations(),
                ),
        ),
      );
      if (!mounted) return;
      await _handleReaderAction(action);
    } finally {
      _toolsOpen = false;
      _typographyPreviewing = false;
      preview.dispose();
      _listeningTarget = null;
      if (mounted) _listeningChanged();
      _savePosition(notify: false);
    }
  }

  Future<void> _handleReaderAction(ReaderToolAction? action) async {
    switch (action) {
      case ReaderSeekProgress(:final fraction):
        await _seekProgress(fraction);
      case ReaderSeekBookProgress(:final chapter, :final fraction):
        if (chapter == _chapter) {
          await _seekProgress(fraction);
        } else {
          _go(
            chapter,
            position: ReadingPosition(
              chapter: chapter,
              chapterId: _sourceBook.chapters[chapter].id,
              offset: 0,
              fraction: fraction,
              contentRevision: 'current',
              fontSize: _fontSize,
              width: 0,
              updatedAt: DateTime.now().millisecondsSinceEpoch,
            ),
          );
        }
      case ReaderOpenBookmark(:final bookmark):
        final chapter = widget.state.chapterForPosition(
          _sourceBook,
          bookmark.position,
        );
        if (chapter != null) {
          _go(chapter, position: bookmark.position, highlightBookmark: true);
        }
      case ReaderOpenFind():
        // The settings surface has fully collapsed before opening the next.
        _toolsOpen = false;
        await _findInChapter();
      case ReaderOpenListening():
        _toolsOpen = false;
        await _settings(scope: ReaderToolsScope.listening, fromDock: false);
      case ReaderStartAutoScroll():
        _toolsOpen = false;
        _startAutoScroll();
      case ReaderOpenIllustrations():
        _toolsOpen = false;
        await _openIllustrationLayout();
      case ReaderOpenHandoff():
        _toolsOpen = false;
        await _openHandoff();
      case null:
        break;
    }
  }

  Future<void> _openHandoff() async {
    if (_toolsOpen || _catalogueOpen || _findOpen || _detailsOpen) return;
    final sync = LanSyncScope.maybeOf(context);
    final position = _currentPosition();
    if (!_canHandoff(context) || sync == null || position == null) return;
    _cancelExitRequest();
    _selection.clear();
    _stopAutoScroll();
    _followTicket++;
    _followScroll.cancel();
    _toolsOpen = true;
    try {
      await showJellySheet<void>(
        context: context,
        reduceMotion: widget.state.reduceMotion,
        surfaceWrapper: _readerSurface,
        size: ArchiveSheetSize.large,
        builder: (_) => LanSendBookSheet(
          sync: sync,
          book: _sourceBook,
          position: position,
          reduceMotion: widget.state.reduceMotion,
        ),
      );
    } finally {
      _toolsOpen = false;
      _savePosition(notify: false);
    }
  }

  void _showFindMatch(ReaderMatch match) {
    _highlightTimer?.cancel();
    _findMatch.value = ReaderMatch(
      match.paragraph,
      match.start,
      match.end,
      chapter: _chapter,
    );
    _highlightTimer = Timer(const Duration(seconds: 8), () {
      if (mounted) _findMatch.value = null;
    });
  }

  Future<void> _findInChapter({
    bool wholeBook = false,
    String query = '',
  }) async {
    _cancelExitRequest();
    final content = _currentContent;
    if (!_ready ||
        content == null ||
        _findOpen ||
        _toolsOpen ||
        _catalogueOpen) {
      return;
    }
    _stopAutoScroll();
    _clearBookmarkLanding();
    _suspendListeningFollow();
    _chapterSwitchTicket++;
    _pendingChapter = null;
    _findOpen = true;
    final generation = _contentGeneration;
    final ruleNight = _readerPreferences.usesNight(
      Theme.of(context).brightness == Brightness.dark,
    );
    final rules = _readerPreferences.extras.rules;
    try {
      final result = await showJellySheet<Object>(
        context: context,
        size: ArchiveSheetSize.large,
        anchor: _readerDockAnchor,
        sourceContext: _chrome.value == 0
            ? null
            : _readerDockKey.currentContext,
        reduceMotion: widget.state.reduceMotion,
        surfaceWrapper: _readerSurface,
        builder: (sheet) => ReaderRulesScope(
          rules: rules,
          night: ruleNight,
          child: ReaderTextRegion(
            region: _readerTextRegion,
            child: ReaderSearchPanel(
              initialQuery: query,
              content: content,
              novel: _sourceBook,
              repository: widget.repository,
              locale: Locale('zh', _readerTextRegion),
              wholeBook: wholeBook,
              transform: _filterReaderTextAsync,
            ),
          ),
        ),
      );
      if (!mounted || result == null || generation != _contentGeneration) {
        return;
      }
      if (result is! ReaderMatch) return;
      final match = result;
      if (match.chapter != null && match.chapter != _chapter) {
        final chapter = match.chapter!;
        _go(
          chapter,
          findMatch: match,
          position: ReadingPosition(
            chapter: chapter,
            chapterId: _sourceBook.chapters[chapter].id,
            offset: 0,
            fraction: 0,
            fontSize: _fontSize,
            width: 0,
            updatedAt: DateTime.now().millisecondsSinceEpoch,
            paragraphIndex: match.paragraph,
            textOffset: match.start,
          ),
        );
        _showChrome(true);
        return;
      }
      _showFindMatch(match);
      // A manual drag can interrupt lazy positioning before it completes.
      // Expiration belongs to selection, not to successful restoration.
      if (_paginated) {
        _paged.reveal(ReaderTextAnchor(match.paragraph, match.start));
        _saveWhenIdle();
        _showChrome(true);
        return;
      }
      final ticket = ++_restoreTicket;
      _restoring = true;
      for (var step = 0; step < 20; step++) {
        if (!mounted ||
            generation != _contentGeneration ||
            ticket != _restoreTicket ||
            !_scroll.hasClients) {
          return;
        }
        final precise = _paragraphRegistry.matchOffset(
          match.paragraph,
          match.start,
          match.end,
          _readingInset + 8,
        );
        final estimate = _paragraphRegistry.target((
          index: match.paragraph,
          fraction: 0,
        ), _readingInset + 8);
        final target = precise ?? estimate?.offset;
        if (target == null) break;
        _scroll.jumpTo(
          target.clamp(_scroll.position.minScrollExtent, double.infinity),
        );
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted ||
            generation != _contentGeneration ||
            ticket != _restoreTicket ||
            !_scroll.hasClients) {
          return;
        }
        final refined = _paragraphRegistry.matchOffset(
          match.paragraph,
          match.start,
          match.end,
          _readingInset + 8,
        );
        if (refined != null &&
            (_scroll.offset -
                        refined.clamp(
                          _scroll.position.minScrollExtent,
                          _scroll.position.maxScrollExtent,
                        ))
                    .abs() <
                1) {
          break;
        }
      }
      if (!mounted ||
          generation != _contentGeneration ||
          ticket != _restoreTicket) {
        return;
      }
      _restoring = false;
      _savePosition(notify: false);
      _showChrome(true);
    } finally {
      _findOpen = false;
    }
  }
}
