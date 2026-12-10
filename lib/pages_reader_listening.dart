part of 'pages.dart';

/// 听书联动：朗读进度、跟随定位与双击段落。
extension _ReaderListening on _ReaderPageState {
  Future<void> _listen() async {
    if (_listening != null) {
      await _settings(scope: ReaderToolsScope.listening, fromDock: false);
    }
  }

  Future<void> _openListeningReader(ListeningReaderTarget target) async {
    if (!mounted) return;
    if (target.novel.id == widget.novel.id) {
      final chapter = widget.state.chapterForPosition(
        _sourceBook,
        target.position,
      );
      if (chapter == null) {
        showNovelFeedback(context, '正在听的章节暂未就绪，请稍后重试');
        return;
      }
      _stopAutoScroll();
      _go(chapter, position: target.position, listeningFollow: true);
    } else {
      await pushNovelPage<void>(
        context,
        ReaderPage(
          novel: target.novel,
          state: widget.state,
          repository: widget.repository,
          initialChapter: target.position.chapter,
          initialPosition: target.position,
        ),
        reduceMotion: widget.state.reduceMotion,
      );
    }
  }

  void _suspendListeningFollow({bool userDrag = false}) {
    final listening = _listening;
    _followTicket++;
    _followScroll.cancel(userDrag: userDrag);
    if (listening != null &&
        listening.snapshot.value.active &&
        listening.snapshot.value.novel?.id == widget.novel.id &&
        listening.snapshot.value.follow) {
      _followLocallyPaused = true;
      _followPrompt.value = listening.snapshot.value.current != null;
      unawaited(listening.setFollow(false).catchError((Object _) {}));
    }
  }

  void _listeningProgressChanged() {
    final listeningState = _listening?.snapshot.value;
    final clip = listeningState?.current;
    if (listeningState != null &&
        clip != null &&
        listeningState.novel?.id == widget.novel.id) {
      _verifiedReading.playbackProgress(
        segment: (listeningState.chapter, clip.paragraph, clip.start),
        position: _listening!.progress.value.position,
        speed: listeningState.speed,
        playing:
            listeningState.playing && !_listening!.seeking && _verifiedEligible,
      );
    }
    if (!_paginated || !_listeningScrollSceneActive) return;
    final state = _listening?.snapshot.value;
    final current = state?.current;
    if (state == null ||
        !state.active ||
        !state.follow ||
        _followLocallyPaused ||
        state.novel?.id != widget.novel.id ||
        current == null ||
        _listening!.seeking ||
        state.phase == ListeningPhase.preparing) {
      return;
    }
    final anchor = ReaderTextAnchor(
      current.paragraph,
      readerListeningOffset(current, _listening!.progress.value),
    );
    // Most audio ticks stay on the current spread. They must not rebuild the
    // page or restart its existing turn animation.
    final chapter = _readerChapterFor(state.novel!, state.chapter);
    if (chapter == null) return;
    if (_chapter == chapter && _paged.isRevealed(anchor)) return;
    _listeningChanged();
  }

