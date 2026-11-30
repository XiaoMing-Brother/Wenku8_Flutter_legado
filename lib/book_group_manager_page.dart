import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_interactions.dart';
import 'app_ui.dart';
import 'book_categories.dart';
import 'feature_pages.dart';
import 'local_library_preferences.dart';

/// 分类的集中管理页：排序、重命名、隐藏与删除都收在这里。
Future<void> openBookGroupManager(
  BuildContext context, {
  required LocalLibraryPreferences organization,
  required bool reduceMotion,
  Iterable<int> bookIds = const [],
  Map<String, int> Function()? categoryCounts,
}) => pushNovelPage<void>(
  context,
  BookGroupManagerPage(
    organization: organization,
    reduceMotion: reduceMotion,
    bookIds: bookIds,
    categoryCounts: categoryCounts,
  ),
  reduceMotion: reduceMotion,
);

class BookGroupManagerPage extends StatefulWidget {
  const BookGroupManagerPage({
    super.key,
    required this.organization,
    this.reduceMotion = false,
    this.bookIds = const [],
    this.categoryCounts,
  });

  final LocalLibraryPreferences organization;
  final bool reduceMotion;
  final Iterable<int> bookIds;
  final Map<String, int> Function()? categoryCounts;

  @override
  State<BookGroupManagerPage> createState() => _BookGroupManagerPageState();
}

class _BookGroupManagerPageState extends State<BookGroupManagerPage> {
  LocalLibraryPreferences get _organization => widget.organization;

  Map<String, int> _counts() {
    final counts = <String, int>{};
    for (final id in widget.bookIds) {
      final group = _organization.groupOf(id);
      counts[group] = (counts[group] ?? 0) + 1;
    }
    return counts;
  }

  void _feedback(String message, {bool error = false}) {
    if (!mounted) return;
    showNovelFeedback(
      context,
      message,
      haptic: error ? HapticCue.error : null,
      reduceMotion: widget.reduceMotion,
    );
  }

  Future<void> _newGroup() async {
    await showJellySheet<void>(
      context: context,
      reduceMotion: widget.reduceMotion,
      heightFactor: .58,
      builder: (_) => BookCategoryNameSheet(organization: _organization),
    );
  }

  Future<void> _rename(String id) async {
    await showJellySheet<void>(
      context: context,
      reduceMotion: widget.reduceMotion,
      heightFactor: .58,
      builder: (_) =>
          BookCategoryNameSheet(organization: _organization, id: id),
    );
  }

  Future<void> _delete(String id, String name, int count) async {
    final confirmed = await confirmNovelAction(
      context,
      title: '删除分类？',
      message: count <= 0
          ? '「$name」将从本机分类中移除，不影响书籍本身。'
          : '「$name」中的 $count 本书会回到未分类，书籍本身和阅读进度保留。',
      confirmLabel: '删除分类',
      reduceMotion: widget.reduceMotion,
    );
    if (!confirmed || !mounted) return;
    await _guard(() => _organization.removeGroup(id), '已删除分类');
  }

  Future<void> _guard(Future<void> Function() action, String message) async {
    try {
      await action();
      _feedback(message);
    } catch (error) {
      _feedback(
        error is FormatException ? error.message : '分类保存失败，请重试',
        error: true,
      );
    }
  }

  Future<void> _reorder(int from, int to) async {
    final ids = [..._organization.orderedGroups];
    if (from < 0 || from >= ids.length) return;
    final moved = ids.removeAt(from);
    final target = (to > from ? to - 1 : to).clamp(0, ids.length);
    ids.insert(target, moved);
    await _guard(() => _organization.setGroupOrder(ids), '已调整分类顺序');
  }

