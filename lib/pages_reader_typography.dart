part of 'pages.dart';

/// 阅读字体、书签与批注相关动作。
extension _ReaderTypography on _ReaderPageState {
  /// 「使用出版方字体」：从本书原 EPUB 提取并去混淆内嵌字体，注册后用其作为本书阅读字体。
  Future<void> _setUsePublisherFont(bool use) async {
    final bookId = widget.novel.id;
    final id = publisherFontId(bookId);
    if (!use) {
      await widget.state.setReaderTypeface(followAppFont, bookId: bookId);
      if (mounted) _rebuildReader();
      return;
    }
    final store = _readerLocalStore;
    if (store == null) {
      if (mounted) {
        showNovelFeedback(context, '仅本地导入的图书支持出版方字体');
        _rebuildReader();
      }
      return;
    }
    try {
      final bytes = await store.originalBytes(bookId);
      if (bytes == null) {
        if (mounted) showNovelFeedback(context, '找不到本书的原书文件');
        return;
      }
      final info = extractPublisherFontFromEpub(bytes);
      if (info == null) {
        if (mounted) showNovelFeedback(context, '本书没有可还原的出版方字体');
        return;
      }
      await widget.state.fonts.registerPublisherFont(
        id: id,
        name: info.name,
        extension: info.extension,
        bytes: info.bytes,
      );
      await widget.state.setReaderTypeface(id, bookId: bookId);
    } catch (error) {
      if (mounted) showNovelFeedback(context, '出版方字体加载失败：$error');
    } finally {
      if (mounted) _rebuildReader();
    }
  }

  Future<void> _resetTypography() async {
    final position = _currentPosition();
    if (position != null) _prepareRestore(position);
    try {
      // 单书字号和边距保存到同一条记录，依次提交以保留两组修改。
      await widget.state.setTypography(
        fontSize: defaultReaderFontSize,
        lineHeight: defaultReaderLineHeight,
        bookId: widget.novel.id,
      );
      await widget.state.setReaderPreferences(
        _readerPreferences.resetTypography(),
        bookId: widget.novel.id,
      );
    } catch (_) {
      if (mounted) {
        _restoring = false;
        showNovelFeedback(context, '排版设置保存失败，请重试');
      }
    }
  }

  void _applyTypography({
    double? fontSize,
    double? lineHeight,
    bool persist = true,
  }) {
    final font = fontSize ?? _fontSize;
    final spacing = lineHeight ?? _lineHeight;
    if (font == _fontSize && spacing == _lineHeight) {
      if (persist) {
        unawaited(
          widget.state
              .setTypography(
                fontSize: fontSize,
                lineHeight: lineHeight,
                bookId: widget.novel.id,
              )
              .catchError((Object _) {
                if (mounted) showNovelFeedback(context, '排版设置保存失败，请重试');
              }),
        );
      }
      return;
    }
    final position = _currentPosition();
    if (position != null) _prepareRestore(position);
    unawaited(
      widget.state
          .setTypography(
            fontSize: fontSize,
            lineHeight: lineHeight,
            persist: persist,
            bookId: widget.novel.id,
          )
          .catchError((Object _) {
            if (mounted) showNovelFeedback(context, '排版设置保存失败，请重试');
          }),
    );
  }

  void _applyReaderPreferences(ReaderPreferences value, bool persist) {
    final previous = _readerPreferences;
    final changesLayout = value.layoutKey != previous.layoutKey;
    if (changesLayout) {
      final position = _currentPosition();
      if (position != null) _prepareRestore(position);
    }
    final changesConversion =
        value.chineseConversion != previous.chineseConversion;
    final changesPreDownload =
        value.preDownloadAhead != previous.preDownloadAhead ||
        value.preDownloadBehind != previous.preDownloadBehind;
    if (changesPreDownload) _prefetchAdjacent();
    unawaited(
      widget.state
          .setReaderPreferences(
            value,
            persist: persist,
            bookId: widget.novel.id,
          )
          .then((_) async {
            if (!mounted || !changesConversion) return;
            // 表未就绪时先按原文显示，加载完成后重建一次。
            await ChineseConversion.ensure(value.chineseConversion);
            if (mounted) _rebuildForTextPipeline();
          })
          .catchError((Object _) {
            if (mounted) {
              _restoring = false;
              showNovelFeedback(context, '阅读偏好保存失败，请重试');
            }
          }),
    );
  }