  void _listeningChanged() {
    final state = _listening?.snapshot.value;
    if (state?.playing != true) {
      _verifiedReading.playbackProgress(
        segment: 0,
        position: Duration.zero,
        playing: false,
      );
    }
    final current = state?.current;
    if (state?.error == null) _listeningError = null;
    if (mounted &&
        state?.novel?.id == widget.novel.id &&
        state?.error != null &&
        state!.error != _listeningError) {
      final error = _listeningError = state.error;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            ModalRoute.of(context)?.isCurrent != false &&
            _listening?.snapshot.value.error == error) {
          showNovelFeedback(
            context,
            error!,
            actionLabel: '听书',
            action: _listen,
          );
        }
      });
    }
    if (state == null || !state.active || !state.follow) {
      _followLocallyPaused = false;
    }
    _followPrompt.value =
        state != null &&
        state.active &&
        state.novel?.id == widget.novel.id &&
        current != null &&
        (!state.follow || _followLocallyPaused);
    if (state == null ||
        !state.active ||
        state.novel?.id != widget.novel.id ||
        !_listeningScrollSceneActive) {
      _listeningTarget = null;
      _followTicket++;
      _followScroll.cancel();
      return;
    }
    if (!state.follow || _followLocallyPaused || current == null) {
      _listeningTarget = null;
      if (_followAutomatic) {
        _followTicket++;
        _followScroll.cancel();
        _followAutomatic = false;
      }
      return;
    }
    final chapter = _readerChapterFor(state.novel!, state.chapter);
    if (chapter == null) {
      _listeningTarget = null;
      _followTicket++;
      _followScroll.cancel();
      return;
    }
    final start =
        _paginated &&
            (state.phase != ListeningPhase.preparing || _listening!.seeking)
        ? readerListeningOffset(current, _listening!.progress.value)
        : current.start;
    final target = (widget.novel.id, chapter, current.paragraph, start);
    if (_listeningTarget == target) return;
    _listeningTarget = target;
    if (chapter != _chapter) _go(chapter, listeningFollow: true);
    _revealListeningFragment(
      chapter,
      current.paragraph,
      start,
      current.end,
      automatic: true,
    );
  }

  bool get _listeningScrollSceneActive =>
      mounted &&
      !_toolsOpen &&
      !_catalogueOpen &&
      !_findOpen &&
      (WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState ==
              AppLifecycleState.resumed) &&
      ModalRoute.of(context)?.isCurrent != false;

  Future<void> _enableListeningFollow() async {
    _contentTapSurface.commitPreview();
    final listening = _listening;
    final state = listening?.snapshot.value;
    if (_enablingFollow ||
        listening == null ||
        state?.active != true ||
        state?.novel?.id != widget.novel.id ||
        state?.current == null) {
      return;
    }
    _enablingFollow = true;
    _stopAutoScroll();
    _selection.clear();
    try {
      await listening.setFollow(true);
      if (!mounted) return;
      _followLocallyPaused = false;
      _listeningTarget = null;
      _listeningChanged();
    } catch (_) {
      if (mounted) showNovelFeedback(context, '跟随设置保存失败，请重试');
    } finally {
      _enablingFollow = false;
    }
  }

  void _revealListeningFragment(
    int chapter,
    int paragraph,
    int start,
    int end, {
    required bool automatic,
  }) {
    final ticket = ++_followTicket;
    _followAutomatic = automatic;
    _followScroll.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      bool allowed() =>
          _listeningScrollSceneActive &&
          ticket == _followTicket &&
          _chapter == chapter &&
          _listening?.snapshot.value.active == true &&
          _listening?.snapshot.value.novel?.id == widget.novel.id &&
          (!automatic ||
              (_listening?.snapshot.value.follow == true &&
                  !_followLocallyPaused));
      if (!allowed()) return;
      try {
        if (_paginated) {
          if (allowed() && _paged.ready) {
            final anchor = ReaderTextAnchor(paragraph, start);
            if (!_paged.isRevealed(anchor)) _paged.reveal(anchor);
          }
          return;
        }
        await _followScroll.reveal(
          allowed: allowed,
          reduceMotion:
              widget.state.reduceMotion ||
              MediaQuery.disableAnimationsOf(context),
          target: () =>
              !_ready ||
                  _restoring ||
                  _restorePending != null ||
                  !_scroll.hasClients
              ? null
              : _paragraphRegistry.speechTarget(
                  paragraph,
                  start,
                  end,
                  _readingInset,
                  viewportBottom:
                      _scroll.position.viewportDimension -
                      MediaQuery.paddingOf(context).bottom -
                      116,
                  trailingSpace: 12,
                ),
        );
      } finally {
        if (ticket == _followTicket) _followAutomatic = false;
      }
    });
    // Adding a post-frame callback alone does not request a frame. In a static
    // chapter or after resuming, explicitly wake the one requested landing.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _doubleTapListeningParagraph(
    int paragraph, {
    int? sourceChapter,
  }) async {
    final listening = _listening;
    if (listening == null) return;
    final state = listening.snapshot.value;
    final chapter = sourceChapter ?? _chapter;
    final listeningChapter = state.novel == null
        ? null
        : _readerChapterFor(state.novel!, state.chapter);
    final other =
        state.active &&
        state.novel?.id == widget.novel.id &&
        (listeningChapter != chapter || state.current?.paragraph != paragraph);
    final action = listening.paragraphDoubleTap(
      novelId: widget.novel.id,
      chapter: chapter,
      paragraph: paragraph,
      source: _sourceBook,
    );
    // An explicit double-tap is a one-off soft landing even after a manual
    // scroll suspended following. It never flips the user's follow preference.
    if (other &&
        (!state.follow || _followLocallyPaused) &&
        _currentContent != null &&
        chapter == _chapter) {
      final text = _currentContent!.paragraphs[paragraph];
      _revealListeningFragment(
        _chapter,
        paragraph,
        0,
        text.length.clamp(0, 240),
        automatic: false,
      );
    }
    await action;
  }
}
