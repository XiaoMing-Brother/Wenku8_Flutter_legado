part of 'pages.dart';

/// 阅读页底栏动作、来源进度与夜间切换。
extension _ReaderDockActions on _ReaderPageState {
  List<ReaderMoreEntry> get _readerEntries {
    final repository = widget.repository;
    final online =
        !isLocalBook(_sourceBook.id) && repository is OfflineNovelRepository;
    final source = _reviewBookSource();
    final chapters = _sourceBook.chapters.isNotEmpty;
    final dark = _readerPreferences.usesNight(
      Theme.of(context).brightness == Brightness.dark,
    );
    return [
      ReaderMoreEntry(
        id: 'catalogue',
        label: '目录',
        icon: CupertinoIcons.list_bullet,
        action: chapters ? _catalogue : null,
      ),
      ReaderMoreEntry(
        id: 'bookmarks',
        label: '书签',
        icon: CupertinoIcons.bookmark,
        action: () => _catalogue(initialTab: 'bookmarks'),
      ),
      ReaderMoreEntry(
        id: 'listening',
        label: '听书',
        icon: CupertinoIcons.headphones,
        visible: _listening != null,
        action: _listen,
      ),
      ReaderMoreEntry(
        id: 'find',
        label: '查找',
        icon: CupertinoIcons.search,
        action: _ready ? _findInChapter : null,
      ),
      ReaderMoreEntry(
        id: 'night',
        label: dark ? '日间' : '夜读',
        icon: dark ? CupertinoIcons.sun_max : CupertinoIcons.moon,
        action: _toggleNightReading,
      ),
      ReaderMoreEntry(
        id: 'settings',
        label: '设置',
        icon: CupertinoIcons.gear,
        action: () => _settings(),
      ),
      ReaderMoreEntry(
        id: 'reviews',
        label: '段评',
        icon: CupertinoIcons.chat_bubble,
        visible: source?.hasReviewRule == true,
        action: _ready ? () => _openReviews() : null,
      ),
      ReaderMoreEntry(
        id: 'source',
        label: '换源',
        icon: CupertinoIcons.arrow_swap,
        visible: online && repository.bookSources != null,
        action: _readerSwitchSource,
      ),
      ReaderMoreEntry(
        id: 'refresh',
        group: 'chapter',
        label: '重载本章',
        icon: CupertinoIcons.arrow_clockwise,
        visible: online,
        action: chapters
            ? () => _chapterRange(refresh: true, onlyCurrent: true)
            : null,
      ),
      ReaderMoreEntry(
        id: 'cacheChapter',
        label: '缓存本章',
        icon: CupertinoIcons.arrow_down_doc,
        pinnable: false,
        visible: online,
        action: chapters ? _cacheCurrentChapter : null,
      ),
      ReaderMoreEntry(
        id: 'editContent',
        label: '编辑正文',
        icon: CupertinoIcons.pencil,
        pinnable: false,
        visible: online,
        action: _ready ? _editChapterContent : null,
      ),
      ReaderMoreEntry(
        id: 'singleSource',
        label: '单章换源',
        group: 'chapter',
        icon: CupertinoIcons.arrow_2_squarepath,
        visible: online && repository.bookSources != null,
        action: chapters ? () => _readerSwitchSource(single: true) : null,
      ),
      ReaderMoreEntry(
        id: 'refreshRange',
        label: '范围刷新',
        group: 'chapter',
        icon: CupertinoIcons.refresh,
        visible: online,
        action: chapters ? () => _chapterRange(refresh: true) : null,
      ),
      ReaderMoreEntry(
        id: 'downloadRange',
        label: '范围下载',
        group: 'chapter',
        icon: CupertinoIcons.cloud_download,
        visible: online,
        action: chapters ? () => _chapterRange(refresh: false) : null,
      ),
      for (final item in [
        (
          'clickCustomButton',
          '书源按钮',
          CupertinoIcons.bolt,
          chapters && source?.hasReaderButton == true,
        ),
        (
          'longClickCustomButton',
          '长按操作',
          CupertinoIcons.hand_draw,
          chapters && source?.hasReaderButton == true,
        ),
        (
          'pay',
          '购买本章',
          CupertinoIcons.cart,
          chapters &&
              _chapter >= 0 &&
              _chapter < _sourceBook.chapters.length &&
              _sourceBook.chapters[_chapter].payable &&
              source?.hasChapterPay == true,
        ),
        ('login', '登录书源', CupertinoIcons.person, source?.needsLogin == true),
        (
          'check',
          '检测登录',
          CupertinoIcons.check_mark_circled,
          source?.hasLoginCheck == true,
        ),
        ('edit', '编辑书源', CupertinoIcons.pencil, source != null),
        ('disable', '禁用书源', CupertinoIcons.nosign, source?.enabled == true),
      ])
        ReaderMoreEntry(
          id: 'source-${item.$1}',
          label: item.$2,
          icon: item.$3,
          visible: item.$4,
          group: 'source',
          pinnable: false,
          action: () => _sourceOperation(item.$1),
        ),
      ReaderMoreEntry(
        id: 'rules',
        group: 'custom',
        label: '高亮规则',
        icon: CupertinoIcons.paintbrush,
        action: () => _readerExtra('rules'),
      ),
      ReaderMoreEntry(
        id: 'selection',
        group: 'custom',
        label: '选文菜单',
        icon: CupertinoIcons.selection_pin_in_out,
        action: () => _readerExtra('selection'),
      ),
      ReaderMoreEntry(
        id: 'eye',
        group: 'custom',
        label: '护眼模式',
        icon: CupertinoIcons.eye,
        action: () => _readerExtra('eye'),
      ),
    ];
  }

