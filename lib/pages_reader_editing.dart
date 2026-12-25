part of 'pages.dart';

/// 正文修正、本章缓存与阅读中换源。
extension _ReaderEditing on _ReaderPageState {
  /// 人工修正当前章节的正文：只对已缓存的章节开放，保存后重新加载本章。
  Future<void> _editChapterContent() async {
    final repository = widget.repository;
    final book = _sourceBook;
    final content = _currentContent;
    if (content == null || book.chapters.isEmpty) return;
    if (repository is! OfflineNovelRepository) {
      showNovelFeedback(context, '当前书籍暂不支持正文编辑', haptic: HapticCue.error);
      return;
    }
    final chapter = book.chapters[_chapter];
    final cached =
        repository.cache.book(book.id)?.chapterBytes.containsKey(chapter.id) ??
        false;
    if (!cached) {
      showNovelFeedback(context, '本章尚未缓存，先缓存本章再编辑');
      return;
    }
    final paragraphs = await showJellySheet<List<String>>(
      context: context,
      reduceMotion: widget.state.reduceMotion,
      surfaceWrapper: _readerSurface,
      size: ArchiveSheetSize.large,
      builder: (_) => ReaderContentEditor(
        chapterTitle: chapter.title,
        paragraphs: content.paragraphs,
        onSave: (sheet, draft) async {
          final overwrite = await confirmNovelAction(
            sheet,
            title: '保存本章修改？',
            message: '「${chapter.title}」的本机缓存将替换为纯文本，原有的注音、强调和脚注会丢失。书源原文不受影响。',
            confirmLabel: '保存修改',
            destructive: true,
            reduceMotion: widget.state.reduceMotion,
          );
          if (!mounted || !sheet.mounted || !overwrite) return null;
          return repository.saveEditedChapter(book.id, chapter.id, draft);
        },
      ),
    );
    if (paragraphs == null || !mounted) return;
    showNovelFeedback(context, '已保存本章正文');
    final future = _loadContent(refresh: true);
    _rebuildReader(() => _content = future);
    await future;
  }

  /// 只缓存当前这一章：阅读中遇到需要留存的章节时不必回书架。
  void _cacheCurrentChapter() {
    final repository = widget.repository;
    final book = _sourceBook;
    if (repository is! OfflineNovelRepository) {
      showNovelFeedback(context, '本地书籍无需缓存', haptic: HapticCue.error);
      return;
    }
    if (book.chapters.isEmpty) return;
    final chapter = book.chapters[_chapter];
    final cached =
        repository.cache.book(book.id)?.chapterBytes.containsKey(chapter.id) ??
        false;
    if (cached) {
      showNovelFeedback(context, '「${chapter.title}」已在缓存中');
      return;
    }
    // 单章任务会和整本任务共用同一条队列；已有任务在跑时直接提示。
    if (repository.jobFor(book.id)?.active == true) {
      showNovelFeedback(context, '正在缓存这本书，稍等片刻');
      return;
    }
    AppHaptics.play(context, HapticCue.action);
    repository.download(book, chapterIds: {chapter.id});
    showNovelFeedback(context, '正在缓存「${chapter.title}」');
  }

