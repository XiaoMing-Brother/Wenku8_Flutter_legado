part of 'pages.dart';

/// 详情页信息区：书籍身份、简介、标签与底部主操作。
extension _DetailIdentity on _DetailPageState {
  Widget _identity(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final wide = constraints.maxWidth >= 650;
      final coverWidth = wide ? 150.0 : 118.0;
      final hasCover = novelCoverUrl(_coverNovel)?.isNotEmpty == true;
      final cover = Semantics(
        button: true,
        label: hasCover ? '查看小说封面，长按更换' : '更换封面',
        child: GestureDetector(
          key: const ValueKey('detail-view-cover'),
          onTap: hasCover ? _viewCover : _changeCover,
          onLongPress: _changeCover,
          child: NovelCover(
            _coverNovel,
            key: _detailCover,
            width: coverWidth,
            height: coverWidth * 1.4,
            heroTag: coverHeroTag,
            isDetailCover: true,
          ),
        ),
      );
      final metadata = _identityText(context, wide: wide);
      if (scale >= 1.45 && !wide) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [cover, const SizedBox(height: 22), metadata],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          cover,
          SizedBox(width: wide ? 28 : 20),
          Expanded(child: metadata),
        ],
      );
    },
  );

  Widget _identityText(BuildContext context, {required bool wide}) {
    final modern = UiSkinTokens.of(context).modern;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RevealFromTop(
          key: const ValueKey('detail-title-reveal'),
          axis: ArchiveRevealAxis.horizontal,
          animation: !isLoading && _entryIdentity?.title.trim().isEmpty == true
              ? _contentIntro
              : _intro,
          end: .46,
          child: AppText(
            _displayTitle,
            style: TextStyle(
              fontWeight: modern ? FontWeight.w500 : FontWeight.w800,
              fontSize: wide ? 28 : 24,
              height: 1.25,
              letterSpacing: modern ? -.3 : -.5,
            ),
          ),
        ),
        const SizedBox(height: 8),
        RevealFromTop(
          key: const ValueKey('detail-author-reveal'),
          axis: ArchiveRevealAxis.horizontal,
          animation: !isLoading && _entryIdentity?.author.trim().isEmpty == true
              ? _contentIntro
              : _intro,
          start: .09,
          end: .56,
          child: isLoading && _displayAuthor.trim().isEmpty
              ? const InlineSkeleton(
                  key: ValueKey('detail-author-skeleton'),
                  height: 20,
                  label: '正在加载作者信息',
                )
              : _displayAuthor.trim().isEmpty
              ? const SizedBox.shrink()
              : Semantics(
                  button: true,
                  label: '查看$_displayAuthor的作品',
                  child: JellyTapSurface(
                    key: const ValueKey('detail-author-works'),
                    onTap: () => pushNovelPage<void>(
                      context,
                      BookSearchPage(
                        repository: repository,
                        state: state,
                        initialQuery: _displayAuthor,
                        initialField: BookSearchField.author,
                        localOnly: isLocalBook(novel.id),
                      ),
                      reduceMotion: _reduceMotion,
                      explorationKey: (
                        'author',
                        _displayAuthor.trim(),
                        isLocalBook(novel.id),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: AppText(
                              _displayAuthor,
                              style: TextStyle(
                                fontSize: modern ? 14 : 15,
                                height: 1.4,
                                fontWeight: modern
                                    ? FontWeight.w400
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          const ArchiveIcon(
                            CupertinoIcons.chevron_right,
                            size: 12,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 6),
        RevealFromTop(
          key: const ValueKey('detail-source-reveal'),
          axis: ArchiveRevealAxis.horizontal,
          animation: _intro,
          start: .14,
          end: .6,
          child: _sourceLine(context),
        ),
        const SizedBox(height: 10),
        RevealFromTop(
          key: const ValueKey('detail-meta-reveal'),
          axis: ArchiveRevealAxis.horizontal,
          animation: _intro,
          start: .18,
          end: .64,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isLoading)
                const InlineSkeleton(
                  key: ValueKey('detail-meta-skeleton'),
                  label: '正在加载章节信息',
                )
              else
                _cacheReactive(
                  () => AppText(
                    loadError != null
                        ? '目录暂未载入'
                        : '${novel.isComplete ? '已完结' : '连载中'} · $_chapterCountLabel',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 13,
                      height: 1.55,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              ArchiveCode(ArchiveDesign.fileCode(novel.id), inverse: true),
            ],
          ),
        ),
        if (repository case final OfflineNovelRepository offline) ...[
          const SizedBox(height: 8),
          if (isLoading || (loadError == null && !isLocalBook(novel.id)))
            RevealFromTop(
              key: const ValueKey('detail-cache-reveal'),
              axis: ArchiveRevealAxis.horizontal,
              animation: _intro,
              start: .24,
              end: .72,
              child: isLoading
                  ? const InlineSkeleton(
                      key: ValueKey('detail-cache-skeleton'),
                      label: '正在加载缓存信息',
                    )
                  : OfflineBookStatus(
                      repository: offline,
                      novel: novel,
                      localDirectory: widget.fromCache,
                      reduceMotion: _reduceMotion,
                    ),
            ),
        ],
      ],
    );
  }

  String? get _updateStamp {
    final updated = novel.lastUpdate?.trim();
    if (updated != null && updated.isNotEmpty) return updated;
    if (repository case final OfflineNovelRepository offline) {
      if (isLocalBook(novel.id)) {
        final at = offline.local?.importedAt(novel.id) ?? 0;
        if (at > 0) {
          final date = DateTime.fromMillisecondsSinceEpoch(at);
          return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
        }
      }
    }
    return null;
  }

  String get _sourceName {
    final name = novel.source?.sourceName.trim() ?? '';
    if (name.isNotEmpty) return name;
    final offline = repository is OfflineNovelRepository
        ? repository as OfflineNovelRepository
        : null;
    return switch (bookshelfSource(novel.id, offline)) {
      '本地' => '本地导入',
      '缓存' => '已缓存',
      _ => '在线',
    };
  }

  String? get _latestChapter {
    if (novel.navigation?.entries.isNotEmpty != true) {
      final title = novel.chapters.lastOrNull?.title.trim();
      return title == null || title.isEmpty ? null : title;
    }
    final directory = novel.directory;
    if (directory.isEmpty) return null;
    final title = directory.last.title.trim();
    return title.isEmpty ? null : title;
  }

  Widget _sourceLine(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final modern = UiSkinTokens.of(context).modern;
    return Semantics(
      label: '当前书源：$_sourceName',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppText(
            '书源',
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              letterSpacing: .3,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: modern ? colors.surfaceContainerHigh : null,
                border: modern
                    ? null
                    : Border.all(
                        color: colors.outlineVariant.withValues(alpha: .7),
                        width: .7,
                      ),
                borderRadius: BorderRadius.circular(modern ? 8 : 3),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                child: AppText(
                  _sourceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    fontWeight: modern ? FontWeight.w500 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bookFacts(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final update = _updateStamp;
    final latest = _latestChapter;
    final facts = <(String, String)>[
      ('状态', novel.isComplete ? '已完结' : '连载中'),
      ('目录', _directoryCountLabel),
      if (novel.wordCount != null && novel.wordCount! > 0)
        ('字数', _formatWordCount(novel.wordCount!)),
      if (update != null) ('更新时间', update),
    ];
    return ArchiveRegistration(
      child: ContentPanel(
        key: const ValueKey('detail-book-facts'),
        padding: const EdgeInsets.all(14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = math.max(0.0, (constraints.maxWidth - 14) / 2);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 14,
                  runSpacing: 12,
                  children: [
                    for (final (label, value) in facts)
                      SizedBox(
                        width: width,
                        child: _fact(context, label, value),
                      ),
                  ],
                ),
                if (latest != null) ...[
                  const SizedBox(height: 12),
                  Divider(
                    height: 1,
                    thickness: .7,
                    color: colors.outlineVariant.withValues(alpha: .55),
                  ),
                  const SizedBox(height: 12),
                  _fact(context, '最新章节', latest, maxLines: 2),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _quickActions(BuildContext context) {
    final online = !isLocalBook(novel.id) && novel.source != null;
    final cacheable =
        repository is OfflineNovelRepository &&
        online &&
        novel.chapters.isNotEmpty;
    final actions = <Widget>[
      if (online)
        _quickAction(
          context,
          key: const ValueKey('detail-quick-source'),
          icon: CupertinoIcons.arrow_swap,
          label: '换源',
          onTap: _openSourceSwitch,
        ),
      _quickAction(
        context,
        key: const ValueKey('detail-quick-read-record'),
        icon: CupertinoIcons.time,
        label: '阅读记录',
        onTap: _openReadRecord,
      ),
      if (cacheable)
        _quickAction(
          context,
          key: const ValueKey('detail-quick-cache'),
          icon: CupertinoIcons.cloud_download,
          label: '缓存',
          onTap: _openCache,
        ),
    ];
    if (actions.length == 1) return actions.first;
    return Row(
      children: [
        for (var index = 0; index < actions.length; index++) ...[
          if (index > 0) const SizedBox(width: 10),
          Expanded(child: actions[index]),
        ],
      ],
    );
  }

  Widget _quickAction(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) => Semantics(
    button: true,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: ContentPanel(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ArchiveIcon(
            icon,
            size: 19,
            color: Theme.of(context).colorScheme.onSurface,
          ),
          const SizedBox(height: 6),
          AppText(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              height: 1.3,
              fontWeight: UiSkinTokens.of(context).modern
                  ? FontWeight.w500
                  : FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );

  String _formatWordCount(int value) {
    if (value >= 10000) {
      final text = (value / 10000)
          .toStringAsFixed(2)
          .replaceFirst(RegExp(r'0+$'), '')
          .replaceFirst(RegExp(r'\.$'), '');
      return '$text万字';
    }
    return '$value字';
  }

  Widget _fact(
    BuildContext context,
    String label,
    String value, {
    int maxLines = 1,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppText(
        label,
        style: TextStyle(
          fontSize: UiSkinTokens.of(context).modern ? 12 : 11,
          height: 1.3,
          letterSpacing: .3,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 3),
      AppText(
        value,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: UiSkinTokens.of(context).modern ? 14 : 13,
          height: 1.45,
          fontWeight: UiSkinTokens.of(context).modern
              ? FontWeight.w400
              : FontWeight.w600,
        ),
      ),
    ],
  );

  Widget _tags(BuildContext context) => Wrap(
    key: const ValueKey('detail-book-tags'),
    spacing: 7,
    runSpacing: 7,
    children: [
      for (final tag in novel.tags)
        JellyTapSurface(
          key: ValueKey('detail-tag-$tag'),
          onTap: () => pushNovelPage<void>(
            context,
            TagWorksPage(tag: tag, repository: repository, state: state),
            reduceMotion: state.reduceMotion,
            explorationKey: ('tag', tag),
          ),
          child: Semantics(
            button: true,
            label: '查看标签 $tag 的书籍',
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: UiSkinTokens.of(context).modern
                    ? Theme.of(context).colorScheme.surfaceContainerHigh
                    : null,
                border: UiSkinTokens.of(context).modern
                    ? null
                    : Border.all(
                        color: Theme.of(
                          context,
                        ).colorScheme.outlineVariant.withValues(alpha: .7),
                        width: .7,
                      ),
                borderRadius: BorderRadius.circular(
                  UiSkinTokens.of(context).modern ? 10 : 3,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                child: AppText(
                  tag,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.25,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _resumeInformation(BuildContext context) {
    final index = _resumeChapter!;
    final saved = state.positionFor(novel.id);
    final title = novel.readingTitleFor(
      index,
      paragraph: saved?.paragraphIndex ?? 0,
      offset: saved?.textOffset ?? 0,
    );
    final volume = novel.chapters[index].volumeTitle;
    final ink = Theme.of(context).colorScheme.onSurface;
    return ArchiveRegistration(
      child: ContentPanel(
        key: const ValueKey('detail-resume-information'),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(
              '读到 ${volume.isEmpty ? '' : '$volume · '}$title',
              style: UiSkinTokens.of(context).modern
                  ? ModernTypography.body
                  : const TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                    ),
            ),
            if (saved != null) ...[
              const SizedBox(height: 11),
              Row(
                children: [
                  Expanded(
                    child: LinearProgressIndicator(
                      value: saved.fraction.clamp(0.0, 1.0),
                      minHeight: 3,
                      color: ink,
                      backgroundColor: ink.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  AppText(
                    '本章 ${(saved.fraction * 100).floor()}%',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String get _synopsisText {
    final override = state.bookOverrides.overrideFor(novel.id);
    final extras = [
      if (override.tags.isNotEmpty) '标签：${override.tags.join(' · ')}',
    ];
    final direct = novel.summary.trim();
    if (direct.isNotEmpty) {
      return extras.isEmpty ? direct : '$direct\n\n${extras.join('\n')}';
    }
    final original = transitionNovel;
    if (original != null &&
        original.id == novel.id &&
        original.source?.sourceKey == novel.source?.sourceKey &&
        original.source?.bookUrl == novel.source?.bookUrl) {
      final fallback = original.summary.trim();
      if (fallback.isNotEmpty) {
        return extras.isEmpty ? fallback : '$fallback\n\n${extras.join('\n')}';
      }
    }
    return extras.isEmpty ? '暂无简介' : extras.join('\n');
  }

  Widget _synopsis(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const style = TextStyle(fontSize: 15, height: 1.8);
      final text = appText(context, _synopsisText);
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        maxLines: 3,
        ellipsis: '…',
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: constraints.maxWidth);
      final expandable = painter.didExceedMaxLines;
      painter.dispose();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ArchiveSection(title: '简介', code: 'LIBRARY / SYNOPSIS'),
          const SizedBox(height: 12),
          _remarkCard(context),
          const SizedBox(height: 14),
          AnimatedSize(
            duration: _reduceMotion ? Duration.zero : NovelMotion.enter,
            reverseDuration: _reduceMotion ? Duration.zero : NovelMotion.exit,
            alignment: Alignment.topLeft,
            curve: NovelMotion.ease,
            child: AppText(
              _synopsisText,
              key: const ValueKey('detail-synopsis-text'),
              maxLines: _summaryExpanded ? null : 3,
              overflow: _summaryExpanded
                  ? TextOverflow.visible
                  : TextOverflow.ellipsis,
              style: style,
            ),
          ),
          if (expandable)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: JellyTapSurface(
                key: const ValueKey('detail-synopsis-toggle'),
                onTap: () =>
                    _rebuild(() => _summaryExpanded = !_summaryExpanded),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppText(
                        _summaryExpanded ? '收起' : '展开全部',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: UiSkinTokens.of(context).modern
                              ? FontWeight.w500
                              : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 7),
                      AnimatedRotation(
                        turns: _summaryExpanded ? .5 : 0,
                        duration: _reduceMotion
                            ? Duration.zero
                            : NovelMotion.enter,
                        curve: NovelMotion.ease,
                        child: const ArchiveIcon(
                          CupertinoIcons.chevron_down,
                          size: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );

  /// 备注是可点的独立卡片，不再拼进简介正文。
  Widget _remarkCard(BuildContext context) {
    final remark =
        state.bookOverrides.overrideFor(novel.id).remark?.trim() ?? '';
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: remark.isEmpty ? '添加备注' : '编辑备注：$remark',
      excludeSemantics: true,
      child: ContentPanel(
        key: const ValueKey('detail-remark'),
        onTap: _editRemark,
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ArchiveIcon(
              CupertinoIcons.quote_bubble,
              size: 16,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    '备注',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.3,
                      letterSpacing: .3,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  AppText(
                    remark.isEmpty ? '写下这本书的阅读提醒' : remark,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: UiSkinTokens.of(context).modern
                        ? ModernTypography.body.copyWith(
                            color: remark.isEmpty
                                ? colors.onSurfaceVariant
                                : null,
                          )
                        : TextStyle(
                            fontSize: 14,
                            height: 1.5,
                            fontWeight: remark.isEmpty
                                ? FontWeight.w500
                                : FontWeight.w600,
                            color: remark.isEmpty
                                ? colors.onSurfaceVariant
                                : null,
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ArchiveIcon(
              CupertinoIcons.pencil,
              size: 13,
              color: colors.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editRemark() async {
    final current = state.bookOverrides.overrideFor(novel.id);
    final controller = TextEditingController(text: current.remark ?? '');
    final result = await showJellySheet<String>(
      context: context,
      reduceMotion: _reduceMotion,
      size: ArchiveSheetSize.medium,
      builder: (sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ArchiveSection(title: '备注', code: 'LIBRARY / REMARK'),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                children: [
                  _infoField('备注', controller, maxLines: 4, hint: '只在本机显示'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            GlassTextButton(
              fullWidth: true,
              key: const ValueKey('detail-remark-save'),
              onPressed: () => Navigator.pop(sheet, controller.text),
              child: const AppText('保存'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (result == null || !mounted) return;
    final trimmed = result.trim();
    try {
      await state.setBookOverride(
        novel.id,
        current.copyWith(remark: trimmed.isEmpty ? null : trimmed),
      );
      if (mounted) {
        showNovelFeedback(
          context,
          trimmed.isEmpty ? '已清除备注' : '备注已保存',
          haptic: HapticCue.success,
        );
      }
    } on FormatException catch (error) {
      if (mounted) {
        showNovelFeedback(context, error.message, haptic: HapticCue.error);
      }
    }
  }

  Widget _detailFailure(BuildContext context) => Column(
    children: [
      const Center(child: AppText('书籍详情加载失败')),
      if (loadError case final FormatException error)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: AppText(error.message, textAlign: TextAlign.center),
        ),
      Center(
        child: GlassTextButton(onPressed: onRetry, child: const AppText('重试')),
      ),
    ],
  );

  int? get _recordedChapter {
    if (novel.chapters.isEmpty || !state.hasRead(novel.id)) return null;
    final saved = state.positionFor(novel.id);
    if (saved != null) return state.chapterForPosition(novel, saved);
    final chapter = state.chapterFor(novel.id);
    return chapter >= 0 && chapter < novel.chapters.length ? chapter : null;
  }

  String get _primaryLabel => isLoading
      ? '正在加载目录'
      : loadError != null
      ? '重试加载详情'
      : novel.chapters.isEmpty
      ? '暂无可读章节'
      : _resumeChapter != null
      ? '继续阅读'
      : '开始阅读';

  bool get _shelfConflict =>
      !isLocalBook(novel.id) &&
      !state.contains(novel.id) &&
      _shelfCopies.isNotEmpty;

  String get _secondaryLabel => isLocalBook(novel.id)
      ? '配置书籍'
      : _shelfHintRemove
      ? '点击移出'
      : _shelfHintGroup
      ? '长按分类'
      : state.contains(novel.id)
      ? '移出书架'
      : '加入书架';

  ({bool stacked, double height, double extent}) _footerGeometry(
    BuildContext context,
  ) => glassActionDockGeometry(
    context,
    primary: _primaryLabel,
    secondary: _secondaryLabel,
    allowStack: false,
  );

  Widget _footerActions(BuildContext context) {
    final action = isLoading
        ? null
        : loadError != null
        ? onRetry
        : novel.chapters.isEmpty
        ? null
        : () => _openReader(context, _resumeChapter ?? 0);
    final theme = Theme.of(context);
    final primary = _footerAction(
      context,
      key: const ValueKey('detail-read-button'),
      icon: CupertinoIcons.play_fill,
      label: _primaryLabel,
      semanticLabel: _readLabel,
      loading: isLoading,
      onTap: action,
    );
    final secondary = _shelfConflict
        ? null
        : _footerAction(
            context,
            key: ValueKey(
              isLocalBook(novel.id)
                  ? 'local-book-config'
                  : 'detail-shelf-button',
            ),
            icon: isLocalBook(novel.id)
                ? CupertinoIcons.gear_alt
                : state.contains(novel.id)
                ? CupertinoIcons.bookmark_fill
                : CupertinoIcons.bookmark,
            label: _secondaryLabel,
            onTap: isLocalBook(novel.id)
                ? repository is OfflineNovelRepository &&
                          (repository as OfflineNovelRepository).local != null
                      ? _configureLocalBook
                      : null
                : _shelfChanging
                ? null
                : state.contains(novel.id)
                ? _removeBookFromShelf
                : _toggleShelf,
            tonal: true,
            onLongPress: isLocalBook(novel.id) ? null : _chooseShelfCategory,
          );
    final geometry = _footerGeometry(context);
    return Theme(
      key: const ValueKey('detail-action-dock'),
      data: theme,
      child: ControlMaterialScope.chrome(
        child: SizedBox(
          height: geometry.height,
          child: Row(
            children: [
              if (secondary != null) ...[
                Expanded(flex: 5, child: secondary),
                const SizedBox(width: DockLayout.actionGap),
                Expanded(flex: 7, child: primary),
              ] else
                Expanded(child: primary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _footerAction(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    VoidCallback? onLongPress,
    String? semanticLabel,
    bool loading = false,
    bool tonal = false,
  }) {
    final button = Semantics(
      button: true,
      label: semanticLabel ?? label,
      enabled: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: GlassPillButton(
        key: key,
        icon: icon,
        label: label,
        onPressed: onTap,
        loading: loading,
        tonal: tonal,
        floatingDock: true,
        height: DockLayout.heightOf(context),
        iconSize: DockLayout.iconSize,
        fontSize: UiSkinTokens.of(context).modern
            ? 15
            : DockLayout.labelFontSize,
      ),
    );
    if (onLongPress == null) return button;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: onLongPress,
      child: button,
    );
  }

  String get _readLabel {
    if (isLoading) return '正在加载目录';
    if (loadError != null) return '重试加载详情';
    if (novel.chapters.isEmpty) return '暂无可读章节';
    final action = _resumeChapter != null ? '继续阅读' : '开始阅读';
    final chapter = _resumeChapter ?? 0;
    final saved = state.positionFor(novel.id);
    final title = novel.readingTitleFor(
      chapter,
      paragraph: saved?.paragraphIndex ?? 0,
      offset: saved?.textOffset ?? 0,
    );
    final volume = novel.chapters[chapter].volumeTitle;
    return '$action · ${volume.isEmpty ? '' : '$volume · '}$title';
  }

  String get _chapterCountLabel {
    final unit = novel.navigation?.entries.isNotEmpty == true ? '项' : '章';
    final count = novel.navigation?.entries.isNotEmpty == true
        ? novel.directory.length
        : novel.chapters.length;
    return '$count $unit';
  }

  String get _directoryCountLabel {
    final volumes = novel.directoryVolumes
        .where((volume) => volume.title.isNotEmpty)
        .length;
    return '${volumes > 0 ? '$volumes 卷 · ' : ''}$_chapterCountLabel';
  }

  Widget _infoField(
    String label,
    TextEditingController controller, {
    String? hint,
    int maxLines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: controller,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 14),
      decoration: InputDecoration(
        isDense: true,
        labelText: label,
        hintText: hint,
        border: const OutlineInputBorder(),
      ),
    ),
  );
}
