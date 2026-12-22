part of 'pages.dart';

/// 分页阅读的叶子页、段评气泡与横向片段渲染。
extension _ReaderPagedBuilders on _ReaderPageState {
  Widget _pagedLeaf(
    ReaderLeaf page,
    TextStyle style, {
    ReaderContent? source,
    int? sourceChapter,
    int Function(int paragraph)? reviewCountFor,
    ValueChanged<int>? onReviewTap,
  }) {
    // This leaf may remain on screen as the outgoing chapter. Its deferred
    // builders must keep its source, not consult the next chapter's state.
    final content = source ?? _currentContent!,
        chapterIndex = sourceChapter ?? _chapter;
    if (page.fragments.length == 1 &&
        page.fragments.first.image &&
        readerIllustrationUrl(
              page.fragments.first.text,
            )?.startsWith('wenku-local:') !=
            true) {
      return ReaderTurnPart(
        bounds: page.fragments.first.rect,
        child: _paragraphContent(
          content.paragraphs,
          page.fragments.first.paragraph,
          style,
          fullPage: true,
          content: content,
          sourceChapter: chapterIndex,
        ),
      );
    }
    if (page.vertical) {
      final key = GlobalKey(debugLabel: 'reader-vertical-page');
      Offset? doubleTap;
      Widget verticalPage(
        BuildContext context,
        ({bool active, int? paragraph}) listening,
        Widget? child,
      ) => AnimatedBuilder(
        animation: Listenable.merge([
          _findMatch,
          _bookmarkLanding,
          widget.state.underlineChanges,
        ]),
        builder: (context, _) {
          final selected = _findMatch.value;
          final match =
              selected != null &&
                  (selected.chapter == null || selected.chapter == chapterIndex)
              ? selected
              : null;
          final body = ReaderSelectionFragment(
            controller: _selection,
            chapter: chapterIndex,
            text: page.text,
            paragraphEnds: [
              for (var i = 0; i < page.glyphs.length; i++)
                if (i + 1 == page.glyphs.length ||
                    page.glyphs[i].paragraph != page.glyphs[i + 1].paragraph)
                  page.glyphs[i].end,
            ],
            anchorForOffset: (offset) {
              for (final glyph in page.glyphs) {
                if (glyph.end > offset) {
                  return (
                    paragraph: glyph.paragraph,
                    offset:
                        glyph.sourceStart +
                        (offset - glyph.start).clamp(
                          0,
                          glyph.sourceEnd - glyph.sourceStart,
                        ),
                  );
                }
              }
              return null;
            },
            anchorForEndOffset: (offset) {
              for (final glyph in page.glyphs.reversed) {
                if (glyph.start < offset) {
                  return (
                    paragraph: glyph.paragraph,
                    offset:
                        glyph.sourceStart +
                        (offset - glyph.start).clamp(
                          0,
                          glyph.sourceEnd - glyph.sourceStart,
                        ),
                  );
                }
              }
              return null;
            },
            child: ReaderVerticalText(
              key: key,
              page: page,
              glyphCache: _verticalGlyphs,
              style: style.copyWith(
                fontSize: MediaQuery.textScalerOf(
                  context,
                ).scale(style.fontSize ?? 19),
              ),
              highlightParagraph: _bookmarkLanding.value,
              listeningParagraph: listening.paragraph,
              annotations: widget.state.annotationsFor(
                widget.novel.id,
                chapterId: _sourceBook.chapters[chapterIndex].id,
              ),
              match: match == null
                  ? null
                  : (
                      paragraph: match.paragraph,
                      start: match.start,
                      end: match.end,
                    ),
            ),
          );
          return !listening.active
              ? body
              : GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onDoubleTapDown: (details) =>
                      doubleTap = details.localPosition,
                  onDoubleTap: () {
                    if (_selection.value || doubleTap == null) return;
                    final render = key.currentContext?.findRenderObject();
                    final glyph = render is RenderReaderVerticalText
                        ? render.glyphAt(doubleTap!)
                        : null;
                    if (glyph != null) {
                      AppHaptics.play(context, HapticCue.action);
                      unawaited(
                        _doubleTapListeningParagraph(
                          glyph.paragraph,
                        ).catchError((Object _) {}),
                      );
                    }
                  },
                  child: body,
                );
        },
      );
      final controller = _listening;
      final body = controller == null
          ? verticalPage(context, (active: false, paragraph: null), null)
          : SelectedValueBuilder<
              ListeningSnapshot,
              ({bool active, int? paragraph})
            >(
              pauseWhenCovered: true,
              listenable: controller.snapshot,
              select: (state) {
                final active =
                    state.active && state.novel?.id == widget.novel.id;
                return (
                  active: active,
                  paragraph: active && state.chapter == chapterIndex
                      ? state.current?.paragraph
                      : null,
                );
              },
              builder: verticalPage,
            );
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: body),
          for (final (index, fragment) in page.fragments.indexed)
            if (fragment.image)
              Positioned.fromRect(
                rect: fragment.rect,
                child: ReaderFragmentMotion(
                  fragment: fragment,
                  index: index,
                  count: page.fragments.length,
                  child: _paragraphContent(
                    content.paragraphs,
                    fragment.paragraph,
                    style,
                    sizedImage: true,
                    content: content,
                    sourceChapter: chapterIndex,
                  ),
                ),
              ),
          for (final glyph in page.glyphs)
            if (glyph.note != null)
              Positioned.fromRect(
                rect: glyph.rect.inflate(2),
                child: Semantics(
                  button: true,
                  label: '查看注释',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _openEpubNote(
                      glyph.note!,
                      content: content,
                      sourceChapter: chapterIndex,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
          for (final fragment in page.fragments)
            if (fragment.rule)
              Positioned.fromRect(
                rect: fragment.rect,
                child: Center(
                  child: Container(
                    width: 1,
                    color: style.color?.withValues(alpha: .4),
                  ),
                ),
              ),
        ],
      );
    }
    return Builder(
      builder: (context) {
        final previous = ReaderReflowScope.maybeOf(context)?.previous.fragments;
        final paragraphs = {
          for (final fragment in page.fragments) fragment.paragraph,
        };
        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (final (index, fragment) in page.fragments.indexed)
              Positioned.fromRect(
                rect: fragment.rect,
                child: ReaderFragmentMotion(
                  fragment: fragment,
                  index: index,
                  count: page.fragments.length,
                  previousBuilder: (old) => _horizontalFragment(
                    old,
                    style,
                    content: content,
                    chapter: chapterIndex,
                  ),
                  child: _horizontalFragment(
                    fragment,
                    style,
                    content: content,
                    chapter: chapterIndex,
                  ),
                ),
              ),
            if (previous != null)
              for (final (index, fragment) in previous.indexed)
                if (!paragraphs.contains(fragment.paragraph))
                  Positioned.fromRect(
                    rect: fragment.rect,
                    child: ReaderLeavingFragment(
                      fragment: fragment,
                      index: index,
                      count: previous.length,
                      child: _horizontalFragment(
                        fragment,
                        style,
                        content: content,
                        chapter: chapterIndex,
                      ),
                    ),
                  ),
            if (reviewCountFor != null && onReviewTap != null)
              ..._pagedReviewBubbles(
                context,
                page,
                content,
                chapterIndex,
                reviewCountFor,
                onReviewTap,
              ),
          ],
        );
      },
    );
  }

  Iterable<Widget> _pagedReviewBubbles(
    BuildContext context,
    ReaderLeaf page,
    ReaderContent content,
    int chapter,
    int Function(int paragraph) countFor,
    ValueChanged<int> onTap,
  ) sync* {
    final seen = <int>{};
    for (final fragment in page.fragments) {
      if (fragment.rule || fragment.image) continue;
      final paragraph = fragment.paragraph;
      if (paragraph < 0 || paragraph >= content.paragraphs.length) continue;
      if (fragment.end < content.paragraphs[paragraph].length) continue;
      if (!seen.add(paragraph)) continue;
      final count = countFor(paragraph);
      if (count == 0) continue;
      final line = fragment.lines.last;
      final review = content.reviews[paragraph];
      final label = review?.label;
      final width = _ReviewBubble.widthFor(
        count,
        label: label,
        aspect: review?.bubbleAspect ?? 0,
      );
      final top = (fragment.rect.top + line.top + (line.height - 22) / 2).clamp(
        0.0,
        fragment.rect.bottom - 22,
      );
      final alignment =
          content.formats[paragraph]?.textAlign(
            _readerPreferences.justify ? TextAlign.justify : TextAlign.start,
          ) ??
          TextAlign.start;
      final lineWidth = line.width > 0 ? line.width : fragment.rect.width;
      final lineLeft = switch (alignment) {
        TextAlign.center => math.max(
          0.0,
          (fragment.rect.width - lineWidth) / 2,
        ),
        TextAlign.end ||
        TextAlign.right => math.max(0.0, fragment.rect.width - lineWidth),
        _ => 0.0,
      };
      yield Positioned(
        left: fragment.rect.left + lineLeft + lineWidth + 5,
        top: top.toDouble(),
        child: SizedBox(
          width: width,
          child: _reviewBubble(
            count,
            () => onTap(paragraph),
            key: ValueKey('reader-paged-bubble-$chapter-$paragraph'),
            label: label,
            inline: review,
          ),
        ),
      );
    }
  }

  Widget _horizontalFragment(
    ReaderPageFragment fragment,
    TextStyle style, {
    required ReaderContent content,
    required int chapter,
  }) => ValueListenableBuilder<int?>(
    valueListenable: _bookmarkLanding,
    child: Builder(
      builder: (context) {
        if (fragment.rule) {
          return const Center(child: Divider(indent: 24, endIndent: 24));
        }
        if (fragment.image) {
          return _paragraphContent(
            content.paragraphs,
            fragment.paragraph,
            style,
            sizedImage: true,
            content: content,
            sourceChapter: chapter,
          );
        }
        final text = ReaderSelectionFragment(
          controller: _selection,
          chapter: chapter,
          text: fragment.text,
          selectableOffset: fragment.indent ? readerIndentLength : 0,
          anchorForOffset: (offset) => (
            paragraph: fragment.paragraph,
            offset: fragment.start + offset.clamp(0, fragment.text.length),
          ),
          child: ReaderHighlightText(
            text: fragment.text,
            index: fragment.paragraph,
            chapter: chapter,
            sourceStart: fragment.start,
            sourceParagraph: content.paragraphs[fragment.paragraph],
            continuesParagraph:
                fragment.end < content.paragraphs[fragment.paragraph].length,
            match: _findMatch,
            underlineChanges: widget.state.underlineChanges,
            annotations: () => _annotationTextMarks(
              chapter,
              fragment.paragraph,
              fragment.start,
              fragment.text.length,
            ),
            style: style,
            format: content.formats[fragment.paragraph]?.slice(
              fragment.start,
              fragment.end,
            ),
            onNote: (id) =>
                _openEpubNote(id, content: content, sourceChapter: chapter),
            indent: fragment.indent ? _readerPreferences.indentCount : 0,
            textAlign: _readerPreferences.justify
                ? TextAlign.justify
                : TextAlign.start,
          ),
        );
        return _listening == null
            ? text
            : ListeningParagraphHighlight(
                controller: _listening!,
                novelId: widget.novel.id,
                chapter: chapter,
                chapterId: _sourceBook.chapters[chapter].id,
                paragraph: fragment.paragraph,
                onDoubleTap: () => _doubleTapListeningParagraph(
                  fragment.paragraph,
                  sourceChapter: chapter,
                ),
                child: text,
              );
      },
    ),
    builder: (context, selected, child) => selected == fragment.paragraph
        ? ReaderLandingHighlight(
            reduceMotion: widget.state.reduceMotion,
            child: child!,
          )
        : child!,
  );
}