  Future<void> _applyStyleScope(bool enabled) async {
    final position = _currentPosition();
    final before = (
      _readerPreferences.layoutKey,
      _fontSize,
      _lineHeight,
      _readerFontId,
    );
    await widget.state.setIndependentReaderStyle(widget.novel.id, enabled);
    final after = (
      _readerPreferences.layoutKey,
      _fontSize,
      _lineHeight,
      _readerFontId,
    );
    if (mounted && position != null && before != after) {
      _prepareRestore(position, alignStart: true);
    }
  }

  Future<void> _applyHiddenLanguages(
    Set<String> hidden, {
    String? onlyLanguage,
  }) async {
    final source = _unfilteredContent;
    if (source == null) return;
    final position = _currentPosition();
    await widget.state.setHiddenReaderLanguages(
      widget.novel.id,
      hidden,
      onlyLanguage: onlyLanguage,
    );
    if (!mounted || !identical(source, _unfilteredContent)) return;
    _selection.clear();
    _stopAutoScroll();
    final content = source.withHiddenLanguages(
      hidden,
      onlyLanguage: onlyLanguage,
    );
    _rebuildReader(() {
      _currentContent = content;
      _preparedDisplay[_chapter] = (
        spec: _displaySpec,
        chapter: (content: content, unfiltered: source),
      );
      if (position != null) _prepareRestore(position, alignStart: true);
      _content = Future.value((content: content, error: null));
    });
    _prefetchAdjacent();
  }

  Future<void> _applyReaderTypeface(String choice) async {
    final position = _currentPosition();
    final old = _readerFontId;
    await widget.state.setReaderTypeface(choice, bookId: widget.novel.id);
    if (mounted && position != null && old != _readerFontId) {
      _prepareRestore(position);
    }
  }

  Future<ReaderBookmark?> _addBookmark() async {
    final position = _currentPosition(bookmark: true);
    if (position == null) return null;
    _savePosition(notify: false);
    final index = position.paragraphIndex;
    final text = index == null ? '' : _currentContent?.paragraphs[index] ?? '';
    return widget.state.addBookmark(
      novel: _sourceBook,
      position: position,
      quote:
          readerIllustrationUrl(text) == null &&
              text != '[插图]' &&
              text.length <= 12000
          ? text
          : '',
    );
  }

  ReadingPosition? _quotePosition(ReaderQuoteSelection selected) {
    final position = _currentPosition(bookmark: true), anchor = selected.anchor;
    if (position == null || anchor == null) return null;
    final chapter = selected.chapter ?? _chapter;
    if (chapter < 0 || chapter >= _sourceBook.chapters.length) return null;
    final content = chapter == _chapter
        ? _currentContent
        : _scrollStream.dataFor(chapter)?.content;
    return ReadingPosition.fromJson({
      ...position.toJson(),
      'chapter': chapter,
      'chapterId': _sourceBook.chapters[chapter].id,
      'contentRevision': content?.revision ?? '',
      if (chapter != _chapter) ...{'offset': 0, 'width': 0, 'layout': ''},
      'paragraphIndex': anchor.paragraph,
      'textOffset': anchor.offset,
      'paragraphFraction': 0,
    });
  }

  Future<void> _saveQuote(ReaderQuoteSelection selected) =>
      _editQuoteAnnotation(selected, ReaderMarkStyle.highlight);

  Future<ReaderAnnotationContext?> _annotationRangeContext(
    List<ReaderUnderlineRange> ranges,
    ReadingPosition anchor,
  ) async {
    if (!mounted) return null;
    final book = _sourceBook;
    final required = <int>{};
    for (final range in ranges) {
      final index = book.chapters.indexWhere(
        (entry) => entry.id == range.chapterId,
      );
      if (index < 0) return null;
      required.add(index);
    }
    if (required.isEmpty) {
      final index = widget.state.chapterForPosition(book, anchor);
      if (index == null) return null;
      required.add(index);
    }
    final nearby = <int>{
      ...required,
      for (final index in required) ...[index - 1, index + 1],
    };
    final sources = <ReaderAnnotationChapterSource>[];
    for (final index in nearby.toList()..sort()) {
      if (index < 0 || index >= book.chapters.length) continue;
      final content =
          (index == _chapter ? _currentContent : null) ??
          _scrollStream.dataFor(index)?.content ??
          _cachedDisplay(index)?.content ??
          _preparedContent[index];
      if (content == null) {
        if (required.contains(index)) return null;
        continue;
      }
      sources.add(
        ReaderAnnotationChapterSource(
          chapterId: book.chapters[index].id,
          title: book.chapters[index].title,
          content: content,
        ),
      );
    }
    return ReaderAnnotationContext(
      novelId: book.id,
      novel: book,
      chapters: sources,
    );
  }

