import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../app_interactions.dart';
import '../app_palette.dart';
import '../app_ui.dart';
import '../app_search_field.dart';
import 'book_sources_page.dart';
import 'book_source.dart';
import 'book_source_library.dart';
import 'book_source_search_scope.dart';

Future<BookSourceSearchScope?> showBookSourceScopeSheet({
  required BuildContext context,
  required BookSourceLibrary library,
  bool reduceMotion = false,
  BookSourceSearchScope? initialScope,
  bool persist = true,
}) => showJellySheet<BookSourceSearchScope>(
  context: context,
  reduceMotion: reduceMotion,
  heightFactor: .84,
  maxWidth: 720,
  builder: (_) => BookSourceScopeSheet(
    library: library,
    initialScope: initialScope,
    persist: persist,
  ),
);

/// Mirrors Legado's search scope sheet: all sources, groups, or individual
/// sources. Group and source selections are mutually exclusive.
class BookSourceScopeSheet extends StatefulWidget {
  const BookSourceScopeSheet({
    super.key,
    required this.library,
    this.initialScope,
    this.persist = true,
  });

  final BookSourceLibrary library;
  final BookSourceSearchScope? initialScope;
  final bool persist;

  @override
  State<BookSourceScopeSheet> createState() => _BookSourceScopeSheetState();
}

class _BookSourceScopeSheetState extends State<BookSourceScopeSheet> {
  late BookSourceSearchScope _scope =
      widget.initialScope ?? widget.library.searchScope;
  bool _preparing = true;
  bool _saving = false;
  bool _edited = false;

  @override
  void initState() {
    super.initState();
    _indexSources();
    widget.library.changes.addListener(_refreshSources);
    _prepare();
  }

  Future<void> _prepare() async {
    try {
      await widget.library.prepare();
    } finally {
      if (mounted) {
        setState(() {
          if (!_edited && widget.initialScope == null) {
            _scope = widget.library.searchScope;
          }
          _indexSources();
          _preparing = false;
        });
      }
    }
  }

  final _query = TextEditingController();
  String _term = '';

  @override
  void dispose() {
    widget.library.changes.removeListener(_refreshSources);
    _query.dispose();
    super.dispose();
  }

  Future<void> _manage() async {
    await pushNovelPage<void>(
      context,
      BookSourcesPage(library: widget.library),
      reduceMotion: MediaQuery.disableAnimationsOf(context),
    );
    if (mounted) _refreshSources();
  }

  void _selectAll() {
    setState(() {
      _edited = true;
      _scope = const BookSourceSearchScope.all();
    });
  }

  void _toggleGroup(String group) {
    final groups = Set<String>.of(_scope.groupNames);
    if (!groups.remove(group)) groups.add(group);
    setState(() {
      _edited = true;
      _scope = groups.isEmpty
          ? const BookSourceSearchScope.all()
          : BookSourceSearchScope.groups(groups);
    });
  }

  void _toggleSource(String key) {
    final keys = Set<String>.of(_scope.sourceKeys);
    if (!keys.remove(key)) keys.add(key);
    setState(() {
      _edited = true;
      _scope = keys.isEmpty
          ? const BookSourceSearchScope.all()
          : BookSourceSearchScope.sources(keys);
    });
  }

