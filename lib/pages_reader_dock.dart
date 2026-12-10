part of 'pages.dart';

/// 阅读页底栏动作、来源进度与夜间切换。
extension _ReaderDockActions on _ReaderPageState {
  Widget _buildDockAction(BuildContext context, String id) {
    switch (id) {
      case 'catalogue':
        return _readerAction(
          key: const ValueKey('reader-catalogue-entry'),
          icon: CupertinoIcons.list_bullet,
          label: '目录',
          onPressed: _sourceBook.chapters.isEmpty ? null : _catalogue,
        );
      case 'bookmarks':
        return _readerAction(
          key: const ValueKey('reader-bookmarks-entry'),
          icon: CupertinoIcons.bookmark,
          label: '书签',
          onPressed: () =>
              _settings(bookmarks: true, scope: ReaderToolsScope.bookmarks),
        );
      case 'listening':
        return _readerAction(
          key: const ValueKey('reader-dock-listening'),
          icon: CupertinoIcons.headphones,
          label: '听书',
          onPressed: _listening == null ? null : _listen,
        );
      case 'source':
        return _readerAction(
          key: const ValueKey('reader-dock-source'),
          icon: CupertinoIcons.arrow_swap,
          label: '换源',
          onPressed: _readerSwitchSource,
        );
      case 'refresh':
        return _readerAction(
          key: const ValueKey('reader-dock-refresh'),
          icon: CupertinoIcons.arrow_clockwise,
          label: '重载本章',
          onPressed: _ready ? _refreshChapterBody : null,
        );
      case 'reviews':
        return _readerAction(
          key: const ValueKey('reader-dock-reviews'),
          icon: CupertinoIcons.chat_bubble,
          label: '段评',
          onPressed: _ready ? () => _openReviews() : null,
        );
      case 'find':
        return _readerAction(
          key: const ValueKey('reader-dock-find'),
          icon: CupertinoIcons.search,
          label: '查找',
          onPressed: _ready ? _findInChapter : null,
        );
      case 'cacheChapter':
        return _readerAction(
          key: const ValueKey('reader-dock-cache-chapter'),
          icon: CupertinoIcons.arrow_down_doc,
          label: '缓存本章',
          onPressed: _sourceBook.chapters.isEmpty ? null : _cacheCurrentChapter,
        );
      case 'editContent':
        return _readerAction(
          key: const ValueKey('reader-dock-edit-content'),
          icon: CupertinoIcons.pencil,
          label: '编辑正文',
          onPressed: _ready ? _editChapterContent : null,
        );
      case 'night':
        final dark = _readerPreferences.usesNight(
          Theme.of(this.context).brightness == Brightness.dark,
        );
        return _readerAction(
          key: const ValueKey('reader-dock-night'),
          icon: dark ? CupertinoIcons.sun_max : CupertinoIcons.moon,
          label: dark ? '日间' : '夜读',
          activation: _nightIconActivation,
          onPressed: _toggleNightReading,
        );
      case 'settings':
      default:
        return _readerAction(
          key: const ValueKey('reader-dock-settings'),
          icon: CupertinoIcons.gear,
          label: '设置',
          onPressed: () => _settings(),
        );
    }
  }

  void _runDockAction(String id) {
    switch (id) {
      case 'catalogue':
        if (_sourceBook.chapters.isNotEmpty) _catalogue();
      case 'bookmarks':
        _settings(bookmarks: true, scope: ReaderToolsScope.bookmarks);
      case 'listening':
        if (_listening != null) _listen();
      case 'source':
        _readerSwitchSource();
      case 'refresh':
        if (_ready) _refreshChapterBody();
      case 'reviews':
        if (_ready) _openReviews();
      case 'find':
        if (_ready) _findInChapter();
      case 'night':
        _toggleNightReading();
      case 'settings':
        _settings();
    }
  }

  Future<void> _openReaderMore() async {
    final result = await showJellySheet<String>(
      context: context,
      reduceMotion: widget.state.reduceMotion,
      heightFactor: .82,
      maxWidth: 720,
      builder: (_) => ReaderMoreSheet(
        entries: _ReaderPageState._readerDockCatalog,
        dockActions: _readerPreferences.dockActions,
        onChanged: (list) => _applyReaderPreferences(
          _readerPreferences.copyWith(dockActions: list),
          true,
        ),
      ),
    );
    if (!mounted || result == null) return;
    _runDockAction(result);
  }

  Future<void> _refreshChapterBody() async {
    if (_sourceBook.chapters.isEmpty || !_ready) return;
    showNovelFeedback(context, '正在刷新本章…');
    final future = _loadContent(refresh: true);
    _rebuildReader(() => _content = future);
    await future;
  }

  void _previewChromeProgress(double value) {
    _pageAdvanceOrigin = null;
    _scrollAdvanceOrigin = null;
    _verifiedReading.resetPending();
    _chromeProgressPending = value;
    final generation = _contentGeneration;
    _chromeProgressFrame ??= SchedulerBinding.instance.scheduleFrameCallback((
      _,
    ) {
      _chromeProgressFrame = null;
      if (!mounted ||
          generation != _contentGeneration ||
          _chromeProgressPending == null) {
        return;
      }
      final target = _chromeProgressPending!.clamp(0.0, 1.0);
      _chromeProgressPending = null;
      if (_paginated) {
        _paged.seek(target);
      } else if (_scroll.hasClients) {
        unawaited(_seekChromeSourceProgress(target, persist: false));
      }
    });
  }

