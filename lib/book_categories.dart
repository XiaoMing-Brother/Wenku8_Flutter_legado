import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'app_interactions.dart';
import 'app_ui.dart';
import 'book_group_manager_page.dart';
import 'feature_pages.dart' show confirmNovelAction;
import 'local_library_preferences.dart';
import 'catalog.dart';

/// Shelf and local library use one category vocabulary and assignment store.
Future<void> showBookCategories(
  BuildContext context,
  LocalLibraryPreferences organization, {
  bool shelf = false,
  Map<String, String>? categoryOptions,
  String? selectedCategory,
  bool reduceMotion = false,
  Iterable<Novel> books = const [],
  Iterable<int> bookIds = const [],
  int unknownAuthorCount = 0,
  Map<String, int> Function()? categoryCounts,
}) async {
  final selected =
      selectedCategory ??
      (shelf ? organization.shelfSelected : organization.selected);
  final result = await showJellySheet<String>(
    context: context,
    reduceMotion: reduceMotion,
    heightFactor: .72,
    builder: (sheet) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const ArchiveSection(title: '书籍分类', code: 'LIBRARY / CATEGORIES'),
          const SizedBox(height: 16),
          for (final entry
              in (categoryOptions ?? organization.enabledCategories).entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: GlassTextButton(
                      selected: entry.key == selected,
                      onPressed: () => Navigator.pop(sheet, entry.key),
                      child: AppText(entry.value),
                    ),
                  ),
                  if (!entry.key.startsWith('_')) ...[
                    const SizedBox(width: 8),
                    GlassIconButton(
                      icon: CupertinoIcons.pencil,
                      label: '重命名 ${entry.value}',
                      onPressed: () =>
                          Navigator.pop(sheet, 'rename:${entry.key}'),
                    ),
                    const SizedBox(width: 8),
                    GlassIconButton(
                      icon: CupertinoIcons.trash,
                      label: '删除分类 ${entry.value}',
                      onPressed: () =>
                          Navigator.pop(sheet, 'delete:${entry.key}'),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 12),
          GlassTextButton(
            key: const ValueKey('category-by-author'),
            onPressed: () => Navigator.pop(sheet, '_authors'),
            child: const AppText('按作者分类'),
          ),
          const SizedBox(height: 12),
          GlassTextButton(
            key: const ValueKey('category-manage'),
            onPressed: () => Navigator.pop(sheet, '_manage'),
            child: const AppText('管理分类'),
          ),
          const SizedBox(height: 12),
          GlassPillButton(
            icon: CupertinoIcons.plus,
            label: '新建分类',
            onPressed: () => Navigator.pop(sheet, '_new'),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted || result == null) return;
  try {
    if (result == '_manage') {
      await openBookGroupManager(
        context,
        organization: organization,
        reduceMotion: reduceMotion,
        bookIds: bookIds.isNotEmpty
            ? bookIds
            : [for (final book in books) book.id],
        categoryCounts: categoryCounts,
      );
    } else if (result == '_authors') {
      final counts = <String, int>{};
      for (final book in books) {
        final author = LocalLibraryPreferences.authorName(book.author);
        counts[author] = (counts[author] ?? 0) + 1;
      }
      if (unknownAuthorCount > 0) {
        counts['未知作者'] = (counts['未知作者'] ?? 0) + unknownAuthorCount;
      }
      final authors = counts.keys.toList()..sort();
      final category = await showJellySheet<String>(
        context: context,
        reduceMotion: reduceMotion,
        heightFactor: .72,
        builder: (sheet) => ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            const ArchiveSection(title: '按作者分类', code: 'LIBRARY / AUTHORS'),
            const SizedBox(height: 16),
            if (authors.isEmpty)
              const SizedBox(
                height: 180,
                child: ContentNotice(
                  icon: CupertinoIcons.person,
                  title: '暂无作者信息',
                  message: '书籍导入并识别作者后，会显示在这里。',
                ),
              ),
            for (final author in authors)
              GlassTextButton(
                key: ValueKey('category-author-$author'),
                selected:
                    selected == LocalLibraryPreferences.authorCategory(author),
                onPressed: () => Navigator.pop(
                  sheet,
                  LocalLibraryPreferences.authorCategory(author),
                ),
                child: Row(
                  children: [
                    Expanded(child: AppText(author)),
                    const SizedBox(width: 12),
                    AppText(
                      '${counts[author]} 本',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
      if (category != null) {
        if (shelf) {
          await organization.select(category, shelf: true);
        } else {
          await organization.selectLocalCategory(category);
        }
      }
    } else if (result == '_new' || result.startsWith('rename:')) {
      await showJellySheet<void>(
        context: context,
        reduceMotion: reduceMotion,
        heightFactor: .58,
        builder: (_) => BookCategoryNameSheet(
          organization: organization,
          id: result == '_new' ? null : result.substring(7),
        ),
      );
    } else if (result.startsWith('delete:')) {
      final id = result.substring(7);
      final name = organization.groups[id] ?? '这个分类';
      if (await confirmNovelAction(
        context,
        title: '删除分类？',
        message: '「$name」中的书籍会回到未分类，原书与阅读记录保留。',
        confirmLabel: '删除分类',
        reduceMotion: reduceMotion,
      )) {
        await organization.removeGroup(id);
      }
    } else {
      if (shelf) {
        await organization.select(result, shelf: true);
      } else {
        await organization.selectLocalCategory(result);
      }
    }
  } catch (e) {
    if (context.mounted) {
      showNovelFeedback(
        context,
        e is FormatException ? e.message : '分类保存失败，请重试',
      );
    }
  }
}

Future<String?> chooseBookCategory(
  BuildContext context,
  LocalLibraryPreferences organization, {
  int? bookId,
  Iterable<int>? bookIds,
  bool reduceMotion = false,
}) async {
  final ids = bookIds?.toSet() ?? {?bookId};
  final current = ids.map(organization.groupOf).toSet();
  final result = await showJellySheet<String>(
    context: context,
    reduceMotion: reduceMotion,
    heightFactor: .6,
    builder: (sheet) => ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      children: [
        const ArchiveSection(title: '移至分类', code: 'LIBRARY / ORGANIZE'),
        const SizedBox(height: 16),
        for (final entry in {
          LocalLibraryPreferences.unfiled: '未分类',
          ...organization.groups,
          // 当前书籍所在分类被隐藏时仍显示，避免用户看不到归属。
          if (current.length == 1 &&
              current.single != LocalLibraryPreferences.unfiled &&
              !organization.groups.containsKey(current.single))
            current.single: organization.nameOf(current.single),
        }.entries)
          GlassTextButton(
            selected: current.length == 1 && current.single == entry.key,
            onPressed: () => Navigator.pop(sheet, entry.key),
            child: AppText(entry.value),
          ),
        const SizedBox(height: 12),
        GlassPillButton(
          icon: CupertinoIcons.plus,
          label: '新建分类',
          onPressed: () => Navigator.pop(sheet, '_new'),
        ),
      ],
    ),
  );
  if (result != '_new' || !context.mounted) return result;
  await showJellySheet<void>(
    context: context,
    reduceMotion: reduceMotion,
    heightFactor: .58,
    builder: (_) => BookCategoryNameSheet(organization: organization),
  );
  if (!context.mounted) return null;
  return chooseBookCategory(
    context,
    organization,
    bookIds: ids,
    reduceMotion: reduceMotion,
  );
}

class BookCategoryNameSheet extends StatefulWidget {
  const BookCategoryNameSheet({super.key, required this.organization, this.id});
  final LocalLibraryPreferences organization;
  final String? id;
  @override
  State<BookCategoryNameSheet> createState() => _BookCategoryNameSheetState();
}

class _BookCategoryNameSheetState extends State<BookCategoryNameSheet> {
  late final text = TextEditingController(
    text: widget.id == null ? '' : widget.organization.allGroups[widget.id],
  );
  bool busy = false;
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Future<void> save() async {
    setState(() => busy = true);
    try {
      if (widget.id == null) {
        await widget.organization.addGroup(text.text);
      } else {
        await widget.organization.renameGroup(widget.id!, text.text);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        showNovelFeedback(context, e is FormatException ? e.message : '分类保存失败');
      }
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ArchiveSection(
          title: widget.id == null ? '新建分类' : '重命名分类',
          code: 'LIBRARY / CATEGORY',
        ),
        const SizedBox(height: 20),
        CupertinoTextField(
          onTap: () => AppHaptics.play(context, HapticCue.selection),
          onSubmitted: (_) => AppHaptics.play(context, HapticCue.action),
          controller: text,
          enabled: !busy,
          placeholder: appText(context, '分类名称'),
          maxLength: 30,
          padding: const EdgeInsets.all(16),
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
        const SizedBox(height: 18),
        GlassPillButton(
          icon: CupertinoIcons.checkmark,
          label: '保存分类',
          onPressed: busy ? null : save,
        ),
      ],
    ),
  );
}
