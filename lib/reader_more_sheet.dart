import 'package:flutter/material.dart';

import 'app_ui.dart';
import 'app_interactions.dart';
import 'reader_preferences.dart';

/// 阅读器「更多」里的一个入口定义。
class ReaderMoreEntry {
  const ReaderMoreEntry({
    required this.id,
    required this.label,
    required this.icon,
    this.pinnable = true,
    this.visible = true,
    this.group,
    this.action,
  });

  final String id;
  final String label;
  final IconData icon;

  /// 一次性动作仅在更多面板执行，不能固定到工具栏。
  final bool pinnable;
  final bool visible;
  final String? group;
  String get section => group ?? (pinnable ? 'tools' : 'chapter');
  final VoidCallback? action;
}

List<ReaderMoreEntry> readerToolbarEntries(
  List<ReaderMoreEntry> entries,
  List<String> ids, {
  bool header = false,
}) {
  final byId = {
    for (final entry in entries)
      if (entry.pinnable && entry.visible) entry.id: entry,
  };
  final result = [for (final id in ids.toSet()) ?byId[id]];
  if (header) return result.take(ReaderPreferences.maxHeaderActions).toList();
  if (result.isNotEmpty) {
    return result.take(ReaderPreferences.maxDockActions).toList();
  }
  return [for (final id in ReaderPreferences.defaultDockActions) ?byId[id]];
}

void runReaderEntry(List<ReaderMoreEntry> entries, String id) {
  for (final entry in entries) {
    if (entry.id == id && entry.visible) {
      entry.action?.call();
      return;
    }
  }
}

class ReaderMoreSheet extends StatefulWidget {
  const ReaderMoreSheet({
    super.key,
    required this.entries,
    required this.dockActions,
    required this.onChanged,
    this.headerActions = const [],
    this.onHeaderChanged,
    this.reduceMotion = false,
  });

  final List<ReaderMoreEntry> entries;
  final List<String> headerActions;
  final ValueChanged<List<String>>? onHeaderChanged;
  final bool reduceMotion;

  /// 当前固定的底部栏动作（有序）。
  final List<String> dockActions;

  /// 用户调整（开/关固定、拖动排序）后回调最新的底部栏动作顺序。
  final ValueChanged<List<String>> onChanged;

  @override
  State<ReaderMoreSheet> createState() => _ReaderMoreSheetState();
}

class _ReaderMoreSheetState extends State<ReaderMoreSheet> {
  bool _editing = false, _header = false;
  late final _entries = {
    for (final e in widget.entries)
      if (e.pinnable) e.id: e,
  };
  late List<String> _bottom = _initialBottom();

  List<String> _initialBottom() {
    final ids = widget.dockActions
        .toSet()
        .where(_entries.containsKey)
        .take(ReaderPreferences.maxDockActions)
        .toList();
    if (ids.isNotEmpty) return ids;
    return ReaderPreferences.defaultDockActions
        .where(_entries.containsKey)
        .toList();
  }

  late List<String> _top = widget.headerActions
      .toSet()
      .where(_entries.containsKey)
      .take(ReaderPreferences.maxHeaderActions)
      .toList();
  List<String> get _pins => _header ? _top : _bottom;
  int get _limit => _header
      ? ReaderPreferences.maxHeaderActions
      : ReaderPreferences.maxDockActions;

  void _commit(List<String> next) {
    setState(() {
      if (_header) {
        _top = next;
      } else {
        _bottom = next;
      }
    });
    (_header ? widget.onHeaderChanged : widget.onChanged)?.call(
      List.unmodifiable(next),
    );
  }

