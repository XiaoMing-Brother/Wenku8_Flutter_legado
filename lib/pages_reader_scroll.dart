part of 'pages.dart';

extension _ReaderScrollBuilders on _ReaderPageState {
  Widget _scrollHeading(
    int index,
    ReaderPreferences prefs,
    bool dark, {
    double fontSize = 19,
    bool continuation = false,
    bool showTitle = true,
  }) => Semantics(
    header: true,
    label: readerSpokenChapter(
      title: _displayBook.readingTitleFor(index),
      index: index,
      count: _displayBook.chapters.length,
    ),
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        prefs.leftMargin,
        (continuation ? 24 : 0) + (prefs.showTitle ? prefs.titleTopSpacing : 0),
        prefs.rightMargin,
        prefs.showTitle ? prefs.titleBottomSpacing : 0,
      ),
      child: Column(
        crossAxisAlignment: prefs.titlePosition == ReaderTitlePosition.center
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Align(
            alignment: prefs.titlePosition == ReaderTitlePosition.center
                ? Alignment.center
                : Alignment.centerLeft,
            child: AppText(
              _authoredDirectory
                  ? '目录 ${_sourceBook.directoryIndexFor(index) + 1} / ${_sourceBook.directory.length}'
                  : readerChapterLabel(
                      _displayBook.readingTitleFor(index),
                      readerIsSectionTitle(_displayBook.readingTitleFor(index))
                          ? ''
                          : '第 ${index + 1} 章',
                    ),
              style: TextStyle(
                color: prefs.foreground(dark).withValues(alpha: .85),
                fontSize: (fontSize * .72).clamp(12.0, 20.0),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (showTitle && prefs.showTitle) ...[
            const SizedBox(height: 12),
            ReaderRuleTitle(
              readerChapterDisplayName(
                _displayBook.readingTitleFor(index),
                _displayBook.readingTitleFor(index),
              ),
              key: ValueKey(
                index == _chapter
                    ? 'reader-chapter-title'
                    : 'reader-chapter-title-$index',
              ),
              textAlign: prefs.titleTextAlign,
              style: prefs.titleStyle(
                TextStyle(color: prefs.foreground(dark), fontSize: fontSize),
              ),
            ),
            if (prefs.titleDivider)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Container(
                  width: 26,
                  height: 1,
                  color: prefs.foreground(dark).withValues(alpha: .32),
                ),
              ),
          ],
        ],
      ),
    ),
  );

  Widget _scrollFailure(Object? error, VoidCallback retry) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      AppText(
        error is FormatException
            ? error.message
            : '章节加载失败（${error.runtimeType}: $error）',
      ),
      if (error case final LocalTextReferenceFailure failure)
        if (widget.repository case final OfflineNovelRepository repo
            when repo.local != null)
          LocalTextRecovery(
            books: repo.local!,
            bookId: failure.bookId,
            onChanged: retry,
          ),
      GlassTextButton(onPressed: retry, child: const AppText('重试')),
    ],
  );

  Widget _scrollParagraph(
    BuildContext context,
    int chapter,
    ReaderContent content,
    int row,
    TextStyle style,
  ) {
    final prefs = _readerPreferences, paragraphs = content.paragraphs;
    final index = content.readingOrder?[row] ?? row;
    final registry = _scrollStream.registryFor(chapter)!;
    final reviewCount = _paragraphReviewCount(chapter, index, content);
    final cacheKey = (chapter, index, content, registry, reviewCount);
    if (_paragraphWidgets.remove(cacheKey) case final cached?) {
      _paragraphWidgets[cacheKey] = cached;
      return cached;
    }
    final review = reviewCount != 0 && chapter == _chapter
        ? _reviewBubble(
            reviewCount,
            () => _openReviews(
              paraIndex: index,
              inline: content.reviews[index],
              sourceChapter: chapter,
            ),
            key: ValueKey('reader-paragraph-bubble-$index'),
            label: content.reviews[index]?.label,
            inline: content.reviews[index],
          )
        : null;
    final body = _paragraphContent(
      paragraphs,
      index,
      style,
      content: content,
      sourceChapter: chapter,
      trailing: review,
    );
    Widget prose = Padding(
      padding: EdgeInsets.only(
        top: (content.formats[index] ?? const ReaderRichParagraph()).gapBefore(
          row == 0
              ? null
              : (content.formats[content.readingOrder?[row - 1] ?? row - 1] ??
                    const ReaderRichParagraph()),
          font: MediaQuery.textScalerOf(context).scale(style.fontSize ?? 19),
          lineHeight: style.height ?? 1.72,
          width:
              MediaQuery.sizeOf(context).width -
              prefs.leftMargin -
              prefs.rightMargin,
          defaultGap: prefs.paragraphGap,
          overrideGap: prefs.paragraphGapOverride,
        ),
        bottom: row + 1 == (content.readingOrder?.length ?? paragraphs.length)
            ? prefs.paragraphGap
            : 0,
      ),
      child: ValueListenableBuilder<int?>(
        valueListenable: _bookmarkLanding,
        child: _listening == null
            ? body
            : ListeningParagraphHighlight(
                controller: _listening!,
                novelId: widget.novel.id,
                chapter: chapter,
                chapterId: _sourceBook.chapters[chapter].id,
                paragraph: index,
                onDoubleTap: () =>
                    _doubleTapListeningParagraph(index, sourceChapter: chapter),
                interactive:
                    readerIllustrationUrl(paragraphs[index]) == null &&
                    paragraphs[index].trim() != '[插图]' &&
                    hasSpeechText(paragraphs[index]),
                child: body,
              ),
        builder: (context, selected, child) =>
            selected == index && chapter == _chapter
            ? ReaderLandingHighlight(
                reduceMotion: widget.state.reduceMotion,
                child: child!,
              )
            : child!,
      ),
    );
    if (chapter == _scrollStream.originChapter) {
      prose = LoadedContentItem(
        key: ValueKey('reader-paragraph-reveal-$index'),
        index: row - _chapterRevealFirst,
        animation: _chapterReveal,
        placeholder: const LoadingSkeleton(layout: SkeletonLayout.reader),
        child: prose,
      );
    }
    final child = Padding(
      padding: EdgeInsets.only(
        left: prefs.leftMargin,
        right: prefs.rightMargin,
      ),
      child: content.inlineOwners.containsKey(index)
          ? body
          : ReaderParagraph(
              key: ValueKey('paragraph-anchor-$chapter-$index'),
              registry: registry,
              index: index,
              textOffset: prefs.indent ? readerIndentLength : 0,
              // 正文自绘，读屏拿不到文字；按段落给一份可朗读的语义标签。
              child: Semantics(
                container: true,
                label: readerSpokenParagraph(paragraphs[index]),
                child: prose,
              ),
            ),
    );
    if (_paragraphWidgets.length >= 96) {
      _paragraphWidgets.remove(_paragraphWidgets.keys.first);
    }
    return _paragraphWidgets[cacheKey] = child;
  }

  Widget _scrollArticle(
    BuildContext context,
    ReaderPreferences prefs,
    bool dark,
    TextStyle style,
    ReaderContent? content,
    Object? error,
  ) {
    final safe = MediaQuery.viewPaddingOf(context);
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth != 0) return false;
        if (notification is ScrollStartNotification) {
          _idleSave?.cancel();
          if (notification.dragDetails != null) {
            _scrollAdvanceOrigin = notification.metrics.pixels;
            _chapterOverscroll = 0;
            _cancelExitRequest();
            _stopAutoScroll();
            _suspendListeningFollow(userDrag: true);
            _clearBookmarkLanding();
            _restoreTicket++;
            _restorePending = null;
            _restoring = false;
            _revealChapter();
          }
        } else if (notification is OverscrollNotification &&
            notification.dragDetails != null) {
          final delta = notification.overscroll;
          if (_chapterOverscroll.sign != delta.sign) _chapterOverscroll = 0;
          _chapterOverscroll += delta;
        } else if (notification is ScrollEndNotification) {
          final origin = _scrollAdvanceOrigin;
          _scrollAdvanceOrigin = null;
          if (origin != null &&
              _activityEligible &&
              (notification.metrics.pixels - origin).abs() >=
                  math.max(
                    80.0,
                    notification.metrics.viewportDimension * .35,
                  )) {
            _verifiedReading.advance();
          }
          final direction = _chapterOverscroll.abs() >= 36
              ? _chapterOverscroll.sign.toInt()
              : 0;
          _chapterOverscroll = 0;
          final atBookStart =
              _chapter == 0 && notification.metrics.extentBefore < .5;
          if (direction < 0 && atBookStart) {
            _continueChapter(direction);
          } else if (direction > 0 &&
              notification.metrics.extentAfter < 1 &&
              _chapter == _sourceBook.chapters.length - 1) {
            unawaited(_completeReadingAtEnd());
          } else {
            _saveWhenIdle();
          }
        }
        return false;
      },
      child: Padding(
        padding: EdgeInsets.only(
          top:
              (prefs.hideSystemStatus
                  ? prefs.statusTopOffset
                  : safe.top + prefs.statusTopOffset) +
              _headerZoneExtent(context, prefs) +
              prefs.marginTop,
          left: safe.left,
          right: safe.right,
          // Hidden information and visible controls share this fixed viewport.
          bottom:
              MediaQuery.viewPaddingOf(context).bottom +
              (prefs.showsFooter
                  ? prefs.footerPadding.bottom +
                        ReaderScrollLocation.extentOf(context)
                  : 0) +
              prefs.marginBottom,
        ),
        child: ClipRect(
          key: const ValueKey('reader-scroll-safe-viewport'),
          child: content == null
              ? CustomScrollView(
                  key: const ValueKey('reader-scroll'),
                  controller: _scroll,
                  slivers: [
                    SliverToBoxAdapter(
                      child: _scrollHeading(
                        _chapter,
                        prefs,
                        dark,
                        fontSize: _fontSize,
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: error == null
                          ? Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: prefs.leftMargin,
                              ),
                              child: const ReaderSkeleton(),
                            )
                          : _scrollFailure(error, _reloadContent),
                    ),
                  ],
                )
              : ReaderScrollStream<_PreparedReaderChapter>(
                  controller: _scrollStream,
                  scroll: _scroll,
                  deferPreparation: true,
                  // 上下滚动始终连续拼接章节；入场开关只控制动画效果。
                  continuous: true,
                  identity: _contentGeneration,
                  geometry: (
                    prefs.layoutKey,
                    _displaySpec,
                    _fontSize,
                    _lineHeight,
                    _readerFontId,
                    _layoutWidth,
                    _layoutTextScale,
                    prefs.hideSystemStatus,
                  ),
                  chapter: _chapter,
                  data: (
                    content: content,
                    unfiltered: _unfilteredContent ?? content,
                  ),
                  chapterCount: _sourceBook.chapters.length,
                  readingInset: _readingInset,
                  canAdopt: () =>
                      !_restoring &&
                      !_chromeProgressActive &&
                      !_selection.value &&
                      !_toolsOpen &&
                      !_catalogueOpen &&
                      !_findOpen &&
                      !_noteOpen &&
                      _listeningScrollSceneActive,
                  rowCount: (data) =>
                      data.content.readingOrder?.length ??
                      data.content.paragraphs.length,
                  load: _prepareDisplayContent,
                  onChapterChanged: _adoptScrollChapter,
                  pendingBuilder: (context, chapter, error, retry) => Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 26,
                      vertical: 12,
                    ),
                    child: error != null
                        ? _scrollFailure(error, retry)
                        : const SizedBox(
                            height: 72,
                            child: LoadingSkeleton(
                              layout: SkeletonLayout.inline,
                              label: '正在接续章节',
                            ),
                          ),
                  ),
                  itemBuilder: (context, chapter, data, row) {
                    if (row < 0) {
                      return _scrollHeading(
                        chapter,
                        prefs,
                        dark,
                        fontSize: _fontSize,
                        continuation: chapter != _scrollStream.originChapter,
                        showTitle:
                            !isLocalBook(widget.novel.id) ||
                            !readerHasLeadingChapterTitle(
                              data.content,
                              appText(
                                context,
                                _displayBook.readingTitleFor(chapter),
                              ),
                            ),
                      );
                    }
                    final count =
                        data.content.readingOrder?.length ??
                        data.content.paragraphs.length;
                    if (row < count) {
                      return _scrollParagraph(
                        context,
                        chapter,
                        data.content,
                        row,
                        style,
                      );
                    }
                    return Padding(
                      padding: EdgeInsets.fromLTRB(
                        0,
                        12,
                        0,
                        chapter + 1 == _sourceBook.chapters.length
                            ? 48 +
                                  prefs.marginBottom +
                                  (LocalPlatform.ios ? safe.bottom : 0)
                            : 12,
                      ),
                      child: chapter + 1 < _sourceBook.chapters.length
                          ? const Center(
                              child: SizedBox(width: 30, child: Divider()),
                            )
                          : const Center(
                              child: AppText(
                                '已读至当前目录末章',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _article(
    BuildContext context,
    NovelChapter chapter,
    bool dark,
  ) => AnimatedBuilder(
    animation: widget.state.readerSettingsChanges,
    builder: (context, child) =>
        FutureBuilder<({ReaderContent? content, Object? error})>(
          future: _content,
          builder: (context, snapshot) {
            final prefs = _readerPreferences;
            final chapterIndex = _chapter;
            String pageTitle(int index, ReaderTextAnchor anchor) =>
                _displayBook.readingTitleFor(
                  index,
                  paragraph: anchor.paragraph,
                  offset: anchor.offset,
                );
            _layoutKey =
                _currentContent?.layoutKey(prefs.layoutKey) ?? prefs.layoutKey;
            _layoutTextScale =
                MediaQuery.textScalerOf(context).scale(_fontSize) / _fontSize;
            // Scroll offsets are relative to the inset, clipped viewport, not the
            // status bar. Keep that band clear even after all glass is hidden.
            _readingInset = _scrollReadingInset(prefs);
            final content = _currentContent;
            final ready = content != null;
            final failed =
                snapshot.connectionState == ConnectionState.done &&
                (snapshot.hasError || snapshot.data?.error != null);
            _ready = ready;
            if (ready) {
              _restoreAfterLayout();
              _scheduleChromeHint();
            }
            final paragraphs = ready ? content.paragraphs : const <String>[];
            _paragraphCount = paragraphs.length;
            // Pagination must measure the exact resolved style that Text paints,
            // including the theme's leading distribution and fallback metrics.
            // Android emoji/CJK fallback otherwise makes the final line taller
            // than the fragment measured with a standalone partial TextStyle.
            final paragraphStyle = prefs.applyTextEffects(
              DefaultTextStyle.of(context).style
                  .merge(
                    TextStyle(
                      fontFamily: _readerFontFamily ?? 'Roboto',
                      fontFamilyFallback: widget.state
                          .readerFallbackFontFamiliesFor(widget.novel.id),
                      fontSize: _fontSize,
                      height: _lineHeight,
                      letterSpacing: prefs.letterSpacing,
                      fontWeight: prefs.textWeight.weight,
                      fontStyle: prefs.italic
                          ? FontStyle.italic
                          : FontStyle.normal,
                      color: prefs.foreground(dark),
                    ),
                  )
                  .copyWith(inherit: false),
            );
            final rowSpec = (
              _contentGeneration,
              paragraphStyle,
              prefs.indentCount,
              prefs.justify,
              prefs.paragraphGap,
              prefs.paragraphGapOverride,
              _fontSize,
              // 段间距按可用宽度和系统字号换算；宽度/缩放变化必须让缓存的
              // 段落 widget 失效，否则旋转后仍沿用旧间距。
              _layoutWidth,
              _layoutTextScale,
              prefs.leftMargin,
              prefs.rightMargin,
              _listening,
              _chapterRevealFirst,
              _illustrationsRefreshing,
              widget.state.reduceMotion,
              _reviewRevision,
            );
            if (_paragraphWidgetSpec != rowSpec) {
              _paragraphWidgetSpec = rowSpec;
              _paragraphWidgets.clear();
            }
            final safe = MediaQuery.viewPaddingOf(context);
            // Fixed information rows keep their home-indicator clearance in
            // both chrome states; showing controls never changes this geometry.
            final headerBase = prefs.hideSystemStatus
                ? prefs.statusTopOffset
                : safe.top + prefs.statusTopOffset;
            final pagedPadding = EdgeInsets.fromLTRB(
              prefs.leftMargin + safe.left,
              headerBase + _headerZoneExtent(context, prefs) + prefs.marginTop,
              prefs.rightMargin + safe.right,
              MediaQuery.viewPaddingOf(context).bottom +
                  (prefs.showsFooter
                      ? prefs.footerPadding.bottom +
                            ReaderScrollLocation.extentOf(context)
                      : 0) +
                  prefs.marginBottom,
            );
            ReaderPagedChapter? adjacent(int direction) {
              final index = _chapter + direction;
              if (index < 0 || index >= _sourceBook.chapters.length) {
                return null;
              }
              final display = _cachedDisplay(index);
              if (display == null) return null;
              return ReaderPagedChapter(
                key: (widget.novel.id, index),
                content: display.content,
                title: readerInformationTitle(
                  _displayBook.readingTitleFor(index),
                  index + 1,
                ),
                titleForAnchor: (anchor) =>
                    readerInformationTitle(pageTitle(index, anchor), index + 1),
                pageBuilder: (page) => _pagedLeaf(
                  page,
                  paragraphStyle,
                  source: display.content,
                  sourceChapter: index,
                ),
                pageBuilderKey: (
                  display.content,
                  paragraphStyle,
                  prefs.indentCount,
                  prefs.justify,
                  prefs.paragraphGap,
                  prefs.paragraphGapOverride,
                  _listening,
                ),
              );
            }

            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: novelSystemUiStyle(
                ThemeData.estimateBrightnessForColor(prefs.background(dark)),
              ),
              child: ReaderBackground(
                night: prefs.usesNight(dark),
                store: widget.state.backgrounds,
                preferences: prefs,
                paper: prefs.background(dark),
                reduceMotion: widget.state.reduceMotion,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    DefaultTextStyle.merge(
                      style: TextStyle(color: prefs.foreground(dark)),
                      child: _paginated && !ready && !failed
                          ? ReaderPageSkeleton(
                              title: chapter.title,
                              padding: pagedPadding,
                              style: paragraphStyle,
                              vertical: prefs.mode == ReaderMode.vertical,
                              preferences: prefs,
                              margin: prefs.bindingMargin,
                            )
                          : _paginated && ready
                          ? ReaderPagedView(
                              key: const ValueKey('reader-pages'),
                              chapterKey: (widget.novel.id, _chapter),
                              chapterTurnDirection: _chapterTurnDirection,
                              previousChapter: adjacent(-1),
                              nextChapter: adjacent(1),
                              onChapterTurned: _adoptPagedChapter,
                              content: content,
                              controller: _paged,
                              preferences:
                                  _flightActive && prefs.chapterEntrance
                                  ? prefs.copyWith(chapterEntrance: false)
                                  : prefs,
                              style: paragraphStyle,
                              title: chapter.title,
                              bookTitle: _sourceBook.title,
                              chrome: _chrome,
                              titleForAnchor: (anchor) =>
                                  readerInformationTitle(
                                    pageTitle(chapterIndex, anchor),
                                    chapterIndex + 1,
                                  ),
                              refineTipContext: (base) {
                                final chapters = _sourceBook.chapters.length;
                                final estimate = estimateWholeBookPage(
                                  chapterIndex: chapterIndex,
                                  chapterCount: chapters,
                                  pageInChapter: base.pageIndex,
                                  currentPages: base.pageCount,
                                  knownPages: _chapterPageCounts,
                                );
                                return base.copyWith(
                                  chapterIndex: chapterIndex,
                                  chapterCount: chapters,
                                  wholeBookPage: estimate.page,
                                  wholeBookPageCount: estimate.total,
                                );
                              },
                              position: _restorePending,
                              preservePositionStart: _restoreAlignStart,
                              padding: pagedPadding,
                              reduceMotion: widget.state.reduceMotion,
                              onReady: _pagedReady,
                              onChanged: _pagedReadingChanged,
                              onUserScroll: () {
                                _armPageAdvance();
                                _chapterSwitchTicket++;
                                _pendingChapter = null;
                                _cancelExitRequest();
                                _stopAutoScroll();
                                _suspendListeningFollow(userDrag: true);
                                _clearBookmarkLanding();
                              },
                              onBoundary: _pageBy,
                              pageBuilder: (page) => _pagedLeaf(
                                page,
                                paragraphStyle,
                                source: content,
                                sourceChapter: chapterIndex,
                                reviewCountFor: (paragraph) =>
                                    _paragraphReviewCount(
                                      chapterIndex,
                                      paragraph,
                                      content,
                                    ),
                                onReviewTap: (paragraph) => _openReviews(
                                  paraIndex: paragraph,
                                  inline: content.reviews[paragraph],
                                  sourceChapter: chapterIndex,
                                ),
                              ),
                              pageBuilderKey: rowSpec,
                              backgroundBuilder: (child) => ReaderBackground(
                                night: prefs.usesNight(dark),
                                store: widget.state.backgrounds,
                                preferences: prefs,
                                paper: prefs.background(dark),
                                reduceMotion: widget.state.reduceMotion,
                                child: child,
                              ),
                            )
                          : _scrollArticle(
                              context,
                              prefs,
                              dark,
                              paragraphStyle,
                              content,
                              snapshot.data?.error ?? snapshot.error,
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
  );
}
