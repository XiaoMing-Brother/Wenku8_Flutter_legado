part of 'pages.dart';

class _ReviewBubble extends StatelessWidget {
  const _ReviewBubble({
    super.key,
    required this.count,
    required this.onTap,
    this.label,
    this.inline,
  });

  final int count;
  final VoidCallback onTap;
  final String? label;
  final InlineReview? inline;

  static const double _height = 22;

  static double widthFor(int count, {String? label, double aspect = 0}) {
    if (aspect > 0) return math.max(16, _height * aspect.clamp(.35, 8.0));
    final text = label?.trim().isNotEmpty == true
        ? label!.trim()
        : (count < 0 ? '0' : count.toString());
    return math.max(24, 15 + text.length * 4.8);
  }

  @override
  Widget build(BuildContext context) {
    final foreground = Theme.of(context).colorScheme.onSurfaceVariant;
    final review = inline;
    final width = widthFor(count, label: label, aspect: review?.bubbleAspect ?? 0);
    final fallback = CustomPaint(
      painter: _ReviewBubblePainter(
        color: foreground.withValues(alpha: .72),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 3, left: 2, right: 2),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: AppText(
              count == -1
                  ? '评'
                  : (label?.trim().isNotEmpty == true
                        ? label!
                        : '${count < 0 ? 0 : count}'),
              style: TextStyle(
                fontSize: 9.5,
                height: 1,
                fontWeight: FontWeight.w600,
                color: foreground,
              ),
            ),
          ),
        ),
      ),
    );
    Widget content = fallback;
    final markup = review?.svgMarkup;
    if (review != null && markup != null) {
      final ratio = MediaQuery.devicePixelRatioOf(context);
      content = ParagraphBubbleImage(
        src: review.src,
        markup: markup,
        width: width,
        height: _height,
        pixelWidth: (width * ratio).round().clamp(8, 1024),
        pixelHeight: (_height * ratio).round().clamp(8, 1024),
        color: foreground,
        darkTheme: Theme.of(context).brightness == Brightness.dark,
        fallback: fallback,
      );
    }
    return Semantics(
      button: true,
      label: count == -1
          ? '查看本段段评'
          : '查看本段 ${label?.trim().isNotEmpty == true ? label : (count < 0 ? 0 : count)} 条段评',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          AppHaptics.play(context, HapticCue.action);
          onTap();
        },
        child: SizedBox(
          width: width,
          height: _height,
          child: content,
        ),
      ),
    );
  }
}

class _ReviewBubblePainter extends CustomPainter {
  const _ReviewBubblePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(.6, .6, size.width - 1.2, size.height - 4.2),
      Radius.circular((size.height - 4.2) / 2),
    );
    canvas.drawRRect(body, paint);
    canvas.drawPath(
      Path()
        ..moveTo(6.5, body.bottom - .2)
        ..lineTo(5.5, size.height - .7)
        ..lineTo(11, body.bottom - .2),
      paint,
    );
  }

  @override
  bool shouldRepaint(_ReviewBubblePainter oldDelegate) =>
      oldDelegate.color != color;
}

extension _ReaderReviewActions on _ReaderPageState {
  // 仅 debug 且 --dart-define=REVIEW_DEMO=true 时用示例段评，便于真机验收；正式包不受影响。
  bool get _reviewDemo => const bool.fromEnvironment('REVIEW_DEMO');
  ChapterReviewData _demoReviews(int chapterId) => ChapterReviewData(
    chapterId: chapterId,
    reviewUrl: 'demo://review',
    items: const [
      ParagraphReview(
        content: '这一段写得太好了，鸡皮疙瘩起来了。',
        postTime: '2026-11-20 12:00',
        paraIndex: 0,
      ),
      ParagraphReview(content: '同感，作者这段功力很深。', postTime: '12:05', paraIndex: 1),
      ParagraphReview(
        content: '前面的伏笔在这里收回来了。',
        postTime: '12:09',
        paraIndex: 2,
      ),
    ],
  );