  Future<void> _openReaderMore() async {
    _selection.clear();
    _stopAutoScroll();
    var current = _readerPreferences;
    void save(ReaderPreferences value) {
      current = value;
      _applyReaderPreferences(value, true);
    }

    final result = await showJellySheet<String>(
      context: context,
      reduceMotion: widget.state.reduceMotion,
      surfaceWrapper: _readerSurface,
      maxHeight: math.min(760, MediaQuery.sizeOf(context).height * .82),
      maxWidth: 720,
      builder: (_) => ReaderMoreSheet(
        entries: _readerEntries,
        dockActions: _readerPreferences.dockActions,
        headerActions: _readerPreferences.headerActions,
        reduceMotion: widget.state.reduceMotion,
        onHeaderChanged: (list) => save(current.copyWith(headerActions: list)),
        onChanged: (list) => save(current.copyWith(dockActions: list)),
      ),
    );
    if (!mounted || result == null) return;
    runReaderEntry(_readerEntries, result);
  }

  Future<void> _readerExtra(
    String kind, {
    String selected = '',
    BuildContext? hostContext,
  }) async {
    _selection.clear();
    final motion = widget.state.reduceMotion;
    final prefs = _readerPreferences.extras;
    final overlayContext = hostContext ?? context;
    void save(ReaderExtras extras, [bool persist = true]) {
      if (mounted) {
        _applyReaderPreferences(
          _readerPreferences.copyWith(extras: extras),
          persist,
        );
      }
    }

    switch (kind) {
      case 'eye':
        await showJellySheet<void>(
          context: overlayContext,
          surfaceWrapper: _readerSurface,
          reduceMotion: motion,
          maxWidth: 640,
          builder: (_) => ReaderEyeSheet(
            eye: prefs.eye,
            reduceMotion: motion,
            onChanged: (eye, persist) =>
                save(prefs.copyWith(eye: eye), persist),
          ),
        );
      case 'selection':
        final menu = await showJellySheet<ReaderMenuConfig>(
          context: overlayContext,
          surfaceWrapper: _readerSurface,
          reduceMotion: motion,
          maxWidth: 640,
          heightFactor: .85,
          builder: (_) =>
              ReaderMenuSheet(config: prefs.menu, reduceMotion: motion),
        );
        if (menu != null) save(prefs.copyWith(menu: menu));
      case 'rules':
        if (selected.isNotEmpty) {
          final rule = await showJellySheet<ReaderHighlightRule>(
            context: overlayContext,
            surfaceWrapper: _readerSurface,
            reduceMotion: motion,
            maxWidth: 640,
            heightFactor: .86,
            builder: (_) =>
                ReaderRuleEditor(selected: selected, reduceMotion: motion),
          );
          if (rule != null) save(prefs.copyWith(rules: [...prefs.rules, rule]));
          return;
        }
        await showJellySheet<void>(
          context: overlayContext,
          surfaceWrapper: _readerSurface,
          reduceMotion: motion,
          maxWidth: 640,
          builder: (_) => ReaderRulesSheet(
            rules: prefs.rules,
            reduceMotion: motion,
            onChanged: (rules) => save(prefs.copyWith(rules: rules)),
          ),
        );
    }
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