  Future<void> _apply() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      if (widget.persist) await widget.library.setSearchScope(_scope);
      if (mounted) Navigator.pop(context, _scope);
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      showNovelFeedback(context, '搜索范围保存失败，请稍后重试', haptic: HapticCue.error);
    }
  }

  final _available = <BookSource>[];
  final _counts = <String, int>{};
  List<String> _groupNames = [];

  void _refreshSources() => setState(_indexSources);

  void _indexSources() {
    _available.clear();
    _counts.clear();
    for (final source in widget.library.sources) {
      if (!source.enabled || !source.supported || !source.canSearch) continue;
      _available.add(source);
      for (final group in source.groups) {
        _counts[group] = (_counts[group] ?? 0) + 1;
      }
    }
    _groupNames = _counts.keys.toList()..sort();
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final total = _available.length;
    final sources = _term.isEmpty
        ? _available
        : _available
              .where(
                (source) => '${source.name} ${source.group} ${source.key}'
                    .toLowerCase()
                    .contains(_term),
              )
              .toList();
    final groups = _term.isEmpty
        ? _groupNames
        : _groupNames
              .where((name) => name.toLowerCase().contains(_term))
              .toList();
    final groupStart = _term.isEmpty ? 1 : 0;
    final sourceStart = groupStart + (groups.isEmpty ? 0 : groups.length + 1);
    return SizedBox(
      height: math.min(680, MediaQuery.sizeOf(context).height * .78),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
            child: Row(
              children: [
                const Expanded(
                  child: ArchiveSection(
                    title: '搜索范围',
                    code: 'SOURCE / SEARCH SCOPE',
                  ),
                ),
                if (_preparing)
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: CupertinoActivityIndicator(radius: 8),
                  ),
                GlassIconButton(
                  icon: CupertinoIcons.xmark,
                  label: '关闭搜索范围',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: AppText(
              '当前：${_scope.describe(widget.library.sources)} · '
              '$total 个可搜索书源 · 仅影响导入书源',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, height: 1.5, color: muted),
            ),
          ),
          if (total > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
              child: AppSearchField(
                controller: _query,
                hint: '搜索书源、分组或地址',
                onChanged: (text) =>
                    setState(() => _term = text.trim().toLowerCase()),
              ),
            ),
          Expanded(
            child: total == 0
                ? ContentNotice(
                    icon: CupertinoIcons.search,
                    title: _preparing ? '正在读取书源' : '还没有可用书源',
                    message: _preparing ? null : '导入书源并启用搜索后，即可选择搜索范围。',
                    actionLabel: '管理书源',
                    onRetry: _preparing ? null : _manage,
                  )
                : sources.isEmpty && groups.isEmpty
                ? ContentNotice(
                    icon: CupertinoIcons.search,
                    title: '没有匹配的书源或分组',
                    actionLabel: '清除搜索',
                    onRetry: () => setState(() {
                      _query.clear();
                      _term = '';
                    }),
                  )
                : ListView.builder(
                    key: ValueKey(_term),
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
                    itemCount:
                        sourceStart +
                        (sources.isEmpty ? 0 : sources.length + 1),
                    itemBuilder: (context, index) {
                      if (index < groupStart) {
                        return _scopeRow(
                          title: '全部书源',
                          subtitle: '包含所有已启用且支持搜索的书源',
                          selected: _scope.isAll,
                          onTap: _selectAll,
                        );
                      }
                      if (index == groupStart && groups.isNotEmpty) {
                        return const Padding(
                          padding: EdgeInsets.only(bottom: 14),
                          child: ArchiveSection(
                            title: '按分组',
                            code: 'SOURCE / GROUPS',
                          ),
                        );
                      }
                      if (index < sourceStart) {
                        final group = groups[index - groupStart - 1];
                        return _scopeRow(
                          title: group,
                          subtitle: '${_counts[group]} 个书源',
                          selected: _scope.groupNames.contains(group),
                          onTap: () => _toggleGroup(group),
                        );
                      }
                      if (index == sourceStart) {
                        return const Padding(
                          padding: EdgeInsets.only(bottom: 14),
                          child: ArchiveSection(
                            title: '按书源',
                            code: 'SOURCE / SOURCES',
                          ),
                        );
                      }
                      final source = sources[index - sourceStart - 1];
                      return _scopeRow(
                        title: source.name,
                        subtitle: source.group.isEmpty
                            ? source.typeLabel
                            : '${source.typeLabel} · ${source.group}',
                        selected: _scope.sourceKeys.contains(source.key),
                        onTap: () => _toggleSource(source.key),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 24),
            child: Row(
              children: [
                Expanded(
                  child: AppText(
                    _scope.isAll
                        ? '将查询全部书源'
                        : _scope.isSource
                        ? '将查询 ${_scope.sourceKeys.length} 个书源'
                        : '将查询 ${_scope.groupNames.length} 个分组',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ),
                GlassTextButton(
                  compact: true,
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  child: const AppText('取消'),
                ),
                const SizedBox(width: 8),
                GlassTextButton(
                  compact: true,
                  onPressed: _saving ? null : _apply,
                  child: AppText(_saving ? '正在保存' : '应用'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _scopeRow({
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: ContentPanel(
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  AppText(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ArchiveIcon(
              selected
                  ? CupertinoIcons.check_mark_circled_solid
                  : CupertinoIcons.circle,
              size: 20,
              color: selected
                  ? Theme.of(context).extension<AppTonalColors>()?.action
                  : scheme.onSurfaceVariant.withValues(alpha: .5),
            ),
          ],
        ),
      ),
    );
  }
}
