part of 'pages.dart';

/// 章节切换、边界续读、控制栏显隐与翻页。
extension _ReaderNavigation on _ReaderPageState {
  void _continueChapter(int direction) {
    if (!_ready ||
        _restoring ||
        _boundaryQueued ||
        _toolsOpen ||
        _catalogueOpen ||
        _findOpen) {
      return;
    }
    final target = _chapter + direction;
    if (target == -1) {
      _returnToOpening();
      return;
    }
    if (target < 0 || target >= _sourceBook.chapters.length) {
      if (direction > 0) unawaited(_completeReadingAtEnd());
      AppHaptics.play(context, HapticCue.boundary);
      return;
    }
    _verifiedReading.advance();
    AppHaptics.play(context, HapticCue.pageTurn);
    final generation = _contentGeneration;
    _boundaryQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _boundaryQueued = false;
      if (!mounted || generation != _contentGeneration) return;
      _go(
        target,
        turnDirection: _paginated ? direction : 0,
        position: _boundaryPosition(target, direction),
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  ReadingPosition? _boundaryPosition(int target, int direction) => direction < 0
      ? ReadingPosition(
          chapter: target,
          chapterId: _sourceBook.chapters[target].id,
          offset: 0,
          fraction: 1,
          fontSize: _fontSize,
          width: 0,
          updatedAt: DateTime.now().millisecondsSinceEpoch,
        )
      : null;

  void _adoptPagedChapter(int direction) {
    final target = _chapter + direction;
    if (!mounted || target < 0 || target >= _sourceBook.chapters.length) {
      return;
    }
    if (_pageAdvanceOrigin != null) {
      _pageAdvanceOrigin = null;
      _verifiedReading.advance();
    }
    _go(
      target,
      prepared: _cachedDisplay(target),
      position: _boundaryPosition(target, direction),
    );
  }

  double get _scrollChapterOrigin => _scrollStream.originOf(_chapter);
  double get _scrollChapterExtent =>
      _scrollStream.extentOf(_chapter) ??
      (_scroll.hasClients
          ? _scroll.position.maxScrollExtent +
                _scroll.position.viewportDimension
          : 0);
  double get _scrollSeekMaximum => math.max(
    0.0,
    _scrollChapterExtent -
        (_scroll.hasClients ? _scroll.position.viewportDimension : 0),
  );
  double get _scrollChapterMaximum => _chapter + 1 < _sourceBook.chapters.length
      ? _scrollChapterExtent
      : _scrollSeekMaximum;

  void _adoptScrollChapter(int index, _PreparedReaderChapter prepared) {
    if (!mounted || _chapter == index || _restoring) return;
    _idleSave?.cancel();
    _chapterSwitchTicket++;
    _pendingChapter = null;
    _paragraphWidgets.removeWhere((key, _) => (key.$1 - index).abs() > 1);
    _clearBookmarkLanding();
    _highlightTimer?.cancel();
    _findMatch.value = null;
    // Natural scrolling changes the source owner, not the viewport, activity,
    // content generation or entrance animation. The same finger/fling carries
    // straight through the next chapter.
    _rebuildReader(() {
      _chapter = index;
      _currentContent = prepared.content;
      _unfilteredContent = prepared.unfiltered;
      _content = Future.value((content: prepared.content, error: null));
      _paragraphCount = prepared.content.paragraphs.length;
    });
    unawaited(_autoFetchReviews(index));
    _prefetchAdjacent();
    _saveWhenIdle();
  }

  void _showChrome(bool visible) {
    if (visible) {
      _dismissChromeHint?.call();
      _dismissChromeHint = null;
    }
    if (_chromeTarget != visible) {
      _contentMedia(context);
      _contentInsetsLocked = true;
    }
    _chromeTarget = visible;
    LocalPlatform.setChromeVisible(visible);
    widget.state.notifyReaderBehaviorChanged();
    if (mounted) _rebuildReader();
    _animateChrome(visible);
  }

  void _animateChrome(bool visible) {
    if (widget.state.reduceMotion || MediaQuery.disableAnimationsOf(context)) {
      _chrome.value = visible ? 1 : 0;
    } else if (visible) {
      _chrome.forward();
    } else {
      _chrome.reverse();
    }
  }

  void _scheduleChromeHint() {
    if (!_ready ||
        _chromeTarget ||
        _chromeHintQueued ||
        widget.state.readerChromeHintSeen) {
      return;
    }
    _chromeHintQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      final animation = route?.animation;
      void show() {
        if (!mounted || !_ready || _chromeTarget || route?.isCurrent == false) {
          return;
        }
        final prefs = _readerPreferences;
        final standardTapArea =
            !prefs.tapPaging ||
            prefs.tapBothSidesNext ||
            prefs.tapLayout == ReaderTapLayout.standard;
        _dismissChromeHint = showNovelFeedback(
          context,
          standardTapArea ? '点按正文中间显示控件' : '点按设定的控件区域显示控件',
        );
        unawaited(
          widget.state.markReaderChromeHintSeen().catchError((Object _) {}),
        );
      }

      if (animation == null || animation.status == AnimationStatus.completed) {
        show();
      } else {
        void after(AnimationStatus status) {
          if (status == AnimationStatus.completed ||
              status == AnimationStatus.dismissed) {
            animation.removeStatusListener(after);
            if (status == AnimationStatus.completed) show();
          }
        }

        animation.addStatusListener(after);
      }
    });
  }

