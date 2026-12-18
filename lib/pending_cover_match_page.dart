import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_ui.dart';
import 'book_sources/book_source_library.dart';
import 'catalog.dart';
import 'cover_images.dart';
import 'feature_pages.dart';
import 'library_source_access.dart';
import 'library_state.dart';
import 'pending_book.dart';

/// 为导入后缺少封面的待匹配书籍补全封面，不替换书籍身份。
class PendingCoverMatchPage extends StatefulWidget {
  const PendingCoverMatchPage({
    super.key,
    required this.state,
    required this.repository,
  });

  final LibraryState state;
  final NovelRepository repository;

  @override
  State<PendingCoverMatchPage> createState() => _PendingCoverMatchPageState();
}

class _PendingCoverMatchPageState extends State<PendingCoverMatchPage> {
  bool _running = false;
  bool _cancelled = false;
  bool _ready = false;
  int _total = 0;
  int _completed = 0;
  int _matched = 0;
  int _notFound = 0;
  int _failed = 0;
  String? _currentTitle;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_start());
    });
  }

  @override
  void dispose() {
    _cancelled = true;
    if (_running) {
      unawaited(
        bookSourceLibraryOf(widget.repository)?.cancelSourceCandidateSearch(),
      );
    }
    super.dispose();
  }

  List<Novel> _targets() {
    final result = <Novel>[];
    for (final id in widget.state.shelf) {
      if (!isPendingBook(id) || widget.state.pendingBook(id) == null) continue;
      if (PersonalCovers.shared.choice(id) != null) continue;
      final book = widget.state.cachedNovel(id);
      if (book == null) continue;
      final cover = novelCoverUrl(book);
      if (cover != null && cover.isNotEmpty) continue;
      result.add(book);
    }
    return result;
  }

  Future<void> _start() async {
    if (_running) return;
    final library = bookSourceLibraryOf(widget.repository);
    if (library == null) {
      setState(() {
        _ready = true;
        _error = '当前书库不支持书源搜索';
      });
      return;
    }
    await PersonalCovers.shared.load();
    if (!mounted) return;
    final targets = _targets();
    setState(() {
      _ready = true;
      _running = targets.isNotEmpty;
      _cancelled = false;
      _total = targets.length;
      _completed = 0;
      _matched = 0;
      _notFound = 0;
      _failed = 0;
      _currentTitle = null;
      _error = null;
    });
    if (targets.isEmpty) return;
    try {
      try {
        await library.prepare();
        if (!mounted || _cancelled) return;
        if (!library.engineAvailable) {
          setState(() => _error = '书源引擎暂不可用，请先检查书源');
          return;
        }
      } on Object catch (error) {
        debugPrint('封面匹配书源初始化失败：$error');
        if (mounted) setState(() => _error = '书源初始化失败，请稍后重试');
        return;
      }

      for (final book in targets) {
        if (!mounted || _cancelled) break;
        final record = widget.state.pendingBook(book.id);
        if (record == null) {
          setState(() => _completed++);
          continue;
        }
        setState(() => _currentTitle = record.title);
        try {
          final candidate = await _findCandidate(
            record,
            library,
            () => mounted && !_cancelled,
          );
          if (!mounted || _cancelled) break;
          if (candidate == null) {
            _notFound++;
          } else {
            await novelCoverBytes(candidate);
            if (!mounted || _cancelled) break;
            if (await widget.state.updatePendingShelfBook(
              _pendingWithCover(record, candidate),
            )) {
              _matched++;
            }
          }
        } on Object catch (error) {
          debugPrint('《${record.title}》封面匹配失败：$error');
          if (mounted && !_cancelled) _failed++;
        }
        if (!mounted || _cancelled) break;
        setState(() {
          _completed++;
          _currentTitle = null;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _running = false;
          _currentTitle = null;
        });
      }
    }
  }

  Future<Novel?> _findCandidate(
    PendingBook record,
    BookSourceLibrary library,
    bool Function() current,
  ) async {
    final pending = record.toNovel();
    final hasAuthor = record.author.trim().isNotEmpty;
    if (pending.source != null) {
      try {
        final detail = await widget.repository.detail(pending);
        if (!current()) return null;
        if (_hasUsableCover(detail)) return detail;
      } on Object {
        // 原坐标失败时继续按书名、作者搜索其他书源。
      }
    }
    final cached = library.cachedCoverCandidates(
      pending,
      library.searchScope,
      checkAuthor: hasAuthor,
    );
    final cachedMatch = _pickCandidate(record, library, cached);
    if (cachedMatch != null) return cachedMatch;

    Novel? match;
    try {
      final result = await library.searchSourceCandidates(
        pending,
        checkAuthor: hasAuthor,
        scope: library.searchScope,
        current: () => current() && match == null,
        onProgress: (progress) {
          if (!current() || match != null) return;
          match = _pickCandidate(record, library, progress.items);
        },
      );
      if (!current()) return null;
      match ??= _pickCandidate(record, library, result.items);
      return match;
    } on Object {
      if (!current()) return null;
      rethrow;
    }
  }

  Novel? _pickCandidate(
    PendingBook pending,
    BookSourceLibrary library,
    Iterable<Novel> books,
  ) {
    final title = sourceSearchTitleKey(pending.title);
    if (title.isEmpty) return null;
    final author = pending.author.trim();
    final candidates = <Novel>[];
    for (final book in books) {
      if (!_hasUsableCover(book)) continue;
      if (sourceSearchTitleKey(book.title) != title) continue;
      if (author.isNotEmpty && !sameSourceAuthor(book.author, author)) continue;
      candidates.add(book);
    }
    if (candidates.isEmpty) return null;
    sortSourceCandidates(candidates, library.sources);
    return candidates.first;
  }

  bool _hasUsableCover(Novel book) {
    final source = book.source;
    if (source == null || source.bookUrl.trim().isEmpty) return false;
    return (book.coverUrl?.trim().isNotEmpty ?? false) ||
        source.coverUrl.trim().isNotEmpty ||
        source.customCoverUrl.trim().isNotEmpty;
  }

  PendingBook _pendingWithCover(PendingBook pending, Novel candidate) {
    final source = candidate.source;
    final display = candidate.coverUrl?.trim() ?? '';
    final cover = display.isNotEmpty ? display : source?.coverUrl.trim() ?? '';
    return PendingBook(
      id: pending.id,
      title: pending.title,
      author: pending.author,
      coverUrl: cover,
      customCoverUrl: source?.customCoverUrl ?? pending.customCoverUrl,
      origin: source?.sourceKey ?? pending.origin,
      originName: source?.sourceName ?? pending.originName,
      bookUrl: source?.bookUrl ?? pending.bookUrl,
      addedAt: pending.addedAt,
    );
  }

  void _stop() {
    if (!_running) return;
    setState(() {
      _cancelled = true;
      _currentTitle = null;
    });
    unawaited(
      bookSourceLibraryOf(widget.repository)?.cancelSourceCandidateSearch(),
    );
  }

  void _leave() {
    _cancelled = true;
    if (bookSourceLibraryOf(widget.repository) case final library?) {
      unawaited(library.cancelSourceCandidateSearch());
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final progress = _total == 0 ? 0.0 : _completed / _total;
    return ArchiveFeaturePage(
      title: '自动匹配封面',
      code: 'LIBRARY / COVER MATCH',
      onBack: _leave,
      child: ListView(
        padding: featurePadding(context),
        children: [
          const ArchiveSection(
            title: '待匹配书籍',
            code: 'LIBRARY / PENDING COVERS',
          ),
          const SizedBox(height: 12),
          if (!_ready)
            const ContentPanel(child: AppText('正在检查书架中的待匹配书籍…'))
          else if (_total == 0 && _error == null)
            ContentNotice(
              icon: CupertinoIcons.photo,
              title: '没有需要补全的封面',
              message: '待匹配书籍已有封面，或已手动指定默认封面。',
              onRetry: _start,
              actionLabel: '重新检查',
            )
          else
            ContentPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppText(
                    _running && _cancelled
                        ? '正在停止匹配'
                        : _running
                        ? '正在匹配 · $_completed / $_total'
                        : _error != null && _total == 0
                        ? '无法开始匹配'
                        : '已处理 $_completed / $_total',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    value: _total == 0 ? 0 : progress,
                    minHeight: 3,
                  ),
                  const SizedBox(height: 12),
                  AppText(
                    '已匹配 $_matched 本 · 未找到 $_notFound 本 · 失败 $_failed 本',
                    style: TextStyle(fontSize: 12, height: 1.4, color: muted),
                  ),
                  if (_currentTitle case final title?) ...[
                    const SizedBox(height: 8),
                    AppText(
                      '正在查找《$title》',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, height: 1.4, color: muted),
                    ),
                  ],
                  if (_error case final error?) ...[
                    const SizedBox(height: 8),
                    AppText(
                      error,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (_running)
                    GlassTextButton(
                      onPressed: _cancelled ? null : _stop,
                      child: AppText(_cancelled ? '正在停止' : '停止匹配'),
                    )
                  else
                    GlassTextButton(
                      onPressed: _start,
                      child: AppText(_completed == 0 ? '开始匹配' : '重新检查'),
                    ),
                ],
              ),
            ),
          if (_ready && (_total > 0 || _error != null)) ...[
            const SizedBox(height: 14),
            ContentPanel(
              child: AppText(
                '只处理没有封面、且未手动指定默认封面的待匹配书籍。匹配成功后会保留书籍原来的书架位置和分类，封面来自已启用的书源；未找到的书籍可稍后重试。',
                style: TextStyle(fontSize: 12, height: 1.6, color: muted),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
