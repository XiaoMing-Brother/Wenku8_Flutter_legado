part of 'pages.dart';

/// 阅读页页眉页脚上下文与页面骨架。
extension _ReaderScaffold on _ReaderPageState {
  /// 页眉页脚上下文：章序、章内页码、阅读进度与整书页码估算统一在这里填充。
  ReaderTipContext _tipContext(
    NovelChapter chapter, {
    int pageIndex = 0,
    int pageCount = 0,
  }) {
    final chapters = _sourceBook.chapters.length;
    final estimate = estimateWholeBookPage(
      chapterIndex: _chapter,
      chapterCount: chapters,
      pageInChapter: pageIndex,
      currentPages: pageCount,
      knownPages: _chapterPageCounts,
    );
    return ReaderTipContext(
      bookName: readerBookDisplayName(widget.novel.title),
      chapterTitle: readerChapterHeadingText(chapter.title),
      chapterIndex: _chapter,
      chapterCount: chapters,
      pageIndex: pageIndex,
      pageCount: pageCount,
      readProgress: chapters == 0
          ? ''
          : '${((_chapter + 1) * 100 / chapters).round()}%',
      wholeBookPage: estimate.page,
      wholeBookPageCount: estimate.total,
    );
  }

  Widget _readerScrollInformation(
    NovelChapter chapter, {
    bool footer = false,
  }) => ActiveListenableBuilder(
    listenable: widget.state.readerSettingsChanges,
    builder: (context) {
      if (_opening || _paginated) return const SizedBox.shrink();
      final preferences = _readerPreferences;
      if (footer ? !preferences.showsFooter : !preferences.showsHeader) {
        return const SizedBox.shrink();
      }
      final safe = _contentMedia(context).viewPadding;
      final dark = Theme.of(context).brightness == Brightness.dark;
      final tipFontSize = preferences.tipFontSize;
      final headerLine =
          MediaQuery.textScalerOf(context).scale(tipFontSize) * 1.4;
      final tipBase = _tipContext(chapter);
      final tipInfoStyle = preferences.styleTip(
        TextStyle(
          fontSize: tipFontSize,
          height: 1.3,
          color: preferences.chromeForeground(dark),
        ),
      );
      return Positioned(
        top: footer
            ? null
            : (preferences.hideSystemStatus
                  ? preferences.statusTopOffset
                  : safe.top + preferences.statusTopOffset),
        bottom: footer ? safe.bottom + preferences.footerPadding.bottom : null,
        left: footer
            ? safe.left + preferences.footerPadding.left
            : safe.left + preferences.headerPadding.left,
        right: footer
            ? safe.right + preferences.footerPadding.right
            : safe.right + preferences.headerPadding.right,
        height: footer
            ? ReaderScrollLocation.extentOf(context)
            : headerLine +
                  preferences.headerPadding.top +
                  preferences.headerPadding.bottom,
        child: ReaderLocationLayer(
          chrome: _chrome,
          interactive: !footer,
          child: RepaintBoundary(
            child: !footer
                ? Padding(
                    padding: EdgeInsets.only(
                      left: preferences.leftMargin,
                      right: preferences.rightMargin,
                    ),
                    child: ReaderTipStrip(
                      key: const ValueKey('reader-scroll-header-tip'),
                      tips: preferences.headerTips,
                      baseContext: tipBase,
                      style: tipInfoStyle,
                      divider: preferences.tipDivider,
                    ),
                  )
                : ReaderTipStrip(
                    key: const ValueKey('reader-scroll-footer-tip'),
                    tips: preferences.footerTips,
                    baseContext: tipBase,
                    style: tipInfoStyle,
                    divider: preferences.tipDivider,
                    dividerOnTop: true,
                    centeredMiddle: true,
                  ),
          ),
        ),
      );
    },
  );