  int _paragraphReviewCount(int chapter, int index, ReaderContent content) {
    final inline = content.reviews[index];
    if (inline != null) return inline.count == 0 ? -2 : inline.count ?? -1;
    if (chapter < 0 || chapter >= _sourceBook.chapters.length) return 0;
    final chapterId = _sourceBook.chapters[chapter].id;
    if (_reviewDemo && chapter == _chapter) {
      final cached = ChapterReviewCache.shared.lookup(
        widget.novel.id,
        chapterId,
      );
      if (cached == null || cached.items.isEmpty) {
        ChapterReviewCache.shared.put(widget.novel.id, _demoReviews(chapterId));
      }
    }
    final data = ChapterReviewCache.shared.lookup(widget.novel.id, chapterId);
    return data?.countFor(index) ?? 0;
  }

  Widget _reviewBubble(
    int count,
    VoidCallback onTap, {
    Key? key,
    String? label,
    InlineReview? inline,
  }) => _ReviewBubble(
    key: key,
    count: count,
    label: label,
    inline: inline,
    onTap: onTap,
  );

  Future<void> _autoFetchReviews(int chapterIndex) async {
    if (!mounted || chapterIndex != _chapter) return;
    if (chapterIndex < 0 || chapterIndex >= _sourceBook.chapters.length) return;
    final chapter = _sourceBook.chapters[chapterIndex];
    final cached = ChapterReviewCache.shared.lookup(
      widget.novel.id,
      chapter.id,
    );
    final sourceKey = widget.novel.source?.sourceKey;
    if (cached != null) return;
    if (sourceKey == OfficialBookService.sourceKey(OfficialSite.fanqie)) {
      final paragraphs = _currentContent?.paragraphs ?? const <String>[];
      final bookUrl = widget.novel.source?.bookUrl ?? '';
      final chapterUrl = chapter.sourceUrl ?? '';
      if (paragraphs.isEmpty || bookUrl.isEmpty || chapterUrl.isEmpty) return;
      if (!_reviewsRequested.add(chapter.id)) return;
      final data = await FanqieReviewService().fetch(
        bookId: widget.novel.id,
        chapterId: chapter.id,
        bookUrl: bookUrl,
        chapterUrl: chapterUrl,
        paragraphs: paragraphs,
        loadComments: false,
      );
      if (data != null && chapterIndex == _chapter) {
        _bumpReviewRevision();
      }
      return;
    }
    if (sourceKey == OfficialBookService.sourceKey(OfficialSite.qimao)) {
      final paragraphs = _currentContent?.paragraphs ?? const <String>[];
      final bookUrl = widget.novel.source?.bookUrl ?? '';
      final chapterUrl = chapter.sourceUrl ?? '';
      if (paragraphs.isEmpty || bookUrl.isEmpty || chapterUrl.isEmpty) return;
      if (!_reviewsRequested.add(chapter.id)) return;
      final data = await QimaoReviewService().fetch(
        bookId: widget.novel.id,
        chapterId: chapter.id,
        bookUrl: bookUrl,
        chapterUrl: chapterUrl,
        paragraphs: paragraphs,
        loadComments: false,
      );
      if (data != null && chapterIndex == _chapter) {
        _bumpReviewRevision();
      }
      return;
    }
    final repository = widget.repository;
    if (repository is! OfflineNovelRepository || sourceKey == null) return;
    final library = repository.bookSources;
    BookSource? match;
    for (final source in library?.sources ?? const <BookSource>[]) {
      if (source.key == sourceKey) {
        match = source;
        break;
      }
    }
    // 段评依赖书源：只有书源配置了段评规则（ruleReview）才抓取。
    if (match == null || !match.hasReviewRule) return;
    final bookUrl = widget.novel.source?.bookUrl ?? '';
    final chapterUrl = chapter.sourceUrl ?? '';
    if (bookUrl.isEmpty || chapterUrl.isEmpty) return;
    if (!_reviewsRequested.add(chapter.id)) return;
    final data = await ParagraphReviewService().fetch(
      bookId: widget.novel.id,
      chapterId: chapter.id,
      sourceKey: sourceKey,
      bookUrl: bookUrl,
      chapterUrl: chapterUrl,
      rule: match.reviewRule.toMap(),
    );
    if (data != null && chapterIndex == _chapter) {
      _bumpReviewRevision();
    }
  }