  Future<void> _readerSwitchSource({bool single = false}) async {
    final index = _chapter;
    final repository = widget.repository;
    final library = repository is OfflineNovelRepository
        ? repository.bookSources
        : null;
    if (library == null) {
      showNovelFeedback(context, '当前版本未启用书源，无法换源', haptic: HapticCue.error);
      return;
    }
    final current = _sourceBook;
    Novel? candidate;
    try {
      await library.prepare();
      if (!mounted) return;
      candidate = await showJellySheet<Novel>(
        context: context,
        reduceMotion: widget.state.reduceMotion,
        surfaceWrapper: _readerSurface,
        size: ArchiveSheetSize.large,
        builder: (_) => SourceSwitchSheet(
          showClose: false,
          novel: current,
          repository: repository,
          library: library,
        ),
      );
    } on Object catch (error) {
      if (mounted) {
        showNovelFeedback(
          context,
          error is FormatException ? error.message : '书源列表暂时无法打开',
          haptic: HapticCue.error,
        );
      }
      return;
    }
    if (!mounted || candidate == null) return;
    if (single && repository is OfflineNovelRepository) {
      try {
        if (candidate.id == current.id) throw const FormatException('请选择其他书源');
        showNovelFeedback(context, '正在加载候选目录…');
        final detail = await repository.remote.detail(candidate);
        final chapters = await repository.remote.chapters(detail.id);
        if (chapters.isEmpty) throw const FormatException('候选书源没有可用章节');
        if (!mounted || _sourceBook.id != current.id) return;
        final match = chapters.indexWhere(
          (c) => c.title.trim() == current.chapters[index].title.trim(),
        );
        final target = await showJellySheet<int>(
          context: context,
          reduceMotion: widget.state.reduceMotion,
          surfaceWrapper: _readerSurface,
          size: ArchiveSheetSize.large,
          builder: (_) => ReaderCatalogue(
            novel: detail.withChapters(chapters),
            currentChapter: match < 0
                ? index.clamp(0, chapters.length - 1)
                : match,
            reduceMotion: widget.state.reduceMotion,
            pickingSource: true,
          ),
        );
        if (target == null || !mounted) return;
        final confirmed = await confirmNovelAction(
          context,
          title: '仅替换本章正文？',
          message:
              '用「${candidate.source?.sourceName ?? candidate.title}」的「${chapters[target].title}」覆盖「${current.chapters[index].title}」的本机正文和手动修改。整书来源、目录与其他章节保持不变，刷新本章后恢复原书源正文。',
          confirmLabel: '替换本章',
          destructive: true,
          reduceMotion: widget.state.reduceMotion,
        );
        if (!confirmed || !mounted || _sourceBook.id != current.id) return;
        await repository.replaceReaderChapter(
          current,
          index,
          detail.withChapters(chapters),
          chapters[target],
        );
        if (!mounted || _sourceBook.id != current.id) return;
        _rebuildForTextPipeline();
        showNovelFeedback(context, '已替换本章正文');
      } on Object catch (error) {
        if (mounted) {
          showNovelFeedback(
            context,
            error is FormatException ? error.message : '本章换源失败，请重试',
            haptic: HapticCue.error,
          );
        }
      }
      return;
    }
    final chosen = candidate;
    _savePosition(notify: false);
    try {
      final Novel switched;
      if (repository is OfflineNovelRepository) {
        switched = await repository.switchSource(current, chosen);
      } else {
        switched = await library.switchSource(current, chosen);
      }
      _sourceChanged = true;
      await widget.state.applySourceSwitch(
        current,
        switched,
        includeActiveReader: true,
      );
      widget.onSourceSwitched?.call(switched);
      if (!mounted) return;
      showNovelFeedback(
        context,
        '已切换到「${switched.source?.sourceName ?? '新书源'}」',
        haptic: HapticCue.success,
      );
      await _exitReader();
    } on Object catch (error) {
      if (mounted) {
        showNovelFeedback(
          context,
          error is FormatException ? error.message : '换源失败，请稍后重试',
          haptic: HapticCue.error,
        );
      }
    }
  }

  Future<void> _chapterRange({
    required bool refresh,
    bool onlyCurrent = false,
    bool confirm = true,
  }) async {
    final repository = widget.repository;
    final book = _sourceBook;
    if (repository is! OfflineNovelRepository || book.chapters.isEmpty) return;
    final range = onlyCurrent
        ? (_chapter + 1, _chapter + 1)
        : await showJellySheet<(int, int)>(
            context: context,
            reduceMotion: widget.state.reduceMotion,
            surfaceWrapper: _readerSurface,
            size: ArchiveSheetSize.medium,
            builder: (_) => ReaderRangeSheet(
              book: book,
              index: _chapter,
              refresh: refresh,
              repository: repository,
            ),
          );
    if (!mounted || range == null) return;
    try {
      final ids = readerRangeIds(book.chapters, range.$1, range.$2);
      if (refresh && confirm) {
        final ok = await confirmNovelAction(
          context,
          title: '刷新所选正文？',
          message:
              '重新获取第 ${range.$1}–${range.$2} 章，共 ${ids.length} 章。成功获取的章节会覆盖本机正文、手动编辑及单章换源结果。正文获取失败时保留原缓存；插图获取失败时可再次下载补齐。',
          confirmLabel: '刷新正文',
          destructive: true,
          reduceMotion: widget.state.reduceMotion,
        );
        if (!ok || !mounted) return;
      }
      if (_sourceBook.id != book.id) return;
      final job = repository.readerRange(book, ids, refresh: refresh);
      if (job == null) {
        showNovelFeedback(context, '本书已有任务进行中');
        return;
      }
      showNovelFeedback(context, '已开始${refresh ? '刷新' : '下载'} ${ids.length} 章');
      await job.done;
      if (!mounted || _sourceBook.id != book.id) return;
      if (refresh) _rebuildForTextPipeline();
      final verb = refresh ? '刷新' : '下载';
      showNovelFeedback(
        context,
        job.phase == DownloadPhase.completed
            ? '$verb完成 · ${job.completed} 章'
            : job.total > 0 && job.completed > 0
            ? '$verb部分完成 · ${job.completed}/${job.total} 章 · ${job.label}'
            : job.label,
      );
    } on Object catch (error) {
      if (mounted) {
        showNovelFeedback(
          context,
          error is FormatException ? error.message : '章节任务失败，请重试',
        );
      }
    }
  }