  void _revealChapter() {
    if (!_chapterRevealPending || !_ready || !_scroll.hasClients) return;
    _chapterRevealPending = false;
    // Reveal the restored viewport, not offscreen paragraphs at chapter start.
    // The anchor render objects remain outside the visual transform so saving,
    // typography changes and lazy restoration keep the same coordinates.
    final first =
        _paragraphRegistry.capture(_scroll.offset + _readingInset)?.index ?? 0;
    if (_chapterRevealFirst != first) {
      _rebuildReader(() => _chapterRevealFirst = first);
    }
    if (!_readerPreferences.chapterEntrance ||
        widget.state.reduceMotion ||
        MediaQuery.disableAnimationsOf(context)) {
      _chapterReveal.value = 1;
    } else {
      _chapterReveal.forward(from: 0);
    }
  }

  void _toggleChrome() {
    if ((_ready || _opening) && !_toolsOpen && !_catalogueOpen && !_findOpen) {
      AppHaptics.play(context, HapticCue.action);
      _showChrome(!_chromeTarget);
    }
  }

  void _pageBy(int direction) {
    if (_chromeTarget) return;
    if (_pendingChapter != null && _pendingChapter != _chapter + direction) {
      _chapterSwitchTicket++;
      _pendingChapter = null;
    }
    _cancelExitRequest();
    if (_toolsOpen || _catalogueOpen || _findOpen || _noteOpen) return;
    if (_opening) {
      if (direction > 0) _openReader();
      return;
    }
    if (!_ready) {
      return;
    }
    if (_selection.value) {
      AppHaptics.play(context, HapticCue.selection);
      _selection.clear();
      return;
    }
    _stopAutoScroll();
    _suspendListeningFollow();
    if (_paginated) {
      if (!_paged.ready) return;
      _armPageAdvance();
      if (_paged.pageBy(direction)) {
        AppHaptics.play(context, HapticCue.pageTurn);
        return;
      }
      _continueChapter(direction);
      return;
    }
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    if (direction < 0 && _chapter == 0 && position.extentBefore < .5) {
      _continueChapter(direction);
      return;
    }
    _scrollStream.prepareAdjacent();
    final target =
        (position.pixels +
                direction *
                    (position.viewportDimension - _readingInset - 100).clamp(
                      80.0,
                      double.infinity,
                    ))
            .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (target != position.pixels) {
      _verifiedReading.advance();
    } else if (direction > 0 && _chapter == _sourceBook.chapters.length - 1) {
      unawaited(_completeReadingAtEnd());
    }
    AppHaptics.play(
      context,
      target != position.pixels ? HapticCue.pageTurn : HapticCue.boundary,
    );
    if (widget.state.reduceMotion || MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(target);
    } else {
      _scroll.animateTo(
        target,
        duration: NovelMotion.contact,
        curve: NovelMotion.ease,
      );
    }
  }
}
