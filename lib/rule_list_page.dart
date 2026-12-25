import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_ui.dart';
import 'archive_search_page.dart';
import 'feature_pages.dart';

class RuleListPage extends StatefulWidget {
  const RuleListPage({
    super.key,
    required this.id,
    required this.title,
    required this.code,
    required this.menuLabel,
    required this.query,
    required this.hint,
    required this.onChanged,
    required this.status,
    required this.error,
    required this.loading,
    required this.reduceMotion,
    required this.empty,
    required this.itemCount,
    required this.itemBuilder,
    required this.onReorder,
    required this.onAdd,
    required this.onPaste,
    required this.onFile,
    required this.onExport,
    required this.onTest,
    this.testLabel = '测试',
    this.builtinLabel,
    this.onBuiltin,
    this.pickMode = false,
  });
  final String id, title, code, menuLabel, hint, testLabel;
  final String? builtinLabel, error;
  final TextEditingController query;
  final ValueChanged<String> onChanged;
  final Widget status, empty;
  final bool loading, reduceMotion, pickMode;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final ReorderCallback onReorder;
  final VoidCallback onAdd, onPaste, onFile, onExport, onTest;
  final VoidCallback? onBuiltin;

  @override
  State<RuleListPage> createState() => _RuleListPageState();
}

class _RuleListPageState extends State<RuleListPage> {
  bool _dragging = false;

  Future<void> _menu(BuildContext anchor, {bool importing = false}) async {
    final items = importing
        ? [
            ('从剪贴板导入', CupertinoIcons.doc_on_clipboard, widget.onPaste),
            ('从文件导入', CupertinoIcons.folder, widget.onFile),
          ]
        : [
            if (widget.onBuiltin != null)
              (widget.builtinLabel!, CupertinoIcons.star, widget.onBuiltin!),
            ('导出全部规则', CupertinoIcons.square_arrow_up, widget.onExport),
          ];
    final action = await showGlassMenu<VoidCallback>(
      context: anchor,
      reduceMotion: widget.reduceMotion,
      builder: (menu) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, item) in items.indexed)
            GlassMenuItem(
              label: item.$1,
              icon: item.$2,
              order: index,
              onPressed: () => Navigator.pop(menu, item.$3),
            ),
        ],
      ),
    );
    if (mounted) action?.call();
  }

  @override
  Widget build(BuildContext context) {
    final padding = ArchiveSearchPage.listPadding(
      context,
      hasDock: !widget.pickMode,
    );
    return ArchiveSearchPage(
      title: widget.title,
      code: widget.code,
      reduceMotion: widget.reduceMotion,
      controller: widget.query,
      hint: widget.hint,
      onChanged: widget.onChanged,
      inputKey: ValueKey('${widget.id}-search'),
      lockSearch: _dragging,
      status: widget.error == null
          ? widget.status
          : SingleChildScrollView(
              primary: false,
              child: FeatureError(widget.error),
            ),
      actions: [
        if (!widget.pickMode)
          GlassMenuAnchor(
            child: Builder(
              builder: (anchor) => GlassIconButton(
                key: ValueKey('${widget.id}-actions'),
                icon: CupertinoIcons.ellipsis,
                label: widget.menuLabel,
                onPressed: widget.loading ? null : () => _menu(anchor),
              ),
            ),
          ),
      ],
      dock: widget.pickMode
          ? null
          : ArchiveActionDock(
              addLabel: '新建规则',
              onAdd: widget.loading ? null : (_) => widget.onAdd(),
              actions: [
                ArchiveDockAction(
                  icon: CupertinoIcons.arrow_down_doc,
                  label: '导入',
                  onPressed: widget.loading
                      ? null
                      : (anchor) => _menu(anchor, importing: true),
                ),
                ArchiveDockAction(
                  icon: CupertinoIcons.play_rectangle,
                  label: widget.testLabel,
                  onPressed: widget.loading ? null : (_) => widget.onTest(),
                ),
              ],
            ),
      child: widget.loading
          ? const Center(child: CupertinoActivityIndicator())
          : widget.itemCount == 0
          ? Padding(padding: padding, child: widget.empty)
          : widget.pickMode
          ? ListView.builder(
              key: ValueKey('${widget.id}-pick-list'),
              padding: padding,
              itemCount: widget.itemCount,
              itemBuilder: widget.itemBuilder,
            )
          : ReorderableListView.builder(
              key: ValueKey('${widget.id}-list'),
              buildDefaultDragHandles: false,
              padding: padding,
              itemCount: widget.itemCount,
              itemBuilder: widget.itemBuilder,
              onReorderStart: (_) => setState(() => _dragging = true),
              onReorderEnd: (_) => setState(() => _dragging = false),
              onReorder: widget.onReorder,
              proxyDecorator: (child, _, _) => Material(
                color: Theme.of(context).colorScheme.surface,
                child: child,
              ),
            ),
    );
  }
}

class RuleTestPicker<T extends Object> extends StatelessWidget {
  const RuleTestPicker({
    super.key,
    required this.title,
    required this.rules,
    required this.selected,
    required this.label,
    required this.onChanged,
  });

  final String title;
  final List<T> rules;
  final T? selected;
  final String Function(T) label;
  final ValueChanged<T>? onChanged;

  Future<void> _pick(BuildContext context) async {
    final choice = await showJellySheet<T>(
      context: context,
      secondary: true,
      size: ArchiveSheetSize.large,
      reduceMotion: MediaQuery.disableAnimationsOf(context),
      builder: (sheet) => ArchiveSheetLayout(
        title: '选择$title',
        code: 'RULES / SELECTION',
        body: ListView.separated(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          itemCount: rules.length,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, index) {
            final item = rules[index];
            return ContentPanel(
              onTap: () => ArchiveSheetNavigator.finish(sheet, item),
              child: Row(
                children: [
                  Expanded(
                    child: AppText(
                      label(item),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: appListTitleStyle(context),
                    ),
                  ),
                  if (item == selected)
                    const ArchiveIcon(CupertinoIcons.checkmark, size: 18),
                ],
              ),
            );
          },
        ),
      ),
    );
    if (context.mounted && choice != null && choice != selected) {
      onChanged?.call(choice);
    }
  }

  @override
  Widget build(BuildContext context) => GlassTextButton(
    fullWidth: true,
    onPressed: rules.isEmpty || onChanged == null ? null : () => _pick(context),
    child: Row(
      children: [
        Expanded(
          child: AppText(
            selected == null ? '选择$title' : '$title · ${label(selected!)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const ArchiveIcon(CupertinoIcons.chevron_right, size: 16),
      ],
    ),
  );
}