  Future<void> _toggle(String id, bool enabled) async {
    final next = [..._pins];
    if (!enabled) {
      if (!_header &&
          !next.any((other) => other != id && _entries[other]!.visible)) {
        showNovelFeedback(context, '底栏至少保留一个本书可用的按钮');
        return;
      }
      next.remove(id);
    } else if (next.length >= _limit) {
      final index = await showJellySheet<int>(
        context: context,
        reduceMotion: widget.reduceMotion,
        secondary: true,
        size: ArchiveSheetSize.medium,
        builder: (sheet) => ArchiveSheetLayout(
          title: '用「${_entries[id]!.label}」替换',
          code: 'READER / REPLACE',
          body: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              for (var i = 0; i < next.length; i++)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: GlassTextButton(
                    fullWidth: true,
                    onPressed: () => ArchiveSheetNavigator.finish(sheet, i),
                    child: AppText(_entries[next[i]]!.label),
                  ),
                ),
              const SizedBox(height: 14),
              GlassTextButton(
                fullWidth: true,
                onPressed: () => Navigator.pop(sheet),
                child: const AppText('取消'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || index == null) return;
      next[index] = id;
    } else {
      next.add(id);
    }
    _commit(next);
  }

  Widget _title() => Row(
    children: [
      Expanded(
        child: ArchiveSection(
          title: _editing ? '自定义工具栏' : '更多操作',
          code: _editing ? 'READER / TOOLBAR' : 'READER / ACTIONS',
        ),
      ),
      GlassTextButton(
        compact: true,
        onPressed: () => setState(() => _editing = !_editing),
        child: AppText(_editing ? '完成' : '编辑'),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    const padding = EdgeInsets.fromLTRB(24, 8, 24, 24);
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(
      fontSize: 12,
      height: 1.4,
      color: scheme.onSurfaceVariant,
    );
    if (!_editing) {
      final visible = widget.entries.where((e) => e.visible);
      return _panel(
        ListView(
          shrinkWrap: true,
          padding: padding,
          children: [
            for (final group in const {
              'tools': ('阅读工具', 'READER / TOOLS'),
              'chapter': ('章节与缓存', 'READER / CHAPTER'),
              'source': ('当前书源', 'READER / SOURCE'),
              'custom': ('阅读偏好', 'READER / PREFERENCES'),
            }.entries)
              if (visible.any((e) => e.section == group.key)) ...[
                const SizedBox(height: 14),
                ArchiveSection(title: group.value.$1, code: group.value.$2),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, box) {
                    final columns =
                        (box.maxWidth /
                                (MediaQuery.textScalerOf(context).scale(14) *
                                        4 +
                                    26))
                            .floor()
                            .clamp(1, group.key == 'tools' ? 4 : 3);
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final e in visible.where(
                          (e) => e.section == group.key,
                        ))
                          SizedBox(
                            width:
                                (box.maxWidth - 10 * (columns - 1)) / columns,
                            child: ContentPanel(
                              onTap: e.action == null
                                  ? null
                                  : () => Navigator.pop(context, e.id),
                              child: Column(
                                children: [
                                  ArchiveIcon(
                                    e.icon,
                                    size: 22,
                                    color: e.action == null
                                        ? scheme.onSurfaceVariant
                                        : scheme.primary,
                                  ),
                                  const SizedBox(height: 6),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: AppText(
                                      e.label,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: e.action == null
                                            ? scheme.onSurfaceVariant
                                            : scheme.onSurface,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
          ],
        ),
      );
    }
    final ids = [
      ..._pins,
      ..._entries.keys.where(
        (id) => !_pins.contains(id) && _entries[id]!.visible,
      ),
    ];
    final editor = ReorderableListView.builder(
      key: ValueKey(_header),
      shrinkWrap: true,
      padding: padding,
      buildDefaultDragHandles: false,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final top in [false, true])
                if (!top || widget.onHeaderChanged != null)
                  GlassTextButton(
                    compact: true,
                    selected: top == _header,
                    onPressed: () => setState(() => _header = top),
                    child: AppText(top ? '顶栏' : '底栏'),
                  ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: AppText('已固定 ${_pins.length}/$_limit', style: muted),
              ),
              GlassTextButton(
                compact: true,
                onPressed: () => _commit(
                  _header
                      ? []
                      : ReaderPreferences.defaultDockActions
                            .where(_entries.containsKey)
                            .toList(),
                ),
                child: const AppText('恢复默认'),
              ),
            ],
          ),
          AppText(
            !_header && !_pins.any((id) => _entries[id]!.visible)
                ? '已固定的按钮在本书中不可用，暂时显示默认底栏。'
                : '拖动已固定的按钮调整顺序，满额时可选择替换。',
            style: muted,
          ),
          const SizedBox(height: 14),
        ],
      ),
      itemCount: ids.length,
      onReorder: (from, to) {
        if (from >= _pins.length) return;
        final next = [..._pins];
        final id = next.removeAt(from);
        next.insert((to > from ? to - 1 : to).clamp(0, next.length), id);
        _commit(next);
      },
      itemBuilder: (context, i) {
        final e = _entries[ids[i]]!;
        final pinned = _pins.contains(e.id);
        return Padding(
          key: ValueKey(e.id),
          padding: const EdgeInsets.only(bottom: 14),
          child: ContentPanel(
            child: Row(
              children: [
                if (pinned)
                  ArchiveReorderHandle(index: i, label: '拖动调整${e.label}的顺序')
                else
                  const SizedBox(width: 24),
                ArchiveIcon(e.icon, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        e.label,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (!e.visible) AppText('本书不可用', style: muted),
                    ],
                  ),
                ),
                AppControls.toggle(
                  context,
                  value: pinned,
                  onChanged: (v) => _toggle(e.id, v),
                ),
              ],
            ),
          ),
        );
      },
    );
    return _panel(editor);
  }

  Widget _panel(Widget body) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          child: _title(),
        ),
        Flexible(child: body),
      ],
    );
  }
}
