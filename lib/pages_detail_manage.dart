part of 'pages.dart';

/// 详情页管理动作：变量编辑、置顶、标记已读、改封面、缓存与换源。
extension _DetailManage on _DetailPageState {
  BookSource? _bookSourceFor(String key) {
    for (final source in _bookSources?.sources ?? const <BookSource>[]) {
      if (source.key == key) return source;
    }
    return null;
  }

  /// 变量读写需要原生书源引擎在位；引擎缺失时先给出提示，不去等通道超时。
  Future<bool> _ensureSourceEngine() async {
    final library = _bookSources;
    if (library == null) return true;
    try {
      await library.prepare();
    } on Object {
      // 读取失败时引擎仍可能在位，交给下面的可用性判断。
    }
    if (!mounted) return false;
    if (library.engineAvailable) return true;
    showNovelFeedback(context, '书源引擎暂不可用，稍后再试', haptic: HapticCue.error);
    return false;
  }

  /// 书源级变量：与规则里 `source.getVariable()/putVariable()` 共用存储。
  Future<void> _editSourceVariable() async {
    final reference = novel.source;
    if (reference == null) return;
    final key = reference.sourceKey;
    if (!await _ensureSourceEngine()) return;
    if (!mounted) return;
    const transport = BookSourceTransport();
    String current;
    try {
      current = await transport.sourceVariable(key);
    } on BookSourceEngineUnavailable {
      if (mounted) {
        showNovelFeedback(context, '当前平台不支持书源变量', haptic: HapticCue.error);
      }
      return;
    } on Object {
      if (mounted) {
        showNovelFeedback(context, '书源变量读取失败，请稍后重试', haptic: HapticCue.error);
      }
      return;
    }
    if (!mounted) return;
    final comment = _bookSourceFor(key)?.variableComment ?? '';
    final value = await _editVariableSheet(
      title: '设置书源变量',
      code: 'SOURCE / VARIABLE',
      help: comment.isEmpty
          ? '变量在规则 js 中通过 source.getVariable() 读取、source.putVariable() 写入。'
          : comment,
      value: current,
    );
    if (value == null || !mounted) return;
    try {
      await transport.setSourceVariable(key, value.trim());
      if (mounted) {
        showNovelFeedback(context, '书源变量已保存，下次请求生效', haptic: HapticCue.success);
      }
    } on Object {
      if (mounted) {
        showNovelFeedback(context, '书源变量保存失败，请稍后重试', haptic: HapticCue.error);
      }
    }
  }

  /// 书籍级变量：对应 Legado 的 `book.getVariable("custom")`。
  Future<void> _editBookVariable() async {
    final reference = novel.source;
    if (reference == null) return;
    final key = reference.sourceKey;
    final bookUrl = reference.bookUrl.trim();
    if (bookUrl.isEmpty) return;
    if (!await _ensureSourceEngine()) return;
    if (!mounted) return;
    const transport = BookSourceTransport();
    String current;
    try {
      current = await transport.bookVariable(sourceKey: key, bookUrl: bookUrl);
    } on BookSourceEngineUnavailable {
      if (mounted) {
        showNovelFeedback(context, '当前平台不支持书籍变量', haptic: HapticCue.error);
      }
      return;
    } on Object {
      if (mounted) {
        showNovelFeedback(context, '书籍变量读取失败，请稍后重试', haptic: HapticCue.error);
      }
      return;
    }
    if (!mounted) return;
    final comment = _bookSourceFor(key)?.variableComment ?? '';
    final value = await _editVariableSheet(
      title: '设置书籍变量',
      code: 'SOURCE / BOOK VARIABLE',
      help: comment.isEmpty
          ? '书籍变量在规则 js 中通过 book.getVariable("custom") 读取、book.putVariable() 写入。'
          : comment,
      value: current,
    );
    if (value == null || !mounted) return;
    try {
      await transport.setBookVariable(
        sourceKey: key,
        bookUrl: bookUrl,
        value: value.trim(),
      );
      if (mounted) {
        showNovelFeedback(context, '书籍变量已保存，下次请求生效', haptic: HapticCue.success);
      }
    } on Object {
      if (mounted) {
        showNovelFeedback(context, '书籍变量保存失败，请稍后重试', haptic: HapticCue.error);
      }
    }
  }

