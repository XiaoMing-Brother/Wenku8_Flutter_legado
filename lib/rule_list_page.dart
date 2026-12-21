import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_ui.dart';
import 'ui_skin.dart';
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
    this.dockToggle,
    this.pickMode = false,
    this.showStatus = false,
  });
  final String id, title, code, menuLabel, hint, testLabel;
  final String? builtinLabel, error;
  final TextEditingController query;
  final ValueChanged<String> onChanged;
  final Widget status, empty;
  final bool loading, reduceMotion, pickMode, showStatus;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final ReorderCallback onReorder;
  final VoidCallback onAdd, onPaste, onFile, onExport, onTest;
  final VoidCallback? onBuiltin;
  final Widget? dockToggle;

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
    final modern = UiSkinTokens.of(context).modern;
    final showStatus = modern || widget.showStatus || widget.error != null;
    final padding = ArchiveSearchPage.listPadding(
      context,
      hasDock: !widget.pickMode,
      hasStatus: showStatus,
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
      status: modern
          ? widget.error == null
                ? widget.status
                : SingleChildScrollView(
                    primary: false,
                    child: FeatureError(widget.error),
                  )
          : FeatureError(widget.error),
      showStatus: showStatus,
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
              toggle: widget.dockToggle,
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
