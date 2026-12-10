part of 'pages.dart';

/// 阅读位置的延迟保存、恢复与分页就绪处理。
extension _ReaderPosition on _ReaderPageState {
  void _saveWhenIdle() {
    _idleSave?.cancel();
    if (_restoring) return;
    final generation = _contentGeneration;
    _idleSave = Timer(const Duration(milliseconds: 160), () {
      _idleSave = null;
      if (mounted &&
          generation == _contentGeneration &&
          (_paginated
              ? _paged.ready
              : _scroll.hasClients &&
                    !_scroll.position.isScrollingNotifier.value)) {
        _savePosition(notify: false);
        if (_authoredDirectory && _lastDirectoryOrdinal != _directoryOrdinal) {
          _rebuildReader();
        }
      }
    });
  }

  void _savePosition({bool notify = true, bool finalSave = false}) {
    // Explicit save/restore/exit supersedes any delayed copy of that position.
    _idleSave?.cancel();
    _idleSave = null;
    if (_detailsOpen ||
        _sourceChanged ||
        _opening ||
        !_ready ||
        _restoring ||
        (_paginated ? !_paged.ready : !_scroll.hasClients) ||
        (_typographyPreviewing && !finalSave)) {
      return;
    }
    // Lazy slivers can emit a scroll-end while correcting their estimated
    // extent during layout. Persist after that frame, not from inside layout.
    final duringLayout =
        WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks;
    if (duringLayout && !finalSave) {
      if (!_saveQueued) {
        _saveQueued = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _saveQueued = false;
          if (mounted) _savePosition(notify: notify);
        });
      }
      return;
    }
    final position = _currentPosition(includeParagraph: !duringLayout);
    unawaited(
      widget.state
          .savePosition(
            novel: _sourceBook,
            chapter: _chapter,
            offset:
                position?.offset ??
                (_paginated ? _paged.fraction : _scroll.offset),
            maximum: _paginated ? 1 : _scrollSeekMaximum,
            width: _layoutWidth,
            notify: notify,
            paragraphIndex: position?.paragraphIndex,
            paragraphFraction: position?.paragraphFraction ?? 0,
            textOffset: position?.textOffset,
            textScale: _textScale,
            typeface: position?.typeface ?? _layoutTypeface,
            contentRevision: _currentContent?.revision ?? '',
          )
          .catchError((Object _) {}),
    );
  }

  double get _textScale => _layoutTextScale;

  ReadingPosition? _currentPosition({
    bool includeParagraph = true,
    bool bookmark = false,
  }) {
    if (_opening ||
        !_ready ||
        _restoring ||
        (_paginated ? !_paged.ready : !_scroll.hasClients) ||
        _sourceBook.chapters.isEmpty) {
      return null;
    }
    if (_paginated) {
      final visible = _paged.anchor;
      final owner = _currentContent?.inlineOwners[visible?.paragraph];
      final anchor = owner == null
          ? visible
          : ReaderTextAnchor(owner, _currentContent!.paragraphs[owner].length);
      return ReadingPosition(
        chapter: _chapter,
        chapterId: _sourceBook.chapters[_chapter].id,
        offset: _paged.fraction,
        fraction: _paged.fraction,
        fontSize: _fontSize,
        lineHeight: _lineHeight,
        width: _layoutWidth,
        textScale: _textScale,
        typeface: _layoutTypeface,
        layout: _layoutKey,
        contentRevision: _currentContent?.revision ?? '',
        paragraphIndex: anchor?.paragraph,
        textOffset: anchor?.offset,
        paragraphFraction: anchor == null
            ? 0
            : anchor.offset /
                  _currentContent!.paragraphs[anchor.paragraph].length.clamp(
                    1,
                    100000000,
                  ),
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      );
    }
    final maximum = _scrollSeekMaximum;
    final offsetMaximum = _scrollChapterMaximum;
    final offset = (_scroll.offset - _scrollChapterOrigin).clamp(
      0.0,
      offsetMaximum.clamp(0.0, double.infinity),
    );
    var paragraph =
        includeParagraph &&
            (bookmark || offset > .5 && offset < offsetMaximum - .5)
        ? _paragraphRegistry.capture(
            _scroll.offset + _readingInset,
            clampToLast: bookmark,
          )
        : null;
    if (!includeParagraph) {
      // A route can be disposed inside layout, where reading RenderBox sizes
      // is invalid. Retain an already measured anchor only for the exact same
      // chapter, offset and geometry; otherwise keep the raw-offset fallback.
      final previous = widget.state.positionFor(widget.novel.id);
      if (previous != null &&
          previous.paragraphIndex != null &&
          previous.chapter == _chapter &&
          previous.chapterId == _sourceBook.chapters[_chapter].id &&
          (previous.offset - offset).abs() < .5 &&
          previous.fontSize == _fontSize &&
          previous.lineHeight == _lineHeight &&
          previous.typeface == _layoutTypeface &&
          previous.layout == _layoutKey &&
          (previous.width - _layoutWidth).abs() < .5 &&
          (previous.textScale - _textScale).abs() < .01) {
        paragraph = (
          index: previous.paragraphIndex!,
          fraction: previous.paragraphFraction,
        );
      }
    }
    return ReadingPosition(
      chapter: _chapter,
      chapterId: _sourceBook.chapters[_chapter].id,
      offset: offset,
      fraction: maximum > 0 ? (offset / maximum).clamp(0, 1) : 0,
      fontSize: _fontSize,
      lineHeight: _lineHeight,
      width: _layoutWidth,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
      paragraphIndex: paragraph?.index,
      paragraphFraction: paragraph?.fraction ?? 0,
      textOffset: paragraph == null
          ? null
          : includeParagraph
          ? _paragraphRegistry.captureTextOffset(
              paragraph.index,
              _scroll.offset + _readingInset,
            )
          : widget.state.positionFor(widget.novel.id)?.textOffset,
      textScale: _textScale,
      typeface: _layoutTypeface,
      layout: _layoutKey,
      contentRevision: _currentContent?.revision ?? '',
    );
  }

  bool _alignIosResumeStart(ReadingPosition? position) =>
      LocalPlatform.ios && position?.paragraphIndex != null;

  ReadingPosition _resolveContentPosition(ReadingPosition position) {
    final content = _currentContent;
    final coordinates = content?.coordinateMap;
    if (content == null) return position;
    var resolved = position;
    if (coordinates != null && coordinates.accepts(position.contentRevision)) {
      final target = coordinates.resolve(
        paragraphs: content.paragraphs,
        paragraph: position.paragraphIndex,
        offset: position.textOffset,
        paragraphFraction: position.paragraphFraction,
        fraction: position.fraction,
        revision: position.contentRevision,
      );
      resolved = ReadingPosition.fromJson({
        ...position.toJson(),
        'paragraphIndex': target.paragraph,
        'paragraphFraction': target.fraction,
        'textOffset': target.offset,
        'contentRevision': content.revision,
        'width': 0,
        'layout': '',
        'offset': 0,
      });
    }
    final order = content.readingOrder;
    if (content.languageFilter.isNotEmpty &&
        order != null &&
        order.isNotEmpty &&
        !order.contains(resolved.paragraphIndex)) {
      final anchor = resolved.paragraphIndex;
      final nearest = anchor == null
          ? order[(resolved.fraction * (order.length - 1)).round()]
          : order.where((index) => index >= anchor).firstOrNull ?? order.last;
      return ReadingPosition.fromJson({
        ...resolved.toJson(),
        'paragraphIndex': nearest,
        'paragraphFraction': 0,
        'textOffset': 0,
        'width': 0,
        'layout': '',
        'offset': 0,
      });
    }
    return resolved;
  }

  void _prepareRestore(ReadingPosition position, {bool alignStart = false}) {
    // Rotation/safe-area changes must resume at the saved source sentence,
    // rather than the beginning of a newly packed iOS page.
    _restoreAlignStart = alignStart || _alignIosResumeStart(position);
    _restorePending = _resolveContentPosition(position);
    _restoreQueued = false;
    _restoring = true;
    _restoreTicket++;
  }

  void _clearBookmarkLanding() {
    _bookmarkLandingTimer?.cancel();
    _bookmarkLandingPending = false;
    _bookmarkLanding.value = null;
  }

  void _pagedReady() {
    if (!mounted || !_paginated || !_paged.ready) return;
    if (_paged.pageCount > 0) _chapterPageCounts[_chapter] = _paged.pageCount;
    final saved = _restorePending;
    _restoreAlignStart = false;
    _restorePending = null;
    _restoring = false;
    _restoreQueued = false;
    _landBookmark(saved);
    _listeningTarget = null;
    _listeningChanged();
    _saveWhenIdle();
    _scheduleAutoPage();
  }
}