  Widget _readerScaffold(
    BuildContext context,
    NovelChapter chapter,
    bool appDark,
  ) => Scaffold(
    // The catalogue owns the keyboard inset; keep the obscured article and
    // its saved scroll geometry fixed while searching in the drawer.
    resizeToAvoidBottomInset: false,
    body: ReaderEyeFilter(
      eye: _readerPreferences.extras.eye,
      dark: _readerPreferences.usesNight(appDark),
      child: ReaderRulesScope(
        rules: _readerPreferences.extras.rules,
        night: _readerPreferences.usesNight(appDark),
        child: Atmosphere(
          shareGlass: true,
          archiveBackdrop: false,
          child: Stack(
            children: [
              ReaderScreenBinding(
                state: widget.state,
                onPage: _pageBy,
                readerOverlayOpen: () =>
                    _toolsOpen ||
                    _catalogueOpen ||
                    _findOpen ||
                    _noteOpen ||
                    _reviewOpen,
              ),
              Positioned.fill(
                child: NativeGlassGroup(
                  enabled: false,
                  inherit: false,
                  child: ReaderArticleBoundary(
                    key: const ValueKey('reader-article-boundary'),
                    child: ColoredBox(
                      color: Theme.of(context).colorScheme.surface,
                      child: CallbackShortcuts(
                        bindings: {
                          const SingleActivator(
                            LogicalKeyboardKey.pageDown,
                          ): () =>
                              _pageBy(1),
                          const SingleActivator(LogicalKeyboardKey.space): () =>
                              _pageBy(1),
                          const SingleActivator(
                            LogicalKeyboardKey.pageUp,
                          ): () =>
                              _pageBy(-1),
                          const SingleActivator(LogicalKeyboardKey.home): () =>
                              _seekProgress(0),
                          const SingleActivator(LogicalKeyboardKey.end): () =>
                              _seekProgress(1),
                          const SingleActivator(
                            LogicalKeyboardKey.keyF,
                            control: true,
                          ): _findInChapter,
                          const SingleActivator(
                            LogicalKeyboardKey.keyF,
                            meta: true,
                          ): _findInChapter,
                        },
                        child: Focus(
                          autofocus: true,
                          child: Semantics(
                            customSemanticsActions: {
                              const CustomSemanticsAction(label: '切换阅读控件'):
                                  _toggleChrome,
                            },
                            child: ReaderSelection(
                              controller: _selection,
                              vertical: _readerMode == ReaderMode.vertical,
                              config: _readerPreferences.extras.menu,
                              onHighlight: (selection) => _readerExtra(
                                'rules',
                                selected: selection.text.trim(),
                              ),
                              onUnderline: (selection) => _editQuoteAnnotation(
                                selection,
                                ReaderMarkStyle.underline,
                              ),
                              onFind: (selection) {
                                _selection.clear();
                                _findInChapter(
                                  wholeBook: true,
                                  query: selection.text.trim(),
                                );
                              },
                              onBookmark: _saveQuote,
                              onDictionary: _lookupQuote,
                              onReplace: (selection) {
                                _selection.clear();
                                showReaderReplaceEditor(
                                  context,
                                  bookTitle: _sourceBook.title,
                                  selectedText: selection.text,
                                  reduceMotion: widget.state.reduceMotion,
                                  active: _replaceRulesActive,
                                );
                              },
                              onIllustrations: _volumeIllustrations,
                              onSelect: () {
                                _stopAutoScroll();
                                _suspendListeningFollow();
                              },
                              child: ReaderTouchSurface(
                                canRecord: () =>
                                    _activityEligible && !_selection.value,
                                child: ReaderTapSurface(
                                  key: const ValueKey('reader-content-tap'),
                                  controller: _contentTapSurface,
                                  onTapUp: _contentTap,
                                  onPreview: _previewContentTap,
                                  child: MediaQuery(
                                    data: _contentMedia(context),
                                    child: Builder(
                                      builder: (context) => _opening
                                          ? ReaderBackground(
                                              night: _readerPreferences
                                                  .usesNight(appDark),
                                              store: widget.state.backgrounds,
                                              preferences: _readerPreferences,
                                              paper: _readerPreferences
                                                  .background(appDark),
                                              reduceMotion:
                                                  widget.state.reduceMotion,
                                              child: BookOpeningPage(
                                                novel: _sourceBook,
                                                mode: _readerMode,
                                                onOpen: _openReader,
                                                fontFamily: _readerFontFamily,
                                                fontFamilyFallback: widget.state
                                                    .readerFallbackFontFamiliesFor(
                                                      widget.novel.id,
                                                    ),
                                              ),
                                            )
                                          : _article(context, chapter, appDark),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (_chromeTarget)
                Positioned.fill(
                  child: GestureDetector(
                    key: const ValueKey('reader-chrome-dismiss'),
                    behavior: HitTestBehavior.opaque,
                    onTap: _toggleChrome,
                  ),
                ),
              Positioned.fill(
                child: ReaderChromeLayer(
                  key: const ValueKey('reader-chrome-edge-blur'),
                  animation: _chrome,
                  child: ReaderEdgeBlur(
                    animation: _chrome,
                    topInset:
                        _readerHeaderTop(context) -
                        MediaQuery.viewPaddingOf(context).top,
                    headerExtent: _readerHeaderExtent(context),
                    compact: _hideSystemStatus,
                    blurBottom: true,
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: _chrome,
                builder: (context, _) {
                  final v = _chrome.value.clamp(0.0, 1.0);
                  if (v <= 0.01) return const SizedBox.shrink();
                  final paper = _readerPreferences.background(appDark);
                  return Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: v,
                        child: Container(
                          height:
                              DockLayout.heightOf(context) +
                              MediaQuery.paddingOf(context).bottom +
                              96,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                paper.withValues(alpha: 0),
                                paper.withValues(alpha: .55),
                                paper.withValues(alpha: .94),
                                paper,
                              ],
                              stops: const [0, .45, .8, 1],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              if (LocalPlatform.readerAppearance)
                Positioned(
                  left: 0,
                  width: 20,
                  top: MediaQuery.paddingOf(context).top + 80,
                  bottom: MediaQuery.paddingOf(context).bottom + 116,
                  child: ReaderBrightnessGesture(
                    state: widget.state,
                    onChanged: _applyReaderPreferences,
                    onExitSwipe: LocalPlatform.ios ? _requestExit : null,
                  ),
                ),
              _readerScrollInformation(chapter),
              _readerScrollInformation(chapter, footer: true),
              // 听书进行中时浮在正文上方；控件收起也保留，方便随时暂停或停止。
              if (_listening case final listening?)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom:
                      readerDockBottomPadding(context) +
                      DockLayout.heightOf(context) +
                      8,
                  child: IgnorePointer(
                    ignoring: false,
                    child: ListeningMiniBar(
                      key: const ValueKey('listening-mini-bar'),
                      controller: listening,
                      reduceMotion: widget.state.reduceMotion,
                      onOpenPanel: _listen,
                    ),
                  ),
                ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: _readerHeader(context),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    MediaQuery.paddingOf(context).left,
                    0,
                    MediaQuery.paddingOf(context).right,
                    readerDockBottomPadding(context) -
                        (LocalPlatform.ios ? readerDockPaintPadding.bottom : 0),
                  ),
                  child: Padding(
                    key: const ValueKey('reader-chrome-dock'),
                    padding: readerDockPaintPadding,
                    child: _readerBottomControls(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
