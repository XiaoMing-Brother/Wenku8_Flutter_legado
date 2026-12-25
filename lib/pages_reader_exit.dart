part of 'pages.dart';

/// 阅读页退出流程、换源结果采纳与书籍详情入口。
extension _ReaderExitFlow on _ReaderPageState {
  Future<void> _requestExit() async {
    if (_allowExit || _exitInProgress) return;
    if (_toolsOpen || _catalogueOpen || _findOpen) {
      _cancelExitRequest();
      return;
    }
    if (_selection.value) {
      _selection.clear();
      _cancelExitRequest();
      return;
    }
    final now = DateTime.now();
    if (_exitRequestedAt == null ||
        now.difference(_exitRequestedAt!) > const Duration(seconds: 2)) {
      _exitRequestedAt = now;
      showNovelFeedback(context, '再滑动一次退出阅读', headerVisibility: _chrome);
      return;
    }
    dismissNovelFeedback(context);
    await _exitReader();
  }

  Future<void> _exitReader() async {
    if (_showingMoment || _allowExit || _exitInProgress) return;
    _exitInProgress = true;
    // 入场中立即退出时先移除遮罩，避免加书架失败后挡住正文。
    final interrupted = _flightActive;
    if (interrupted) _rebuildReader(_clearFlight);
    try {
      if (!await _confirmAddToShelfOnExit() || !mounted) return;
      await _presentReadingMoment();
      if (!mounted) return;
      if (!interrupted) await _returnToDetail();
      if (!mounted) return;
      _rebuildReader(() => _allowExit = true);
      LocalPlatform.restoreReaderBars();
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) Navigator.pop(context);
    } finally {
      _exitInProgress = false;
      if (mounted && interrupted && !_allowExit) {
        _syncReadingActivity();
        _scheduleChromeHint();
      }
    }
  }

  Future<bool> _confirmAddToShelfOnExit() async {
    final book = _sourceBook;
    if (!widget.promptAddToShelfOnExit ||
        isLocalBook(book.id) ||
        widget.state.contains(book.id)) {
      return true;
    }
    final add = await confirmNovelAction(
      context,
      title: '加入书架？',
      message: '是否把《${book.title}》加入书架？',
      confirmLabel: '加入书架',
      reduceMotion: widget.state.reduceMotion,
    );
    if (!add || !mounted) return true;
    try {
      await widget.state.setShelfMembership(book.id, true, novel: book);
      return true;
    } catch (_) {
      if (mounted) {
        showNovelFeedback(context, '加入书架失败，请重试', haptic: HapticCue.error);
      }
      return false;
    }
  }

  void _cancelExitRequest() {
    if (_exitRequestedAt == null) return;
    _exitRequestedAt = null;
    dismissNovelFeedback(context);
  }

  void _adoptSourceBook(Novel book) {
    if (!mounted || book.id != widget.novel.id || book.chapters.isEmpty) {
      return;
    }
    final previous = _sourceBook;
    final oldIndex = previous.chapters.isEmpty
        ? 0
        : _chapter.clamp(0, previous.chapters.length - 1);
    final oldChapter = previous.chapters.isEmpty
        ? null
        : previous.chapters[oldIndex];
    final index = oldChapter == null
        ? 0
        : sourceChapterIndex(
            book.chapters,
            oldChapter,
            oldIndex,
            previousCount: previous.chapters.length,
          );
    final position = _currentPosition(bookmark: true);
    final nextPosition = position == null
        ? null
        : ReadingPosition.fromJson({
            ...position.toJson(),
            'chapter': index,
            'chapterId': book.chapters[index].id,
            'contentRevision': '',
            'updatedAt': DateTime.now().millisecondsSinceEpoch,
          });
    _readerBook = book;
    _navigationPreparation = null;
    _chapter = index;
    _chapterSwitchTicket++;
    _chapterTurnDirection = 0;
    _pendingChapter = null;
    _selection.clear();
    _stopAutoScroll();
    _suspendListeningFollow();
    _clearBookmarkLanding();
    _preparedContent.clear();
    _automaticContent.clear();
    _contentLoads.clear();
    _preparedDisplay.clear();
    _displayLoads.clear();
    _currentContent = null;
    _unfilteredContent = null;
    _illustrationsRefreshing = false;
    _ready = false;
    _restorePending = nextPosition;
    _restoreAlignStart = false;
    _restoreQueued = false;
    _restoring = false;
    _restoreTicket++;
    _rebuildReader(() {
      _content = _loadContent();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _bookDetails() async {
    if (_detailsOpen || _toolsOpen || _catalogueOpen || _findOpen) {
      return;
    }
    _cancelExitRequest();
    _stopAutoScroll();
    _savePosition(notify: false, finalSave: true);
    _detailsOpen = true;
    Object? chapter;
    _detailSwitchedBook = null;
    try {
      chapter = await pushNovelPage<Object>(
        context,
        DetailPage(
          novel: _sourceBook,
          state: widget.state,
          repository: widget.repository,
          fromCache:
              widget.repository is OfflineNovelRepository &&
              (widget.repository as OfflineNovelRepository).offline,
          onRead: (index) => Navigator.of(context).pop(index),
          onReadTarget: (target) => Navigator.of(context).pop(target),
          onSourceSwitched: (book) => _detailSwitchedBook = book,
        ),
        reduceMotion: widget.state.reduceMotion,
        slot: ('reader-details', widget.novel.id),
      );
    } finally {
      _detailsOpen = false;
    }
    if (!mounted) return;
    final switched = _detailSwitchedBook;
    _detailSwitchedBook = null;
    if (switched != null) _adoptSourceBook(switched);
    if (isLocalBook(widget.novel.id) &&
        widget.repository is OfflineNovelRepository) {
      final current = (widget.repository as OfflineNovelRepository).local?.book(
        widget.novel.id,
      );
      if (current == null ||
          current.chapters.length != _sourceBook.chapters.length ||
          current.chapters.indexed.any((entry) {
            final original = _sourceBook.chapters[entry.$1];
            return entry.$2.id != original.id ||
                entry.$2.title != original.title ||
                entry.$2.volumeId != original.volumeId ||
                entry.$2.volumeTitle != original.volumeTitle;
          })) {
        // An editor can delete/regroup/reorder the underlying originals. Its
        // remapped records must not be overwritten by this obsolete directory.
        _sourceChanged = true;
        Navigator.pop(context);
        return;
      }
      _rebuildReader(() => _readerBook = current);
    }
    if (mounted && chapter is BookReadingTarget) {
      _openBookTarget(chapter);
    } else if (mounted && chapter is int && chapter != _chapter) {
      _go(chapter);
    }
  }
}