  void _cancelChromeProgress() {
    if (_chromeProgressFrame case final frame?) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(frame);
    }
    _chromeProgressFrame = null;
    _chromeProgressPending = null;
  }

  void _commitChromeProgress(double value) {
    _cancelChromeProgress();
    if (mounted) {
      if (_paginated) {
        unawaited(_seekProgress(value));
      } else {
        unawaited(_seekChromeSourceProgress(value, persist: true));
      }
    }
  }

  double? _scrollSourceFraction(double offset) {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) {
      return null;
    }
    if (offset <= .5) return 0;
    if (_scroll.position.extentAfter <= .5) return 1;
    final content = _currentContent;
    final anchor = _paragraphRegistry.capture(offset, clampToLast: true);
    if (content == null || anchor == null) return null;
    final row = content.readingOrder?.indexOf(anchor.index) ?? anchor.index;
    return ReaderSourceProgress.of(
      content,
    ).fraction((row: row, fraction: anchor.fraction));
  }

  void _reportChromeSourceProgress(double fraction) {
    final content = _currentContent;
    if (!mounted || content == null) return;
    _chromeSourceProgress.value = (
      chapter: _chapter,
      generation: _contentGeneration,
      content: content,
      fraction: fraction,
    );
  }

  Future<void> _seekChromeSourceProgress(
    double fraction, {
    required bool persist,
  }) async {
    final content = _currentContent;
    if (!_ready || !_scroll.hasClients || content == null) return;
    final value = fraction.clamp(0.0, 1.0);
    final source = ReaderSourceProgress.of(content).anchor(value);
    if (source == null) return;
    final paragraph = content.readingOrder?[source.row] ?? source.row;
    final anchor = (index: paragraph, fraction: source.fraction);
    final generation = _contentGeneration, chapter = _chapter;
    final ticket = ++_restoreTicket;
    _restoring = true;
    _idleSave?.cancel();
    _clearBookmarkLanding();
    for (var step = 0; step < 10; step++) {
      if (!mounted ||
          generation != _contentGeneration ||
          ticket != _restoreTicket ||
          chapter != _chapter ||
          !_scroll.hasClients) {
        return;
      }
      final origin = _scrollChapterOrigin, maximum = _scrollSeekMaximum;
      final lastRow =
          (content.readingOrder?.length ?? content.paragraphs.length) - 1;
      final lastParagraph = content.readingOrder?[lastRow] ?? lastRow;
      final tail = _paragraphRegistry.target((
        index: lastParagraph,
        fraction: 1.0,
      ), 0);
      final finalChapter = chapter == _sourceBook.chapters.length - 1;
      final safeEnd = finalChapter
          ? _scroll.position.maxScrollExtent
          : tail?.exact == true
          ? math.max(origin, tail!.offset - _scroll.position.viewportDimension)
          : null;
      final measured = _paragraphRegistry.target(anchor, 0);
      if (value > 0 && step == 0 && measured?.exact != true) {
        _scrollStream.restoreParagraph(
          chapter,
          source.row,
          source.fraction,
          value == 1 ? _scroll.position.viewportDimension : 0,
        );
      }
      final target = value == 0
          ? origin
          : value == 1
          ? safeEnd ?? origin + maximum
          : measured?.offset ?? origin + value * maximum;
      _scroll.jumpTo(target.clamp(origin, safeEnd ?? double.infinity));
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted ||
          generation != _contentGeneration ||
          ticket != _restoreTicket ||
          chapter != _chapter ||
          !_scroll.hasClients) {
        return;
      }
      final refined = _paragraphRegistry.target(anchor, 0);
      final nextTail = _paragraphRegistry.target((
        index: lastParagraph,
        fraction: 1.0,
      ), 0);
      final nextEnd = finalChapter
          ? _scroll.position.maxScrollExtent
          : nextTail?.exact == true
          ? math.max(
              _scrollChapterOrigin,
              nextTail!.offset - _scroll.position.viewportDimension,
            )
          : null;
      if (value == 0) {
        break;
      }
      if (value == 1) {
        if (nextEnd != null && (_scroll.offset - nextEnd).abs() < .5) break;
      } else if (refined?.exact == true &&
          (_scroll.offset -
                      refined!.offset.clamp(
                        _scrollChapterOrigin,
                        nextEnd ?? double.infinity,
                      ))
                  .abs() <
              .5) {
        break;
      }
    }
    _restoring = false;
    final actual = _scrollSourceFraction(_scroll.offset);
    if (actual != null) _reportChromeSourceProgress(actual);
    if (persist) _savePosition(notify: false);
  }

  void _toggleNightReading() {
    _rebuildReader(() => _nightIconActivation++);
    final preferences = _readerPreferences;
    final appDark = Theme.of(context).brightness == Brightness.dark;
    final nextNight = !preferences.usesNight(appDark);
    _applyReaderPreferences(
      preferences.copyWith(
        themeMode: nextNight == appDark
            ? ReaderThemeMode.follow
            : nextNight
            ? ReaderThemeMode.night
            : ReaderThemeMode.day,
      ),
      true,
    );
  }

  Rect? get _readerDockAnchor {
    if (_chrome.value == 0) return null;
    final box = _readerDockKey.currentContext?.findRenderObject();
    final overlay = Navigator.of(context).overlay?.context.findRenderObject();
    if (box is! RenderBox ||
        overlay is! RenderBox ||
        !box.hasSize ||
        !box.attached) {
      return null;
    }
    return MatrixUtils.transformRect(
      box.getTransformTo(overlay),
      Offset.zero & box.size,
    );
  }
}