  Future<void> _openActions(BuildContext anchor) async {
    final action = await showGlassMenu<String>(
      context: anchor,
      reduceMotion: widget.reduceMotion,
      builder: (menu) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassMenuItem(
            label: '新建分类',
            icon: CupertinoIcons.add,
            onPressed: () => Navigator.pop(menu, 'new'),
          ),
        ],
      ),
    );
    if (!mounted || action != 'new') return;
    await _newGroup();
  }

  Future<void> _openGroupMenu(
    BuildContext anchor,
    String id,
    String name,
    int count,
  ) async {
    final visible = _organization.isGroupVisible(id);
    final action = await showGlassMenu<String>(
      context: anchor,
      reduceMotion: widget.reduceMotion,
      builder: (menu) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassMenuItem(
            label: '重命名',
            icon: CupertinoIcons.pencil,
            onPressed: () => Navigator.pop(menu, 'rename'),
          ),
          GlassMenuItem(
            order: 1,
            label: visible ? '在分类中隐藏' : '在分类中显示',
            icon: CupertinoIcons.eye,
            onPressed: () => Navigator.pop(menu, 'visibility'),
          ),
          GlassMenuItem(
            order: 2,
            label: '删除分类',
            icon: CupertinoIcons.trash,
            onPressed: () => Navigator.pop(menu, 'delete'),
          ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'rename':
        await _rename(id);
      case 'visibility':
        await _guard(
          () => _organization.setGroupVisible(id, !visible),
          visible ? '已隐藏分类' : '已显示分类',
        );
      case 'delete':
        await _delete(id, name, count);
    }
  }

  @override
  Widget build(BuildContext context) => ArchiveFeaturePage(
    title: '分类管理',
    code: 'LIBRARY / CATEGORIES',
    actions: [
      GlassMenuAnchor(
        child: Builder(
          builder: (anchor) => GlassIconButton(
            key: const ValueKey('group-manager-actions'),
            icon: CupertinoIcons.ellipsis,
            label: '分类操作',
            onPressed: () => _openActions(anchor),
          ),
        ),
      ),
    ],
    child: AnimatedBuilder(
      animation: _organization,
      builder: (context, _) {
        final counts = _counts();
        final builtin = widget.categoryCounts?.call() ?? const <String, int>{};
        final groups = _organization.allGroups.entries.toList();
        final total =
            builtin[LocalLibraryPreferences.all] ?? widget.bookIds.length;
        return Padding(
          padding: featurePadding(context).copyWith(bottom: 0),
          child: CustomScrollView(
            key: const ValueKey('group-manager-list'),
            slivers: [
              SliverList.list(
                children: [
                  const ArchiveSection(
                    title: '内置分类',
                    code: 'LIBRARY / BUILTIN',
                    subtitle: '内置分类固定显示，不参与排序。',
                  ),
                  const SizedBox(height: 12),
                  for (final entry
                      in LocalLibraryPreferences.builtinCategories.entries)
                    _builtinRow(
                      context,
                      entry.value,
                      builtin[entry.key] ??
                          (entry.key == LocalLibraryPreferences.unfiled
                              ? counts[LocalLibraryPreferences.unfiled] ?? 0
                              : entry.key == LocalLibraryPreferences.all
                              ? total
                              : 0),
                    ),
                  const SizedBox(height: 8),
                  ArchiveSection(
                    title: '自定义分类',
                    code: 'LIBRARY / CUSTOM',
                    subtitle: groups.isEmpty
                        ? '还没有自定义分类。'
                        : '长按拖动可调整顺序，点按可重命名。',
                  ),
                  const SizedBox(height: 12),
                ],
              ),
              if (groups.isEmpty)
                SliverToBoxAdapter(
                  child: ContentNotice(
                    icon: CupertinoIcons.folder,
                    title: '还没有自定义分类',
                    message: '新建分类后，可以把书架或本地书按分类整理。',
                    secondaryAction: GlassTextButton(
                      compact: true,
                      onPressed: _newGroup,
                      child: const AppText('新建分类'),
                    ),
                  ),
                )
              else
                SliverReorderableList(
                  itemCount: groups.length,
                  onReorder: _reorder,
                  proxyDecorator: (child, _, _) => Material(
                    color: Theme.of(context).colorScheme.surface,
                    child: child,
                  ),
                  itemBuilder: (context, index) {
                    final entry = groups[index];
                    return _groupRow(
                      context,
                      index,
                      entry.key,
                      entry.value,
                      counts[entry.key] ?? 0,
                    );
                  },
                ),
              SliverPadding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.paddingOf(context).bottom + 32,
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  Widget _builtinRow(BuildContext context, String name, int count) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      child: ContentPanel(
        child: Row(
          children: [
            const SizedBox(width: 44),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 5),
                  AppText(
                    '$count 本',
                    style: TextStyle(fontSize: 12, height: 1.4, color: muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _groupRow(
    BuildContext context,
    int index,
    String id,
    String name,
    int count,
  ) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final visible = _organization.isGroupVisible(id);
    return Container(
      key: ValueKey('group-row-$id'),
      margin: const EdgeInsets.only(bottom: 14),
      child: ContentPanel(
        onTap: () => _rename(id),
        child: Row(
          children: [
            ArchiveReorderHandle(index: index, label: '拖动调整$name的顺序'),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 5),
                  AppText(
                    visible ? '$count 本' : '$count 本 · 已在分类中隐藏',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, height: 1.4, color: muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            GlassMenuAnchor(
              child: Builder(
                builder: (anchor) => CompactRowMenuButton(
                  label: '$name 分类操作',
                  onPressed: () => _openGroupMenu(anchor, id, name, count),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
