part of 'pages.dart';

/// 正文章节解析、净化替换、重新分段与相邻章节预取。
extension _ReaderContentPipeline on _ReaderPageState {
  Future<ReaderContent> _prepareContent(int index, {bool refresh = false}) {
    if (!refresh) {
      if (_preparedContent[index] case final content?) {
        return Future.value(content);
      }
      if (_contentLoads[index] case final request?) return request;
    }
    late final Future<ReaderContent> request;
    request = () async {
      try {
        final body = await _requestContent(index, refresh: refresh);
        final content = await ReaderContent.parse(
          await _filterReaderTextAsync(body, index),
        );
        if (mounted &&
            (index - _chapter).abs() <= 1 &&
            identical(_contentLoads[index], request)) {
          _preparedContent[index] = content;
        }
        return content;
      } finally {
        if (identical(_contentLoads[index], request)) {
          _contentLoads.remove(index);
        }
      }
    }();
    _contentLoads[index] = request;
    return request;
  }

  /// Legado 的 `ContentProcessor` 在净化前先去掉正文开头重复的章节标题。
  /// 标题规则改写后的标题也要再试一次（Arc/部分书源会把改写后的标题写进正文）。
  String _stripDuplicateChapterTitle(String body, int index) {
    final chapters = _sourceBook.chapters;
    if (index < 0 || index >= chapters.length || body.isEmpty) return body;
    final chapter = chapters[index];
    final original = body;
    body = stripDuplicateChapterTitle(
      body,
      chapter.title,
      bookTitle: _sourceBook.title,
    );
    if (!identical(body, original) || !_replaceRulesActive) return body;
    final ruled = _replaceRules.applyTitle(
      chapter.title,
      bookTitle: _sourceBook.title,
      origin: ReplaceRuleStore.originFor(_sourceBook),
      excludedIds: _pausedReplaceIds.value,
    );
    if (ruled.trim().isEmpty || ruled.trim() == chapter.title.trim()) {
      return body;
    }
    return stripDuplicateChapterTitle(
      body,
      ruled,
      bookTitle: _sourceBook.title,
    );
  }

  /// 含 `@js:` 的净化规则必须等原生 Rhino 执行完再分段；纯 Dart 规则
  /// 仍走同步实现，避免每次翻页多一次通道往返。
  Future<String> _filterReaderTextAsync(String body, int chapterIndex) async {
    var text = await _resegmentReaderBodyAsync(
      _stripDuplicateChapterTitle(body, chapterIndex),
      chapterIndex,
    );
    // Legado 的 ContentProcessor 先做简繁转换，再跑净化规则；
    // 规则匹配到的文本因此是转换后的文本。
    text = _filterReaderConvert(text);
    if (_replaceRulesActive) {
      final chapters = _sourceBook.chapters;
      final index = chapters.isEmpty
          ? 0
          : chapterIndex.clamp(0, chapters.length - 1);
      final chapter = chapters.isEmpty ? null : chapters[index];
      text = await _replaceRules.applyContentAsync(
        text,
        bookTitle: _sourceBook.title,
        origin: ReplaceRuleStore.originFor(_sourceBook),
        bookAuthor: _sourceBook.author,
        chapterUrl: chapter?.sourceUrl ?? '',
        chapterTitle: chapter?.title ?? '',
        chapterIndex: index,
        excludedIds: _pausedReplaceIds.value,
      );
    }
    return _filterReaderCompress(text);
  }

  String _filterReaderText(String body, int chapterIndex) {
    var text = _resegmentReaderBody(
      _stripDuplicateChapterTitle(body, chapterIndex),
      chapterIndex,
    );
    text = _filterReaderConvert(text);
    if (_replaceRulesActive) {
      text = _replaceRules.applyContent(
        text,
        bookTitle: _sourceBook.title,
        origin: ReplaceRuleStore.originFor(_sourceBook),
        excludedIds: _pausedReplaceIds.value,
      );
    }
    return _filterReaderCompress(text);
  }

