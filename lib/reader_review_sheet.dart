import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'app_interactions.dart';
import 'app_ui.dart';
import 'local_platform.dart';
import 'reader_paragraph_review.dart';

class ReaderWebReviewSheet extends StatefulWidget {
  const ReaderWebReviewSheet({
    super.key,
    required this.url,
    this.html = '',
  });

  final Uri url;
  /// 书源 `showBrowser(url, html)` 直接给的页面内容；为空时按 [url] 联网加载。
  final String html;

  @override
  State<ReaderWebReviewSheet> createState() => _ReaderWebReviewSheetState();
}

class _ReaderWebReviewSheetState extends State<ReaderWebReviewSheet> {
  bool _failed = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    // 段评页本身是沉浸式内容，隐藏系统状态栏与导航栏。
    LocalPlatform.setSystemBars(hideStatus: true, hideNavigation: true);
  }

  @override
  void dispose() {
    // 回到阅读器自己的沉浸式状态，而不是一律显示系统栏。
    LocalPlatform.restoreReaderSystemBars();
    super.dispose();
  }

  void _fail() {
    if (mounted) setState(() => _failed = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: ContentNotice(
          icon: CupertinoIcons.exclamationmark_circle,
          title: '段评网页加载失败',
          onRetry: () => setState(() {
            _failed = false;
            _loading = true;
          }),
        ),
      );
    }
    // 段评页本身就是完整网页，直接铺满弹层，不再叠 App 的标题壳。
    return Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
            child: InAppWebView(
              initialData: widget.html.isEmpty
                  ? null
                  : InAppWebViewInitialData(
                      data: widget.html,
                      baseUrl: WebUri(widget.url.toString()),
                      mimeType: 'text/html',
                      encoding: 'utf-8',
                    ),
              initialUrlRequest: widget.html.isEmpty
                  ? URLRequest(url: WebUri(widget.url.toString()))
                  : null,
              initialSettings: InAppWebViewSettings(
                useShouldOverrideUrlLoading: true,
                allowFileAccess: false,
                allowContentAccess: false,
                javaScriptCanOpenWindowsAutomatically: false,
                thirdPartyCookiesEnabled: false,
              ),
              shouldOverrideUrlLoading: (_, action) async {
                final url = action.request.url;
                // 段评页常从接口域名跳转到正文域名；只拦截
                // 自定义协议和带凭据的链接，http(s) 跳转放行。
                final allowed =
                    url != null &&
                    url.hasAuthority &&
                    url.userInfo.isEmpty &&
                    (url.scheme == 'http' || url.scheme == 'https');
                return allowed
                    ? NavigationActionPolicy.ALLOW
                    : NavigationActionPolicy.CANCEL;
              },
              onLoadStop: (_, _) {
                if (mounted && _loading) {
                  setState(() => _loading = false);
                }
              },
              onReceivedError: (_, request, _) {
                if (request.isForMainFrame == true) _fail();
              },
              onReceivedHttpError: (_, request, _) {
                if (request.isForMainFrame == true) _fail();
              },
            ),
          ),
          if (_loading)
            const IgnorePointer(
              child: Center(child: CupertinoActivityIndicator()),
            ),
        ],
      );
  }
}

/// 本章段评面板。
///
/// 读取 [ChapterReviewCache]：有数据显示头像占位 / 内容 / 时间；无数据先显示空态。
/// 若传入 [loader]，会对空缓存异步抓取一次并刷新（抓取走 native 引擎，缺失/失败时
/// 保持空态、不影响阅读）。
class ReaderReviewSheet extends StatefulWidget {
  const ReaderReviewSheet({
    super.key,
    required this.bookId,
    required this.chapterId,
    this.chapterTitle,
    this.sourceSupportsReview = true,
    this.loader,
    this.focusPara,
    this.useChapterCache = true,
    this.providerLabel = '官方',
  });

  final int bookId;
  final int chapterId;
  final String? chapterTitle;

  /// 当前书源是否配置了段评规则（`ruleReview`）。用于区分「未配置」与「暂未抓取」。
  final bool sourceSupportsReview;

  /// 空缓存时的异步抓取回调；返回抓到的数据（内部一般已写入缓存）。
  final Future<ChapterReviewData?> Function()? loader;

  /// 若指定，则只显示该段落号（paraIndex）的段评（点段落气泡时传入）。
  final int? focusPara;
  final bool useChapterCache;

  /// 评论来源的应用名称，用于提示更多评论的查看入口。
  final String providerLabel;

  @override
  State<ReaderReviewSheet> createState() => _ReaderReviewSheetState();
}