  Future<String?> _editVariableSheet({
    required String title,
    required String code,
    required String help,
    required String value,
  }) async {
    final controller = TextEditingController(text: value);
    final result = await showJellySheet<String>(
      context: context,
      reduceMotion: _reduceMotion,
      size: ArchiveSheetSize.medium,
      builder: (sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ArchiveSection(title: title, code: code),
            const SizedBox(height: 8),
            AppText(
              help,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              // The caret blink and IME composing updates repaint only this
              // field, not the panel's glass pass behind it.
              child: RepaintBoundary(
                child: TextField(
                  key: const ValueKey('detail-variable-field'),
                  controller: controller,
                  maxLines: null,
                  expands: true,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  textAlignVertical: TextAlignVertical.top,
                  style: const TextStyle(fontSize: 14, height: 1.5),
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: '{"key": "value"}',
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            GlassTextButton(
              fullWidth: true,
              key: const ValueKey('detail-variable-save'),
              onPressed: () => Navigator.pop(sheet, controller.text),
              child: const AppText('保存'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _togglePinned() async {
    final current = state.bookOverrides.overrideFor(novel.id);
    try {
      await state.setBookOverride(
        novel.id,
        current.copyWith(pinned: !current.pinned),
      );
      if (mounted) {
        showNovelFeedback(
          context,
          current.pinned ? '已取消置顶' : '已置顶到书架顶部',
          haptic: HapticCue.success,
        );
      }
    } catch (_) {
      if (mounted) {
        showNovelFeedback(context, '置顶保存失败，请重试', haptic: HapticCue.error);
      }
    }
  }

  /// 手动标记已读 / 未读，或恢复按进度自动判断。
  Future<void> _markReadState() async {
    final current = widget.state.bookOverrides.overrideFor(widget.novel.id);
    final action = await showGlassMenu<String>(
      context: context,
      reduceMotion: MediaQuery.disableAnimationsOf(context),
      builder: (menu) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassMenuItem(
            label: '按进度自动',
            selected: current.readState == null,
            icon: CupertinoIcons.arrow_uturn_left,
            onPressed: () => Navigator.pop(menu, 'auto'),
          ),
          GlassMenuItem(
            order: 1,
            label: '标记为已读',
            selected: current.readState == 'read',
            icon: CupertinoIcons.checkmark_circle,
            onPressed: () => Navigator.pop(menu, 'read'),
          ),
          GlassMenuItem(
            order: 2,
            label: '标记为未读',
            selected: current.readState == 'unread',
            icon: CupertinoIcons.circle,
            onPressed: () => Navigator.pop(menu, 'unread'),
          ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    final next = current.copyWith(readState: action == 'auto' ? null : action);
    try {
      await widget.state.setBookOverride(widget.novel.id, next);
      if (!mounted) return;
      showNovelFeedback(context, switch (action) {
        'auto' => '已恢复按进度判断',
        'read' => '已标记为已读',
        _ => '已标记为未读',
      });
    } on FormatException catch (error) {
      if (mounted) showNovelFeedback(context, error.message);
    }
  }

  /// 编辑书名、作者、简介、备注与自定义标签；只改显示，不动书源原始数据。
  Future<void> _editBookInfo() async {
    final override = widget.state.bookOverrides.overrideFor(widget.novel.id);
    final title = TextEditingController(text: override.title ?? '');
    final author = TextEditingController(text: override.author ?? '');
    final summary = TextEditingController(text: override.summary ?? '');
    final remark = TextEditingController(text: override.remark ?? '');
    final tags = TextEditingController(text: override.tags.join('、'));
    final bookUrl = TextEditingController(text: override.bookUrl ?? '');
    final result = await showJellySheet<BookOverride>(
      context: context,
      reduceMotion: MediaQuery.disableAnimationsOf(context),
      size: ArchiveSheetSize.large,
      builder: (sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ArchiveSection(title: '编辑书籍信息', code: 'LIBRARY / BOOK INFO'),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                children: [
                  _infoField('书名', title, hint: widget.novel.title),
                  _infoField('作者', author, hint: widget.novel.author),
                  _infoField('简介', summary, maxLines: 4),
                  _infoField('备注', remark, maxLines: 3),
                  _infoField('标签', tags, hint: '用顿号或逗号分隔，最多 20 个'),
                  _infoField('正文地址', bookUrl, hint: '留空沿用书源地址，仅影响之后重取目录'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            GlassTextButton(
              fullWidth: true,
              key: const ValueKey('detail-info-save'),
              onPressed: () => Navigator.pop(
                sheet,
                BookOverride(
                  title: title.text,
                  author: author.text,
                  summary: summary.text,
                  remark: remark.text,
                  tags: [
                    for (final tag in tags.text.split(RegExp(r'[、,，;；]')))
                      if (tag.trim().isNotEmpty) tag.trim(),
                  ],
                  readState: override.readState,
                  bookUrl: bookUrl.text,
                ),
              ),
              child: const AppText('保存'),
            ),
          ],
        ),
      ),
    );
    for (final controller in [title, author, summary, remark, tags, bookUrl]) {
      controller.dispose();
    }
    if (result == null || !mounted) return;
    try {
      await widget.state.setBookOverride(widget.novel.id, result);
      if (mounted) {
        showNovelFeedback(context, result.isEmpty ? '已恢复书源信息' : '书籍信息已更新');
      }
    } on FormatException catch (error) {
      if (mounted) showNovelFeedback(context, error.message);
    }
  }

  Future<void> _chooseCategory() async {
    final group = await chooseBookCategory(
      context,
      state.organization,
      bookId: novel.id,
      reduceMotion: _reduceMotion,
    );
    if (!mounted || group == null) return;
    try {
      await state.organization.assign(novel.id, group);
      if (mounted) {
        showNovelFeedback(
          context,
          '已移至${state.organization.nameOf(group)}',
          reduceMotion: _reduceMotion,
        );
      }
    } catch (_) {
      if (mounted) {
        showNovelFeedback(
          context,
          '分类保存失败，请重试',
          haptic: HapticCue.error,
          reduceMotion: _reduceMotion,
        );
      }
    }
  }

  Future<void> _changeCover() async {
    final book = novel;
    final offline = repository is OfflineNovelRepository
        ? repository as OfflineNovelRepository
        : null;
    final store = PersonalCovers.shared;
    final choice = await showJellySheet<String>(
      context: context,
      reduceMotion: _reduceMotion,
      size: ArchiveSheetSize.large,
      builder: (_) => ChangeCoverSheet(
        book: book,
        library: _bookSources,
        offline: offline?.offline ?? false,
        reduceMotion: _reduceMotion,
      ),
    );
    if (!mounted || choice == null) return;
    try {
      final local = isLocalBook(book.id) ? offline?.local : null;
      if (local != null && choice != PersonalCovers.defaultCover) {
        final updated = choice == PersonalCovers.original
            ? await local.restoreCover(book.id)
            : await local.setCover(book.id, (await store.file(choice)).path);
        await store.select(book.id, null);
        await state.setShelfMembership(
          book.id,
          state.contains(book.id),
          novel: updated,
        );
        await store.releaseUnused(choice);
      } else {
        final restore =
            choice == PersonalCovers.original &&
            book.source?.customCoverUrl.isNotEmpty != true;
        await store.select(book.id, restore ? null : choice);
      }
      if (mounted) {
        _rebuild(() => _coverNovel = novel);
        showNovelFeedback(context, '封面已更新');
      }
    } on Object {
      if (mounted) showNovelFeedback(context, '封面保存失败，请重试');
    }
  }

  Future<void> _refreshDetail() async {
    if (_refreshing || _sourceSwitching || isLoading || loadError != null) {
      return;
    }
    final offline = repository is OfflineNovelRepository
        ? repository as OfflineNovelRepository
        : null;
    if (offline?.offline == true) {
      showNovelFeedback(context, '当前无网络连接，无法刷新书籍详情', haptic: HapticCue.error);
      return;
    }
    _rebuild(() => _refreshing = true);
    try {
      final detail = await repository.detail(novel);
      final chapters = await repository.chapters(novel.id);
      final loaded = detail.withChapters(chapters);
      if (!mounted) return;
      _rebuild(() {
        _switchedNovel = loaded;
        _directoryBook = null;
      });
      try {
        await state.rememberNovel(loaded);
      } on Object {
        // 刷新到的内容仍可阅读，元数据写入失败留待下次加载重试。
      }
      if (mounted) {
        showNovelFeedback(context, '书籍详情已刷新', haptic: HapticCue.success);
      }
    } on Object {
      if (mounted) {
        showNovelFeedback(context, '刷新失败，请稍后重试', haptic: HapticCue.error);
      }
    } finally {
      if (mounted) _rebuild(() => _refreshing = false);
    }
  }

  Future<void> _clearCache() async {
    if (repository is! OfflineNovelRepository) return;
    final offline = repository as OfflineNovelRepository;
    final saved = offline.cache.book(novel.id);
    final caching = offline.jobFor(novel.id)?.active == true;
    if (saved == null && !caching) {
      showNovelFeedback(context, '「${novel.title}」暂无离线缓存');
      return;
    }
    final size = saved == null || saved.bytes <= 0
        ? ''
        : '（${formatCacheBytes(saved.bytes)}）';
    final confirmed = await confirmNovelAction(
      context,
      title: '删除离线缓存？',
      message:
          '「${novel.title}」的离线正文、插图与目录缓存$size会从本机移除，书架、阅读进度和书签保留，也不需要重新导入书籍。正在进行的缓存会同时停止。',
      destructive: true,
      confirmLabel: '删除离线缓存',
      reduceMotion: _reduceMotion,
    );
    if (!confirmed || !mounted) return;
    try {
      await offline.removeCachedBook(novel.id);
      if (mounted) {
        showNovelFeedback(
          context,
          '已清除「${novel.title}」的离线缓存',
          haptic: HapticCue.success,
        );
      }
    } on Object {
      if (mounted) {
        showNovelFeedback(context, '缓存操作失败，请重试', haptic: HapticCue.error);
      }
    }
  }

  Future<void> _copyBookLink(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) {
      showNovelFeedback(context, '书籍链接已复制', haptic: HapticCue.success);
    }
  }

  Future<void> _openCache() async {
    if (_cacheOpen || repository is! OfflineNovelRepository) return;
    _cacheOpen = true;
    try {
      await showJellySheet<void>(
        context: context,
        reduceMotion: _reduceMotion,
        size: ArchiveSheetSize.large,
        builder: (_) => OfflineVolumeCacheSheet(
          repository: repository as OfflineNovelRepository,
          novel: novel,
        ),
      );
    } finally {
      _cacheOpen = false;
    }
  }

  Future<void> _openSourceSwitch() async {
    if (_sourceSwitching || _sourcePickerOpen) return;
    if (isLoading) {
      showNovelFeedback(context, '目录还在加载，稍后再换源');
      return;
    }
    final current = novel;
    final sources = _bookSources;
    if (sources == null) {
      showNovelFeedback(context, '当前版本未启用书源，无法换源', haptic: HapticCue.error);
      return;
    }
    if (repository is OfflineNovelRepository &&
        (repository as OfflineNovelRepository).offline) {
      showNovelFeedback(context, '当前无网络连接，无法换源', haptic: HapticCue.error);
      return;
    }
    Novel? candidate;
    _sourcePickerOpen = true;
    try {
      await sources.prepare();
      if (!mounted) return;
      if (!sources.engineAvailable) {
        showNovelFeedback(context, '书源引擎暂不可用，请稍后重试', haptic: HapticCue.error);
        return;
      }
      candidate = await showJellySheet<Novel>(
        context: context,
        reduceMotion: _reduceMotion,
        size: ArchiveSheetSize.large,
        builder: (_) => SourceSwitchSheet(
          novel: current,
          repository: repository,
          library: sources,
        ),
      );
    } on Object catch (error) {
      if (mounted) {
        showNovelFeedback(
          context,
          error is FormatException ? error.message : '书源列表暂时无法打开，请稍后重试',
          haptic: HapticCue.error,
        );
      }
      return;
    } finally {
      _sourcePickerOpen = false;
    }
    if (!mounted || candidate == null) return;
    final chosen = candidate;
    _rebuild(() => _sourceSwitching = true);
    try {
      final switched = repository is OfflineNovelRepository
          ? await (repository as OfflineNovelRepository).switchSource(
              current,
              chosen,
            )
          : await sources.switchSource(current, chosen);
      if (mounted) await _applySourceSwitch(current, switched);
    } on Object catch (error) {
      if (mounted) {
        showNovelFeedback(
          context,
          error is FormatException ? error.message : '换源失败，请稍后重试',
          haptic: HapticCue.error,
        );
      }
    } finally {
      if (mounted) _rebuild(() => _sourceSwitching = false);
    }
  }

  Future<void> _applySourceSwitch(Novel previous, Novel switched) async {
    await state.applySourceSwitch(previous, switched);
    if (!mounted) return;
    _rebuild(() {
      _switchedNovel = switched;
      _coverNovel = switched;
      _expandedVolumes.clear();
      _directoryVolumeKeys.clear();
      _directoryBook = null;
      _directoryCacheKey = null;
      _summaryExpanded = false;
      _catalogueExpanded = false;
      _resumeChapter = null;
      _resumeDirectory = null;
    });
    widget.onSourceSwitched?.call(switched);
    if (mounted) {
      showNovelFeedback(
        context,
        '已切换到「${switched.source?.sourceName ?? '新书源'}」',
        haptic: HapticCue.success,
      );
    }
  }

  Future<void> _openReader(
    BuildContext context,
    int chapter, {
    BookReadingTarget? target,
  }) async {
    if (target != null && widget.onReadTarget != null) {
      widget.onReadTarget!(target);
      return;
    }
    if (widget.onRead case final read?) {
      read(chapter);
      return;
    }
    if (_readerOpening || !mounted || !context.mounted) return;
    _readerOpening = true;
    GlyphFlightSource? flight;
    try {
      if (!state.effectiveReduceMotion &&
          !MediaQuery.disableAnimationsOf(context) &&
          state.readerPreferencesFor(novel.id).glyphFlight &&
          _detailSurface.currentContext?.size == MediaQuery.sizeOf(context)) {
        flight = GlyphFlightSource.capture(_detailSurface, _detailCover);
      }
      await pushNovelPage<void>(
        context,
        ReaderPage(
          entryFlight: flight,
          novel: novel,
          state: state,
          repository: repository,
          initialChapter: chapter,
          promptAddToShelfOnExit: widget.promptAddToShelfOnExit,
          initialPosition: target == null
              ? null
              : _bookTargetPosition(novel, target),
          onSourceSwitched: (book) {
            if (!mounted) return;
            _rebuild(() {
              _switchedNovel = book;
              _coverNovel = book;
              _expandedVolumes.clear();
              _directoryVolumeKeys.clear();
              _directoryBook = null;
              _directoryCacheKey = null;
              _summaryExpanded = false;
              _catalogueExpanded = false;
              _resumeChapter = null;
              _resumeDirectory = null;
            });
            widget.onSourceSwitched?.call(book);
          },
        ),
        reduceMotion: state.reduceMotion || flight != null,
      );
    } finally {
      flight?.image.dispose();
      _readerOpening = false;
      // Reader exit persists its final anchor without broadcasting scroll
      // changes. Refresh the label and directory marker once, without replay.
      if (mounted) _rebuild(() {});
    }
  }
}