  /// Legado 默认开启正文重新分段：书源把整段话按行拆开时，
  /// 先按句末标点黏回、再拆对话，之后才做简繁转换与净化。
  String _resegmentReaderBody(String body, int chapterIndex) {
    if (!_shouldResegment(body)) return body;
    return ChapterResegmenter.resegment(
      body,
      _resegmentChapterTitle(chapterIndex),
      seed: _resegmentSeed(chapterIndex),
    );
  }

  Future<String> _resegmentReaderBodyAsync(
    String body,
    int chapterIndex,
  ) async {
    if (!_shouldResegment(body)) return body;
    // 长章节的分段是纯计算，放到 isolate 里，避免翻页时卡一帧。
    if (body.length < 32 * 1024) {
      return _resegmentReaderBody(body, chapterIndex);
    }
    return compute(_resegmentChapterJob, [
      body,
      _resegmentChapterTitle(chapterIndex),
      _resegmentSeed(chapterIndex),
    ]);
  }

  bool _shouldResegment(String body) {
    if (!_readerPreferences.reSegment) return false;
    if (widget.novel.source == null && !isBookSourceBook(widget.novel.id)) {
      return false;
    }
    return !body.contains(ReaderRichBody.prefix);
  }

  String _resegmentChapterTitle(int chapterIndex) {
    final chapters = _sourceBook.chapters;
    if (chapters.isEmpty) return '';
    return chapters[chapterIndex.clamp(0, chapters.length - 1)].title;
  }

  int _resegmentSeed(int chapterIndex) {
    final chapters = _sourceBook.chapters;
    return chapterIndex >= 0 && chapterIndex < chapters.length
        ? chapters[chapterIndex].id
        : chapterIndex;
  }

  // 简繁转换只改显示：转换表保证字长不变，段内字符偏移与原文一致。
  String _filterReaderConvert(String text) =>
      ReplaceRuleEngine.mapUnprotectedText(
        text,
        (part) =>
            ChineseConversion.apply(part, _readerPreferences.chineseConversion),
      );

  String _filterReaderCompress(String text) =>
      _readerPreferences.compressPunctuation
      ? compressReaderPunctuation(text)
      : text;

  void _prefetchAdjacent() {
    final preferences = _readerPreferences;
    final ahead = preferences.preDownloadAhead.clamp(0, 20);
    final behind = preferences.preDownloadBehind.clamp(0, 10);
    final keep = 1 + math.max(ahead, behind);
    _automaticContent.removeWhere(
      (index, _) => (index - _chapter).abs() > keep,
    );
    _preparedContent.removeWhere((index, _) => (index - _chapter).abs() > keep);
    _preparedDisplay.removeWhere((index, _) => (index - _chapter).abs() > keep);
    _preDownloadAround(ahead, behind);
    // The continuous view owns its next/previous slots and inline retry state.
    if (!_paginated) {
      _scrollStream.prepareAdjacent();
      return;
    }
    for (final index in [_chapter + 1, _chapter - 1]) {
      if (index < 0 || index >= _sourceBook.chapters.length) continue;
      if (widget.repository case final OfflineNovelRepository offline) {
        if (offline.offline &&
            !isLocalBook(widget.novel.id) &&
            offline.cache
                    .book(widget.novel.id)
                    ?.chapterBytes
                    .containsKey(_sourceBook.chapters[index].id) !=
                true) {
          continue;
        }
      }
      unawaited(
        _prepareDisplayContent(index).then<void>((_) {
          if (mounted &&
              _paginated &&
              (index - _chapter).abs() == 1 &&
              _cachedDisplay(index) != null) {
            _rebuildReader();
          }
        }, onError: (Object _) {}),
      );
    }
  }