class _ReaderReviewSheetState extends State<ReaderReviewSheet> {
  ChapterReviewData? _data;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.useChapterCache) {
      _data = ChapterReviewCache.shared.lookup(widget.bookId, widget.chapterId);
    }
    final focus = widget.focusPara;
    if (_data == null ||
        _data!.items.isEmpty ||
        (focus != null &&
            !_data!.items.any((item) => item.paraIndex == focus))) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    final loader = widget.loader;
    if (loader == null || _loading) return;
    setState(() => _loading = true);
    try {
      final value = await loader();
      if (!mounted) return;
      setState(() {
        _data = value ?? _data;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final allItems = _data?.items ?? const <ParagraphReview>[];
    final items = widget.focusPara == null
        ? allItems
        : [
            for (final item in allItems)
              if (item.paraIndex == widget.focusPara) item,
          ];
    final sorted = [...items]
      ..sort((a, b) {
        final ai = a.paraIndex, bi = b.paraIndex;
        if (ai == null && bi == null) return 0;
        if (ai == null) return 1;
        if (bi == null) return -1;
        return ai.compareTo(bi);
      });
    final coveredParagraphs = items
        .map((item) => item.paraIndex)
        .whereType<int>()
        .toSet()
        .length;
    final loadedCount = items.length;
    final totalCount = widget.focusPara == null
        ? (_data?.totalCount ?? loadedCount)
        : (_data?.countFor(widget.focusPara!) ?? loadedCount);
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      children: [
        if (loadedCount > 0 || totalCount > 0) ...[
          AppText(
            _reviewSummary(loadedCount, totalCount, coveredParagraphs),
            style: TextStyle(fontSize: 12, color: muted),
          ),
          if (totalCount > loadedCount) ...[
            const SizedBox(height: 4),
            AppText(
              '仅展示首屏评论，更多评论可在${widget.providerLabel} App 查看。',
              style: TextStyle(fontSize: 11, height: 1.4, color: muted),
            ),
          ],
        ],
        if (widget.sourceSupportsReview && widget.loader != null)
          Align(
            alignment: Alignment.centerRight,
            child: GlassTextButton(
              key: const ValueKey('reader-review-refresh'),
              compact: true,
              onPressed: _loading ? null : _refresh,
              child: const AppText('刷新'),
            ),
          ),
        const SizedBox(height: 12),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: CupertinoActivityIndicator()),
          )
        else if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: AppText(
              _emptyMessage(totalCount),
              style: TextStyle(fontSize: 13, height: 1.6, color: muted),
            ),
          )
        else
          for (final item in sorted) _row(context, item, muted),
      ],
    );
  }

  String _reviewSummary(int loaded, int total, int covered) {
    final coverage = covered > 0 ? ' · 覆盖 $covered 段' : '';
    if (loaded == total) return '共 $total 条$coverage';
    return '已加载 $loaded 条 / 共 $total 条$coverage';
  }

  String _emptyMessage(int total) {
    if (total > 0) {
      return widget.focusPara == null
          ? '本章共有 $total 条段评，暂未加载到评论正文；可稍后重试或在${widget.providerLabel} App 查看。'
          : '本段共有 $total 条段评，暂未加载到评论正文；可稍后重试或在${widget.providerLabel} App 查看。';
    }
    return widget.sourceSupportsReview
        ? '本章暂无段评，可能尚未抓取；稍后重试或确认网络后可再查看。'
        : '当前书源未配置段评规则，无法显示段评。';
  }

  Widget _row(BuildContext context, ParagraphReview item, Color muted) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () async {
        await Clipboard.setData(ClipboardData(text: item.content));
        if (context.mounted) showNovelFeedback(context, '已复制段评');
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            item.avatarUrl.isEmpty
                ? ArchiveIcon(
                    CupertinoIcons.person_crop_circle,
                    size: 26,
                    color: muted,
                  )
                : ClipOval(
                    child: Image.network(
                      item.avatarUrl,
                      width: 26,
                      height: 26,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stack) => ArchiveIcon(
                        CupertinoIcons.person_crop_circle,
                        size: 26,
                        color: muted,
                      ),
                    ),
                  ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.paraIndex != null) ...[
                    AppText(
                      '第 ${item.paraIndex! + 1} 段',
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                    const SizedBox(height: 2),
                  ],
                  if (item.authorName.isNotEmpty) ...[
                    AppText(
                      item.authorName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                  ],
                  AppText(
                    item.content,
                    style: const TextStyle(fontSize: 13, height: 1.6),
                  ),
                  if (item.postTime.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    AppText(
                      item.postTime,
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