  Future<void> _sourceOperation(String action) async {
    if (_sourceActionBusy) {
      showNovelFeedback(context, '书源操作仍在执行，请稍候');
      return;
    }
    final repository = widget.repository;
    if (repository is! OfflineNovelRepository) return;
    final library = repository.bookSources;
    final source = _reviewBookSource();
    if (library == null || source == null) return;
    final motion = widget.state.reduceMotion;
    _sourceActionBusy = true;
    try {
      try {
        switch (action) {
          case 'clickCustomButton':
          case 'longClickCustomButton':
          case 'pay':
            final book = _sourceBook;
            final index = _chapter;
            final chapter = book.chapters[index];
            final pay = action == 'pay';
            if (pay) {
              if (!chapter.payable || !source.hasChapterPay) return;
              final ok = await confirmNovelAction(
                context,
                title: '购买本章？',
                message:
                    '「${source.name}」将执行「${chapter.title}」的购买脚本，可能直接扣除该书源账户的余额。请确认价格和账号后再继续。',
                confirmLabel: '确认购买',
                reduceMotion: motion,
              );
              if (!mounted ||
                  !ok ||
                  _chapter != index ||
                  book.id != _sourceBook.id) {
                return;
              }
            } else if (!source.hasReaderButton) {
              return;
            }
            showNovelFeedback(context, pay ? '正在执行购买脚本…' : '正在执行书源操作…');
            final result = await const BookSourceTransport().imageAction(
              sourceKey: source.key,
              readerAction: action,
              action: '',
              src: '',
              bookUrl: book.source!.bookUrl,
              chapterUrl: chapter.sourceUrl ?? '',
              bookTitle: book.title,
              bookAuthor: book.author,
              chapterIndex: index,
              chapterTitle: chapter.title,
            );
            if (!mounted) return;
            final url = Uri.tryParse(result.url);
            if (url != null &&
                url.hasAuthority &&
                ['http', 'https'].contains(url.scheme)) {
              await _showReviewSheet(
                url,
                html: result.html,
                failureTitle: pay ? '购买页面加载失败' : '书源页面加载失败',
              );
            } else if (pay && result.paid) {
              showNovelFeedback(context, '书源已确认购买');
              if (book.id == _sourceBook.id && index == _chapter) {
                await _chapterRange(
                  refresh: true,
                  onlyCurrent: true,
                  confirm: false,
                );
              }
            } else {
              showNovelFeedback(
                context,
                result.message.isNotEmpty
                    ? result.message
                    : result.title.isNotEmpty
                    ? result.title
                    : pay
                    ? '书源未返回购买结果，请核对账户，避免重复购买'
                    : '已执行书源操作',
              );
            }
          case 'login':
            await showBookSourceLoginSheet(
              context,
              library: library,
              source: source,
              reduceMotion: motion,
              onFeedback: (message, {error = false}) {
                if (mounted) {
                  showNovelFeedback(
                    context,
                    message,
                    haptic: error ? HapticCue.error : HapticCue.success,
                  );
                }
              },
            );
          case 'check':
            final result = await library.checkLogin(source);
            if (mounted) {
              showNovelFeedback(context, result.loggedIn ? '已登录' : '未检测到登录状态');
            }
          case 'edit':
            final edited = await editReaderBookSource(
              context,
              library,
              source,
              reduceMotion: motion,
            );
            if (mounted && edited != null) {
              showNovelFeedback(context, '已保存「${edited.name}」');
            }
          case 'disable':
            final ok = await confirmNovelAction(
              context,
              title: '禁用书源？',
              message: '「${source.name}」会停止参与搜索和更新。已缓存正文保留，可在书源管理中重新启用。',
              confirmLabel: '禁用书源',
              destructive: true,
              reduceMotion: motion,
            );
            if (!ok || !mounted) return;
            await library.setSourceEnabled(source.key, false);
            if (mounted) showNovelFeedback(context, '已禁用「${source.name}」');
        }
        if (mounted) _rebuildReader();
      } on Object catch (error) {
        if (mounted) {
          showNovelFeedback(
            context,
            error is FormatException ? error.message : '书源操作失败，请重试',
            haptic: HapticCue.error,
          );
        }
      }
    } finally {
      _sourceActionBusy = false;
    }
  }
}