  /// 预下载正文：只抓文本写进离线缓存，不做分页。
  ///
  /// 并发上限 4；换章会让本轮失效；离线、本地书和没有稳定章节 ID 的情况跳过。
  /// 失败静默处理，下一次翻页重试。
  void _preDownloadAround(int ahead, int behind) {
    if (ahead <= 0 && behind <= 0) return;
    final repository = widget.repository;
    if (repository is! OfflineNovelRepository) return;
    if (repository.offline || isLocalBook(widget.novel.id)) return;
    final chapters = _sourceBook.chapters;
    final generation = _contentGeneration;
    for (final index in preDownloadTargets(
      chapter: _chapter,
      chapterCount: chapters.length,
      ahead: ahead,
      behind: behind,
    )) {
      final chapter = chapters[index];
      if (chapter.id <= 0) continue;
      if (_preDownloadInFlight.length >= 4) return;
      if (!_preDownloadInFlight.add(chapter.id)) continue;
      unawaited(() async {
        try {
          final saved = await repository.cache.readChapter(
            widget.novel.id,
            chapter.id,
          );
          if (saved != null && saved.isNotEmpty) return;
          if (!mounted || generation != _contentGeneration) return;
          await repository.chapterContent(widget.novel.id, chapter);
        } catch (_) {
          // 预取失败不影响当前阅读。
        } finally {
          _preDownloadInFlight.remove(chapter.id);
        }
      }());
    }
  }

  void _deferContentWarmup(int generation, ReaderContent content) {
    // Borrow frames already driven by the route/reveal. A blocked idle task
    // would continuously reschedule event-loop callbacks during animation;
    // this check never starts a ticker or requests another frame of its own.
    void afterFrame(Duration _) {
      if (!mounted || generation != _contentGeneration) return;
      final route = ModalRoute.of(context);
      final entering =
          route?.animation?.status == AnimationStatus.forward ||
          route?.animation?.status == AnimationStatus.reverse;
      final preparing =
          !_ready ||
          _restoring ||
          (_paginated
              ? !_paged.ready
              : _chapterRevealPending || _chapterReveal.isAnimating);
      if (entering || preparing) {
        WidgetsBinding.instance.addPostFrameCallback(afterFrame);
        return;
      }
      _prefetchAdjacent();
      if (content.paragraphs.any((p) => p.trim() == '[插图]') &&
          widget.repository is OfflineNovelRepository) {
        unawaited(_refreshIllustrations(automatic: true));
      }
    }

    WidgetsBinding.instance.addPostFrameCallback(afterFrame);
  }

  Future<ReaderContent> _automaticIllustrations(
    ReaderContent source,
    int chapter,
  ) async {
    if (isLocalBook(widget.novel.id)) return source;
    if (_automaticContent[chapter] case (
      final original,
      final effective,
    ) when identical(original, source)) {
      return effective;
    }
    final local = widget.repository is OfflineNovelRepository
        ? (widget.repository as OfflineNovelRepository).local
        : null;
    if (local == null || local.originals.isEmpty) return source;
    final title = seriesTitleKey(widget.novel.title),
        section = _sourceBook.chapters[chapter];
    final volume = inferLocalSeries(
      '${widget.novel.title} ${section.volumeTitle}',
    )?.number;
    final candidates = <(Novel, NovelChapter)>[];
    for (final book in local.originals) {
      final hint = local.seriesHint(book.id);
      if ((hint?.key ?? seriesTitleKey(book.title)) != title ||
          (volume != null && hint?.number != null && hint!.number != volume)) {
        continue;
      }
      if (book.author != '本地书籍' &&
          seriesTitleKey(book.author) != seriesTitleKey(widget.novel.author)) {
        continue;
      }
      for (final entry in book.chapters) {
        if (seriesTitleKey(entry.title) == seriesTitleKey(section.title)) {
          candidates.add((book, entry));
        }
      }
    }
    ReaderContent result = source;
    var matched = 0;
    // Ambiguous short chapter labels must not trigger a library-wide parse.
    if (candidates.length <= 4) {
      for (final (book, entry) in candidates) {
        try {
          final reference = await ReaderContent.parse(
            await local.chapterContent(book.id, entry),
          );
          final placed = autoIllustrationsFromReference(source, reference);
          if (!identical(placed, source)) {
            result = placed;
            matched++;
          }
        } catch (_) {
          /* A missing reference never blocks the original prose. */
        }
      }
    }
    if (matched != 1) result = source;
    _automaticContent[chapter] = (source, result);
    return result;
  }
}
