part of 'pages.dart';

/// 详情页目录区：目录标题、分卷行、章节行与缓存状态。
extension _DetailDirectory on _DetailPageState {

  Widget _directoryMotion(Widget child) => LibraryReflowScope(
    controller: _directoryReflow,
    enabled: !_reduceMotion,
    generation: _directoryReflow.generation,
    active: _directoryReflow.active,
    child: LibraryReflowClip(controller: _directoryReflow, child: child),
  );

  Widget _directoryHeading(BuildContext context) => Row(
    children: [
      Expanded(
        child: ArchiveSection(
          title: '目录',
          code: 'LIBRARY / CONTENTS',
          subtitle: _directoryCountLabel,
        ),
      ),
      GlassTextButton(
        key: const ValueKey('detail-catalogue-order'),
        compact: true,
        selected: _catalogueReversed,
        onPressed:
            isLoading ||
                loadError != null ||
                novel.directory.length < 2 ||
                _catalogueOrderSaving
            ? null
            : _toggleCatalogueOrder,
        child: AppText(_catalogueReversed ? '倒序' : '正序'),
      ),
    ],
  );

  Widget _catalogueToggle(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ready = !isLoading && loadError == null && novel.chapters.isNotEmpty;
    final subtitle = isLoading
        ? '正在加载目录'
        : loadError != null
        ? '目录暂未载入'
        : novel.chapters.isEmpty
        ? '暂无可读章节'
        : _directoryCountLabel;
    return ArchiveRegistration(
      child: Semantics(
        button: true,
        enabled: ready,
        expanded: _catalogueExpanded,
        label: _catalogueExpanded ? '收起目录' : '查看目录',
        child: JellyTapSurface(
          key: const ValueKey('detail-catalogue-toggle'),
          onTap: ready
              ? () => _changeDirectory(
                  () => _catalogueExpanded = !_catalogueExpanded,
                )
              : null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: .65),
                width: .7,
              ),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              children: [
                ArchiveIcon(
                  CupertinoIcons.list_bullet,
                  size: 19,
                  color: colors.onSurface.withValues(alpha: ready ? 1 : .45),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        _catalogueExpanded ? '收起目录' : '查看目录',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface.withValues(
                            alpha: ready ? 1 : .45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      AppText(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: _catalogueExpanded ? .5 : 0,
                  duration: _reduceMotion ? Duration.zero : NovelMotion.enter,
                  curve: NovelMotion.ease,
                  child: ArchiveIcon(
                    CupertinoIcons.chevron_down,
                    size: 13,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cacheReactive(Widget Function() builder) {
    if (repository case final OfflineNovelRepository offline) {
      if (!isLocalBook(novel.id)) {
        return AnimatedBuilder(
          animation: offline.bookChanges(novel.id),
          builder: (context, _) => builder(),
        );
      }
    }
    return builder();
  }

  bool _isCached(int chapterId) =>
      repository is OfflineNovelRepository &&
      !isLocalBook(novel.id) &&
      (repository as OfflineNovelRepository).cache
              .book(novel.id)
              ?.chapterBytes
              .containsKey(chapterId) ==
          true;

  String? _cacheLabel(Set<int> chapters) {
    if (repository is! OfflineNovelRepository ||
        isLocalBook(novel.id) ||
        chapters.isEmpty) {
      return null;
    }
    final count = chapters.where(_isCached).length;
    return count == chapters.length
        ? '已缓存'
        : count > 0
        ? '已缓存 $count / ${chapters.length}'
        : '未缓存';
  }

  Widget _volumeRow(BuildContext context, NovelVolume volume) {
    final expanded = _expandedVolumes.contains(volume.key);
    final ids = novel.directory
        .skip(volume.start)
        .take(volume.length)
        .map((entry) => entry.target.chapterId)
        .toSet();
    return _cacheReactive(() {
      final cached = _cacheLabel(ids);
      return Semantics(
        expanded: expanded,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: ContentPanel(
            key: ValueKey('detail-volume-${volume.key}'),
            onTap: () => _changeDirectory(() {
              if (!_expandedVolumes.add(volume.key)) {
                _expandedVolumes.remove(volume.key);
              }
            }),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        volume.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 5),
                      AppText(
                        '${volume.length} ${novel.navigation?.entries.isNotEmpty == true ? '项' : '章'}${cached == null ? '' : ' · $cached'}',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (cached == '已缓存') ...[
                  const SizedBox(width: 12),
                  ArchiveIcon(
                    CupertinoIcons.check_mark,
                    key: ValueKey('detail-volume-cached-${volume.key}'),
                    size: 17,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ] else if (_canCacheVolume) ...[
                  const SizedBox(width: 4),
                  _volumeCacheButton(context, volume, ids),
                ],
                const SizedBox(width: 14),
                AnimatedRotation(
                  turns: expanded ? .25 : 0,
                  duration: _reduceMotion ? Duration.zero : NovelMotion.enter,
                  curve: NovelMotion.ease,
                  child: ArchiveIcon(
                    CupertinoIcons.chevron_right,
                    size: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  bool get _canCacheVolume =>
      repository is OfflineNovelRepository &&
      !isLocalBook(novel.id) &&
      novel.chapters.isNotEmpty;

  Widget _volumeCacheButton(
    BuildContext context,
    NovelVolume volume,
    Set<int> ids,
  ) {
    final offline = repository as OfflineNovelRepository;
    final active = offline.jobFor(novel.id)?.active == true;
    final label = active ? '停止缓存「${volume.title}」' : '缓存「${volume.title}」';
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: JellyTapSurface(
        key: ValueKey('detail-volume-cache-${volume.key}'),
        onTap: () {
          if (active) {
            offline.cancel(novel.id);
            showNovelFeedback(context, '已停止缓存');
            return;
          }
          offline.download(novel, chapterIds: ids);
          showNovelFeedback(context, '开始缓存「${volume.title}」');
        },
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: active
                ? const CupertinoActivityIndicator(radius: 8)
                : ArchiveIcon(
                    CupertinoIcons.cloud_download,
                    size: 18,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _chapterRow(BuildContext context, int index) {
    final entry = novel.directory[index];
    final current = _resumeDirectory == index;
    return _cacheReactive(
      () => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: ContentPanel(
          key: ValueKey('detail-directory-entry-$index'),
          onTap: () => _openReader(
            context,
            entry.chapter,
            target: novel.navigation?.entries.isNotEmpty == true
                ? entry.target
                : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 36,
                child: AppText(
                  (index + 1).toString().padLeft(2, '0'),
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      entry.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                    if (current) ...[
                      const SizedBox(height: 4),
                      AppText(
                        '上次阅读',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (_isCached(entry.target.chapterId)) ...[
                const SizedBox(width: 10),
                ArchiveIcon(
                  CupertinoIcons.check_mark,
                  key: ValueKey('detail-chapter-cached-$index'),
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ],
              const SizedBox(width: 12),
              const ArchiveIcon(CupertinoIcons.chevron_right, size: 13),
            ],
          ),
        ),
      ),
    );
  }
}