  List<ReaderTextMark> _annotationTextMarks(
    int chapter,
    int paragraph,
    int sourceStart,
    int length,
  ) {
    if (chapter < 0 || chapter >= _sourceBook.chapters.length) return const [];
    final result = <ReaderTextMark>[];
    for (final annotation in widget.state.annotationsFor(
      widget.novel.id,
      chapterId: _sourceBook.chapters[chapter].id,
    )) {
      final range = annotation.range;
      if (paragraph < range.startParagraph || paragraph > range.endParagraph) {
        continue;
      }
      final start = paragraph == range.startParagraph ? range.startOffset : 0;
      final end = paragraph == range.endParagraph
          ? range.endOffset
          : sourceStart + length;
      final lower = (start - sourceStart).clamp(0, length);
      final upper = (end - sourceStart).clamp(0, length);
      if (upper > lower) {
        result.add(
          ReaderTextMark(lower, upper, annotation.style, annotation.color),
        );
      }
    }
    return result;
  }

  Future<void> _editQuoteAnnotation(
    ReaderQuoteSelection selected,
    ReaderMarkStyle initialStyle,
  ) async {
    final position = _quotePosition(selected);
    if (position == null || selected.ranges.isEmpty) {
      showNovelFeedback(context, '暂时无法定位完整选区，请重新选择');
      return;
    }
    final ranges = <ReaderUnderlineRange>[];
    for (final range in selected.ranges) {
      final chapter = range.chapter ?? _chapter;
      if (chapter < 0 || chapter >= _sourceBook.chapters.length) return;
      final content = chapter == _chapter
          ? _currentContent
          : _scrollStream.dataFor(chapter)?.content ??
                _cachedDisplay(chapter)?.content ??
                _preparedContent[chapter];
      if (content == null) {
        showNovelFeedback(context, '暂时无法定位完整选区，请重新选择');
        return;
      }
      ranges.add(
        ReaderUnderlineRange(
          chapterId: _sourceBook.chapters[chapter].id,
          startParagraph: range.start.paragraph,
          startOffset: range.start.offset,
          endParagraph: range.end.paragraph,
          endOffset: range.end.offset,
          contentRevision: content.revision,
        ),
      );
    }
    _selection.clear();
    _cancelExitRequest();
    _stopAutoScroll();
    _suspendListeningFollow();
    try {
      await showReaderAnnotationEditor(
        context,
        state: widget.state,
        novelId: widget.novel.id,
        novel: _sourceBook,
        position: position,
        ranges: ranges,
        quote: selected.text,
        initialStyle: initialStyle,
        rangeContextResolver: _annotationRangeContext,
        surfaceWrapper: _readerSurface,
      );
    } catch (error) {
      if (mounted) {
        showNovelFeedback(
          context,
          error is FormatException ? error.message : '标记与批注暂时无法打开，请重试',
        );
      }
    }
  }

  Future<void> _lookupQuote(ReaderQuoteSelection selected) async {
    final text = selected.text.trim();
    if (text.isEmpty) return;
    _selection.clear();
    _cancelExitRequest();
    _stopAutoScroll();
    _suspendListeningFollow();
    try {
      final launcher = widget.dictionaryLauncher;
      if (launcher != null) {
        if (!await launcher(text) && mounted) {
          showNovelFeedback(context, '词典暂时无法打开，请重试');
        }
      } else {
        await showReaderDictionarySheet(
          context: context,
          word: text,
          reduceMotion: widget.state.reduceMotion,
          surfaceWrapper: _readerSurface,
        );
      }
    } catch (_) {
      if (mounted) showNovelFeedback(context, '词典暂时无法打开，请重试');
    }
  }
}