  /// 打开书源自带的段评网页。
  ///
  /// 弹层盖住阅读页时系统栏必须先隐藏：路由推入会触发
  /// `ReaderScreenBinding` 重算前台状态，若这里不提前把 `_reviewOpen`
  /// 置位并隐藏系统栏，状态栏会闪一下再被弹层藏起来。
  Future<void> _showReviewSheet(Uri url, {String html = ''}) async {
    _reviewOpen = true;
    LocalPlatform.setImmersiveOverlay(true);
    LocalPlatform.setSystemBars(hideStatus: true, hideNavigation: true);
    try {
      await showJellySheet<void>(
        context: context,
        reduceMotion: widget.state.reduceMotion,
        heightFactor: .8,
        flush: true,
        builder: (_) => ReaderWebReviewSheet(url: url, html: html),
      );
    } finally {
      _reviewOpen = false;
      LocalPlatform.setImmersiveOverlay(false);
      LocalPlatform.restoreReaderSystemBars();
    }
  }

  Future<void> _openReviews({
    int? paraIndex,
    InlineReview? inline,
    int? sourceChapter,
  }) async {
    if (_sourceBook.chapters.isEmpty) return;
    final index = (sourceChapter ?? _chapter).clamp(
      0,
      _sourceBook.chapters.length - 1,
    );
    final chapter = _sourceBook.chapters[index];
    if (_reviewDemo &&
        (ChapterReviewCache.shared
                .lookup(widget.novel.id, chapter.id)
                ?.items
                .isEmpty ??
            true)) {
      ChapterReviewCache.shared.put(widget.novel.id, _demoReviews(chapter.id));
    }
    var supports = true;
    BookSource? match;
    final repository = widget.repository;
    final sourceKey = widget.novel.source?.sourceKey;
    final officialQimao =
        sourceKey == OfficialBookService.sourceKey(OfficialSite.qimao);
    final officialFanqie =
        sourceKey == OfficialBookService.sourceKey(OfficialSite.fanqie);
    if (repository is OfflineNovelRepository && sourceKey != null) {
      final library = repository.bookSources;
      for (final source in library?.sources ?? const <BookSource>[]) {
        if (source.key == sourceKey) {
          match = source;
          break;
        }
      }
      supports =
          officialQimao || officialFanqie || (match?.hasReviewRule ?? false);
    }
    final bookUrl = widget.novel.source?.bookUrl ?? '';
    final chapterUrl = chapter.sourceUrl ?? '';
    // 书源自己的点击脚本优先：Legado 直接执行 `click`/`pclick`/`js`，
    // 由 java.startBrowser/openUrl 打开段评页；这里只把目标地址带回来。
    final inlineAction = inline?.action.trim() ?? '';
    if (inlineAction.isNotEmpty &&
        sourceKey != null &&
        sourceKey.isNotEmpty &&
        chapterUrl.isNotEmpty) {
      BookSourceImageAction result;
      try {
        result = await const BookSourceTransport().imageAction(
          sourceKey: sourceKey,
          action: inlineAction,
          actionKind: inline?.actionKind ?? '',
          src: inline?.src ?? '',
          bookUrl: bookUrl,
          chapterUrl: chapterUrl,
          bookTitle: widget.novel.title,
          bookAuthor: widget.novel.author,
          chapterTitle: chapter.title,
          chapterIndex: index,
        );
      } on BookSourceEngineUnavailable {
        result = const BookSourceImageAction();
      } on PlatformException {
        result = const BookSourceImageAction();
      }
      if (!mounted) return;
      final target = Uri.tryParse(result.url);
      if (target != null &&
          target.hasAuthority &&
          (target.scheme == 'http' || target.scheme == 'https')) {
        await _showReviewSheet(
          target,
          html: result.html,
        );
        return;
      }
      final message = result.message.trim();
      if (message.isNotEmpty) showNovelFeedback(context, message);
    }
    if (inline != null && inline.webPlatform != null) {
      final jsLib = match?.raw['jsLib'];
      final url = jsLib is String ? inline.webUrl(jsLib) : null;
      if (url == null) {
        showNovelFeedback(context, '当前书源的段评地址无法识别');
        return;
      }
      await _showReviewSheet(url);
      return;
    }
    Future<ChapterReviewData?> Function()? loader;
    var providerLabel = '官方';
    if (inline != null && (officialFanqie || inline.webPlatform == 'fq')) {
      supports = true;
      providerLabel = '番茄';
      loader = () => FanqieReviewService().fetchInline(inline, chapter.id);
    } else if (inline != null) {
      // 第三方内嵌气泡本身就是一个网页入口；动作没有返回可打开的地址时，
      // 只有书源配置了 ruleReview 才能按规则取段评，不能误走番茄接口。
      if (!supports ||
          sourceKey == null ||
          bookUrl.isEmpty ||
          chapterUrl.isEmpty) {
        showNovelFeedback(context, '当前书源的段评地址无法打开');
        return;
      }
      providerLabel = '书源';
      final ruleMap = match?.reviewRule.toMap() ?? const <String, Object?>{};
      loader = () => ParagraphReviewService().fetch(
        bookId: widget.novel.id,
        chapterId: chapter.id,
        sourceKey: sourceKey,
        bookUrl: bookUrl,
        chapterUrl: chapterUrl,
        rule: ruleMap,
      );
    } else if (officialQimao) {
      providerLabel = '七猫';
      final paragraphs = _currentContent?.paragraphs ?? const <String>[];
      if (paragraphs.isNotEmpty &&
          bookUrl.isNotEmpty &&
          chapterUrl.isNotEmpty) {
        loader = () => QimaoReviewService().fetch(
          bookId: widget.novel.id,
          chapterId: chapter.id,
          bookUrl: bookUrl,
          chapterUrl: chapterUrl,
          paragraphs: paragraphs,
          focusPara: paraIndex,
        );
      }
    } else if (officialFanqie) {
      providerLabel = '番茄';
      final paragraphs = _currentContent?.paragraphs ?? const <String>[];
      if (paragraphs.isNotEmpty &&
          bookUrl.isNotEmpty &&
          chapterUrl.isNotEmpty) {
        loader = () => FanqieReviewService().fetch(
          bookId: widget.novel.id,
          chapterId: chapter.id,
          bookUrl: bookUrl,
          chapterUrl: chapterUrl,
          paragraphs: paragraphs,
          focusPara: paraIndex,
        );
      }
    } else if (supports &&
        sourceKey != null &&
        bookUrl.isNotEmpty &&
        chapterUrl.isNotEmpty) {
      final ruleMap = match?.reviewRule.toMap() ?? const <String, Object?>{};
      loader = () => ParagraphReviewService().fetch(
        bookId: widget.novel.id,
        chapterId: chapter.id,
        sourceKey: sourceKey,
        bookUrl: bookUrl,
        chapterUrl: chapterUrl,
        rule: ruleMap,
      );
    }
    await showJellySheet<void>(
      context: context,
      reduceMotion: widget.state.reduceMotion,
      heightFactor: .7,
      maxWidth: 680,
      builder: (_) => ReaderReviewSheet(
        bookId: widget.novel.id,
        chapterId: chapter.id,
        chapterTitle: _displayBook.chapters[index].title,
        sourceSupportsReview: supports,
        loader: loader,
        focusPara: inline?.paragraph ?? paraIndex,
        useChapterCache: inline == null,
        providerLabel: providerLabel,
      ),
    );
    _bumpReviewRevision();
  }
}
