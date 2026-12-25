import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';
import 'app_ui.dart';
import 'book_documents.dart';
import 'feature_pages.dart' show confirmNovelAction;
import 'app_interactions.dart';
import 'reader_extras.dart';
import 'reader_rule_paint.dart';
import 'reader_tools.dart' show ReaderValueSlider;

const _padding = EdgeInsets.fromLTRB(24, 8, 24, 24);
Widget _toggle(
  BuildContext context,
  String label,
  bool value,
  ValueChanged<bool> change,
) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 8),
  child: Row(
    children: [
      Expanded(child: AppText(label)),
      AppControls.toggle(context, value: value, onChanged: change),
    ],
  ),
);

class ReaderEyeFilter extends StatefulWidget {
  const ReaderEyeFilter({
    super.key,
    required this.eye,
    required this.dark,
    required this.child,
  });
  final ReaderEye eye;
  final bool dark;
  final Widget child;
  @override
  State<ReaderEyeFilter> createState() => _ReaderEyeFilterState();
}

class _ReaderEyeFilterState extends State<ReaderEyeFilter>
    with WidgetsBindingObserver {
  final _contentKey = GlobalKey();
  Timer? timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _schedule();
  }

  @override
  void didUpdateWidget(ReaderEyeFilter old) {
    super.didUpdateWidget(old);
    // 翻页和打开弹层都会重建阅读页。只在定时开关变化时重排计时器，
    // 避免活跃阅读期间反复重置，导致整点始终不触发。
    if (old.eye.schedule != widget.eye.schedule) _schedule();
  }

  void _schedule() {
    timer?.cancel();
    if (!widget.eye.schedule) return;
    final now = DateTime.now();
    timer = Timer(
      Duration(milliseconds: 60020 - now.second * 1000 - now.millisecond),
      () {
        if (!mounted) return;
        setState(() {});
        _schedule();
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {});
      _schedule();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final active = widget.eye.active(widget.dark, now.hour * 60 + now.minute);
    final content = KeyedSubtree(key: _contentKey, child: widget.child);
    return active
        ? ColorFiltered(
            colorFilter: ColorFilter.matrix(widget.eye.matrix),
            child: content,
          )
        : content;
  }
}

class ReaderEyeSheet extends StatefulWidget {
  const ReaderEyeSheet({
    super.key,
    required this.eye,
    required this.onChanged,
    required this.reduceMotion,
  });
  final ReaderEye eye;
  final void Function(ReaderEye, bool) onChanged;
  final bool reduceMotion;
  @override
  State<ReaderEyeSheet> createState() => _ReaderEyeSheetState();
}

class _ReaderEyeSheetState extends State<ReaderEyeSheet> {
  late final data = widget.eye.toJson();
  void update(String key, Object value, {bool persist = true}) {
    data[key] = value;
    if (persist) setState(() {});
    widget.onChanged(ReaderEye.fromJson(data), persist);
  }

  String time(int n) =>
      '${(n ~/ 60).toString().padLeft(2, '0')}:${(n % 60).toString().padLeft(2, '0')}';
  String? editing;
  int selected = 0;

  Widget picker(String key) => SizedBox(
    height: 180,
    child: CupertinoDatePicker(
      key: ValueKey(key),
      mode: CupertinoDatePickerMode.time,
      use24hFormat: true,
      initialDateTime: DateTime(2020, 1, 1, selected ~/ 60, selected % 60),
      onDateTimeChanged: (value) => selected = value.hour * 60 + value.minute,
    ),
  );

  Future<void> pick(String key, String label) async {
    if (editing == key) {
      setState(() => editing = null);
      return;
    }
    selected = data[key] as int;
    if (ArchiveSheetNavigator.isDetail(context)) {
      setState(() => editing = key);
      return;
    }
    final result = await showJellySheet<int>(
      context: context,
      secondary: true,
      size: ArchiveSheetSize.small,
      reduceMotion: widget.reduceMotion,
      builder: (sheet) => ArchiveSheetLayout(
        title: label,
        code: 'READER / TIME',
        body: ListView(
          shrinkWrap: true,
          padding: _padding,
          children: [
            picker(key),
            GlassTextButton(
              fullWidth: true,
              onPressed: () => ArchiveSheetNavigator.finish(sheet, selected),
              child: const AppText('确定'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted) update(key, result);
  }

  @override
  Widget build(BuildContext context) => ArchiveSheetLayout(
    title: '护眼模式',
    code: 'READER / EYE COMFORT',
    body: ListView(
      shrinkWrap: true,
      padding: _padding,
      children: [
        _toggle(context, '开启护眼', data['enabled'], (v) => update('enabled', v)),
        _toggle(
          context,
          '夜读时自动开启',
          data['autoNight'],
          (v) => update('autoNight', v),
        ),
        ReaderValueSlider(
          sliderKey: const ValueKey('reader-eye-intensity'),
          stepper: true,
          label: '强度',
          value: (data['intensity'] as int).toDouble(),
          min: 0,
          max: 100,
          divisions: 100,
          format: (v) => '${v.round()}%',
          onPreview: (v) => update('intensity', v.round(), persist: false),
          onCommitted: (v) => update('intensity', v.round()),
        ),
        _toggle(context, '限定生效时段', data['schedule'], (value) {
          editing = null;
          update('schedule', value);
        }),
        if (data['schedule'] == true) ...[
          for (final entry in const {
            'start': '开始时间',
            'end': '结束时间',
          }.entries) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: ContentPanel(
                onTap: () => pick(entry.key, entry.value),
                child: Row(
                  children: [
                    Expanded(
                      child: AppText(
                        entry.value,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    AppText(time(data[entry.key])),
                  ],
                ),
              ),
            ),
            if (editing == entry.key) ...[
              picker(entry.key),
              GlassTextButton(
                fullWidth: true,
                onPressed: () {
                  editing = null;
                  update(entry.key, selected);
                },
                child: const AppText('确定'),
              ),
              GlassTextButton(
                fullWidth: true,
                onPressed: () => setState(() => editing = null),
                child: const AppText('取消'),
              ),
            ],
          ],
          const AppText('时段可跨午夜。起止时间相同时全天生效。'),
        ],
      ],
    ),
  );
}

class ReaderMenuSheet extends StatefulWidget {
  const ReaderMenuSheet({
    super.key,
    required this.config,
    required this.reduceMotion,
  });
  final ReaderMenuConfig config;
  final bool reduceMotion;
  @override
  State<ReaderMenuSheet> createState() => _ReaderMenuSheetState();
}

class _ReaderMenuSheetState extends State<ReaderMenuSheet> {
  static const groups = ['主菜单', '折叠菜单', '隐藏'];
  late bool icons = widget.config.icons, expand = widget.config.expand;
  late List<String> ids = [
    ...{
      ...widget.config.primary,
      ...widget.config.more,
      ...readerSelectionLabels.keys,
    },
  ];
  late Map<String, int> sections = {
    for (final id in ids)
      id: widget.config.primary.contains(id)
          ? 0
          : widget.config.more.contains(id)
          ? 1
          : 2,
  };
  List<String> group(int n) => ids.where((id) => sections[id] == n).toList();
  void save() {
    if (group(0).isEmpty && group(1).isEmpty) {
      showNovelFeedback(context, '请至少保留一个选文操作');
      return;
    }
    ArchiveSheetNavigator.finish(
      context,
      ReaderMenuConfig(
        primary: group(0),
        more: group(1),
        icons: icons,
        expand: expand,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ArchiveSheetLayout(
    title: '选文菜单',
    code: 'READER / SELECTION',
    actions: [
      GlassTextButton(
        compact: true,
        onPressed: save,
        child: const AppText('保存'),
      ),
    ],
    body: ReorderableListView.builder(
      padding: _padding,
      shrinkWrap: true,
      buildDefaultDragHandles: false,
      header: Column(
        children: [
          _toggle(
            context,
            '直接展开全部操作',
            expand,
            (v) => setState(() => expand = v),
          ),
          _toggle(context, '显示图标', icons, (v) => setState(() => icons = v)),
          const AppText('拖动调整顺序，点按右侧菜单可移动或隐藏操作。'),
          const SizedBox(height: 14),
        ],
      ),
      onReorder: (a, b) => setState(() {
        final item = ids.removeAt(a);
        ids.insert(b > a ? b - 1 : b, item);
      }),
      itemCount: ids.length,
      itemBuilder: (context, i) {
        final id = ids[i], label = readerSelectionLabels[id]!;
        return Padding(
          key: ValueKey(id),
          padding: const EdgeInsets.only(bottom: 14),
          child: ContentPanel(
            child: Row(
              children: [
                ArchiveReorderHandle(index: i, label: '拖动调整$label'),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        label,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      AppText(
                        groups[sections[id]!],
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                GlassMenuAnchor(
                  child: Builder(
                    builder: (anchor) => CompactRowMenuButton(
                      label: '移动$label',
                      onPressed: () async {
                        final n = await showGlassMenu<int>(
                          context: anchor,
                          reduceMotion: widget.reduceMotion,
                          builder: (menu) => Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var j = 0; j < groups.length; j++)
                                GlassMenuItem(
                                  order: j,
                                  label: groups[j],
                                  icon: j == sections[id]
                                      ? CupertinoIcons.check_mark
                                      : CupertinoIcons.arrow_right,
                                  onPressed: () => Navigator.pop(menu, j),
                                ),
                            ],
                          ),
                        );
                        if (n != null && mounted) {
                          setState(() => sections[id] = n);
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class ReaderRulesSheet extends StatefulWidget {
  const ReaderRulesSheet({
    super.key,
    required this.rules,
    required this.reduceMotion,
    required this.onChanged,
    this.onBack,
  });
  final VoidCallback? onBack;
  final List<ReaderHighlightRule> rules;
  final bool reduceMotion;
  final ValueChanged<List<ReaderHighlightRule>> onChanged;
  @override
  State<ReaderRulesSheet> createState() => _ReaderRulesSheetState();
}

class _ReaderRulesSheetState extends State<ReaderRulesSheet> {
  late final rules = [...widget.rules];
  void commit(VoidCallback change) {
    setState(change);
    widget.onChanged(List.unmodifiable(rules));
  }

  Future<void> edit([int? i]) async {
    final result = await showJellySheet<ReaderHighlightRule>(
      context: context,
      reduceMotion: widget.reduceMotion,
      size: ArchiveSheetSize.large,
      secondary: true,
      builder: (_) => ReaderRuleEditor(
        rule: i == null ? null : rules[i],
        reduceMotion: widget.reduceMotion,
      ),
    );
    if (result == null || !mounted) return;
    commit(() {
      if (i == null) {
        rules.add(result);
      } else {
        rules[i] = result;
      }
    });
  }

  Future<void> exchange() async {
    final Object? input;
    try {
      final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
      input = jsonDecode(text);
    } on Object {
      if (mounted) showNovelFeedback(context, '剪贴板中没有有效的高亮规则 JSON');
      return;
    }
    final List<Object?> rawItems;
    if (input is Map && input['rules'] is List) {
      rawItems = (input['rules'] as List).cast<Object?>();
    } else if (input is List) {
      rawItems = input.cast<Object?>();
    } else {
      rawItems = [input];
    }
    final List<ReaderHighlightRule> items;
    try {
      items = [
        for (final raw in rawItems)
          if (raw is Map)
            ReaderHighlightRule.fromJson(raw)
          else
            throw const FormatException('规则必须是 JSON 对象'),
      ];
    } on FormatException catch (error) {
      if (mounted) {
        showNovelFeedback(context, '高亮规则无效：${error.message}');
      }
      return;
    }
    if (!mounted || items.isEmpty) return;
    final ok = await confirmNovelAction(
      context,
      title: '导入高亮规则？',
      message: '追加 ${items.length} 条规则，保留现有规则。仅导入支持的样式。',
      confirmLabel: '导入',
      reduceMotion: widget.reduceMotion,
    );
    if (ok && mounted) {
      commit(() {
        rules.addAll(items);
      });
    }
  }

  Future<void> menu(BuildContext anchor, int? i) async {
    final action = await showGlassMenu<String>(
      context: anchor,
      reduceMotion: widget.reduceMotion,
      builder: (m) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (i == null)
            GlassMenuItem(
              label: '从剪贴板导入',
              icon: CupertinoIcons.doc_on_clipboard,
              onPressed: () => Navigator.pop(m, 'import'),
            ),
          GlassMenuItem(
            order: 1,
            label: '复制规则 JSON',
            icon: CupertinoIcons.doc_on_doc,
            onPressed: () => Navigator.pop(m, 'copy'),
          ),
          if (i != null)
            GlassMenuItem(
              order: 2,
              label: '删除规则',
              icon: CupertinoIcons.trash,
              onPressed: () => Navigator.pop(m, 'delete'),
            ),
        ],
      ),
    );
    if (!mounted) return;
    if (action == 'import') return exchange();
    if (action == 'copy') {
      await Clipboard.setData(
        ClipboardData(text: jsonEncode(i == null ? rules : [rules[i]])),
      );
      if (mounted) showNovelFeedback(context, '已复制高亮规则');
      return;
    }
    if (action == 'delete' && i != null) {
      final ok = await confirmNovelAction(
        context,
        title: '删除高亮规则？',
        message: '「${rules[i].name}」会从本机高亮规则库移除。正文、书签和批注保留，恢复该规则需重新导入或创建。',
        confirmLabel: '删除高亮规则',
        destructive: true,
        reduceMotion: widget.reduceMotion,
      );
      if (ok && mounted) commit(() => rules.removeAt(i));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
        child: Row(
          children: [
            if (widget.onBack != null)
              GlassIconButton(
                icon: CupertinoIcons.chevron_back,
                label: '返回阅读设置分类',
                onPressed: widget.onBack,
              ),
            const Expanded(
              child: ArchiveSection(title: '高亮规则', code: 'READER / HIGHLIGHTS'),
            ),
            GlassIconButton(
              icon: CupertinoIcons.add,
              label: '新增高亮规则',
              onPressed: edit,
            ),
            GlassMenuAnchor(
              child: Builder(
                builder: (anchor) => GlassIconButton(
                  icon: CupertinoIcons.ellipsis,
                  label: '导入和导出',
                  onPressed: () => menu(anchor, null),
                ),
              ),
            ),
          ],
        ),
      ),
      Flexible(
        child: rules.isEmpty
            ? ListView(
                shrinkWrap: true,
                padding: _padding,
                children: [
                  ContentNotice(
                    icon: CupertinoIcons.paintbrush,
                    title: '还没有高亮规则',
                    message: '选中正文创建规则，或点右上角加号添加关键词。',
                    secondaryAction: GlassTextButton(
                      fullWidth: true,
                      onPressed: edit,
                      child: const AppText('新增规则'),
                    ),
                  ),
                ],
              )
            : ReorderableListView.builder(
                shrinkWrap: true,
                padding: _padding,
                buildDefaultDragHandles: false,
                onReorder: (a, b) => commit(() {
                  final item = rules.removeAt(a);
                  rules.insert(b > a ? b - 1 : b, item);
                }),
                itemCount: rules.length,
                itemBuilder: (context, i) {
                  final rule = rules[i];
                  return Padding(
                    key: ObjectKey(rule),
                    padding: const EdgeInsets.only(bottom: 14),
                    child: ContentPanel(
                      onTap: () => edit(i),
                      child: Row(
                        children: [
                          ArchiveReorderHandle(index: i, label: '调整规则顺序'),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AppText(
                                  rule.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                AppText(
                                  '${ReaderHighlightRule.scopes[rule.scope]} · ${rule.pattern}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.4,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          AppControls.toggle(
                            context,
                            value: rule.enabled,
                            onChanged: (v) => commit(
                              () => rules[i] = ReaderHighlightRule.fromJson({
                                ...rule.toJson(),
                                'enabled': v,
                              }),
                            ),
                          ),
                          GlassMenuAnchor(
                            child: Builder(
                              builder: (anchor) => CompactRowMenuButton(
                                label: '规则操作',
                                onPressed: () => menu(anchor, i),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    ],
  );
}

class ReaderRuleEditor extends StatefulWidget {
  const ReaderRuleEditor({
    super.key,
    this.rule,
    this.selected = '',
    this.reduceMotion,
  });
  final ReaderHighlightRule? rule;
  final String selected;
  final bool? reduceMotion;
  @override
  State<ReaderRuleEditor> createState() => _ReaderRuleEditorState();
}

class _ReaderRuleEditorState extends State<ReaderRuleEditor> {
  late final data =
      (widget.rule ?? ReaderHighlightRule(name: '', pattern: widget.selected))
          .toJson();
  String? error;
  bool night = false;
  String sampleText = '高亮效果预览';
  String? editingColor;
  late Color initialColor;

  void save() {
    try {
      final rule = ReaderHighlightRule.fromJson(data);
      if (rule.background == null &&
          rule.ink == null &&
          rule.line == 0 &&
          rule.fontWeight == 400 &&
          !rule.italic &&
          rule.fontSizeOffset == 0 &&
          rule.letterSpacingBefore == 0 &&
          rule.letterSpacingAfter == 0 &&
          rule.lineSpacingTop == 0 &&
          rule.lineSpacingBottom == 0 &&
          !rule.paintsBackground &&
          rule.fontPath == null) {
        throw const FormatException('请选择至少一种高亮样式');
      }
      ArchiveSheetNavigator.finish(context, rule);
    } on FormatException catch (e) {
      setState(() => error = e.message);
    }
  }

  Future<void> _pickRuleAsset({required bool font}) async {
    try {
      final documents = BookDocuments();
      final picked = font
          ? await documents.pickFont()
          : await documents.pickImage();
      if (picked == null) return;
      if (picked.path == null || picked.error != null) {
        throw FormatException(picked.error ?? '没有取得所选文件');
      }
      final path = picked.path!;
      final name = picked.name;
      final extension =
          RegExp(
            r'\.([A-Za-z0-9]+)$',
          ).firstMatch(name)?.group(1)?.toLowerCase() ??
          RegExp(
            r'\.([A-Za-z0-9]+)$',
          ).firstMatch(path)?.group(1)?.toLowerCase() ??
          '';
      final allowed = font
          ? const {'ttf', 'otf'}
          : const {'png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp', 'wbmp'};
      if (!allowed.contains(extension)) {
        throw FormatException(font ? '请选择 TTF 或 OTF 字体' : '请选择常见图片文件');
      }
      final file = File(path);
      if (!await file.exists()) throw const FormatException('所选文件已不可用');
      final limit = font ? 32 * 1024 * 1024 : 8 * 1024 * 1024;
      if (await file.length() > limit) {
        throw FormatException(font ? '字体文件不能超过 32 MiB' : '背景图不能超过 8 MiB');
      }
      final bytes = await file.readAsBytes();
      if (!font) {
        final codec = await ui.instantiateImageCodec(bytes);
        codec.dispose();
      }
      final root = await getApplicationSupportDirectory();
      final directory = Directory(
        '${root.path}/${font ? 'reader-rule-fonts' : 'reader-rule-images'}',
      );
      await directory.create(recursive: true);
      final digest = sha1.convert(bytes).toString();
      // 保留 `.9.png` 后缀，阅读时才认得出九宫格引导边做自动切线。
      final ninePatch = !font && name.toLowerCase().endsWith('.9.png');
      final target = File(
        '${directory.path}/$digest.${ninePatch ? '9.png' : extension}',
      );
      if (!await target.exists()) {
        final part = File('${target.path}.part');
        await part.writeAsBytes(bytes, flush: true);
        await part.rename(target.path);
      }
      if (font) await ReaderRuleFontCache.instance.ensurePath(target.path);
      if (!mounted) return;
      setState(() {
        data[font ? 'fontPath' : 'bgImage'] = target.path;
        error = null;
      });
    } on Object catch (value) {
      if (mounted) {
        setState(
          () => error = value is FormatException
              ? value.message
              : (font ? '选择字体失败' : '选择背景图失败'),
        );
      }
    }
  }

  Widget choices(String key, List<String> labels) => Wrap(
    spacing: 8,
    runSpacing: 6,
    children: [
      for (var i = 0; i < labels.length; i++)
        GlassTextButton(
          compact: true,
          selected: data[key] == i,
          onPressed: () => setState(() => data[key] = i),
          child: AppText(labels[i]),
        ),
    ],
  );
  Widget colors(String key, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppText(label),
      Wrap(
        spacing: 6,
        children: [
          for (final entry in const {
            '默认': null,
            '金黄': 0xffecac30,
            '青绿': 0xff34a58b,
            '蓝色': 0xff528fea,
            '紫色': 0xffab72db,
            '红色': 0xffdf6157,
          }.entries)
            GlassTextButton(
              compact: true,
              selected: entry.value == null
                  ? data[key] == null
                  : data[key] != null &&
                        (data[key] & 0xffffff) == (entry.value! & 0xffffff),
              onPressed: () => setState(
                () => data[key] = entry.value == null
                    ? null
                    : key.startsWith('bgColor')
                    ? (entry.value! & 0xffffff) | 0x66000000
                    : entry.value,
              ),
              child: AppText(entry.key),
            ),
          Builder(
            builder: (context) {
              final value = data[key] as int?;
              final standard =
                  const [
                    0xffecac30,
                    0xff34a58b,
                    0xff528fea,
                    0xffab72db,
                    0xffdf6157,
                  ].any(
                    (color) =>
                        value != null &&
                        (value & 0xffffff) == (color & 0xffffff),
                  );
              return GlassTextButton(
                key: ValueKey('reader-rule-custom-$key'),
                compact: true,
                selected: value != null && !standard,
                onPressed: () async {
                  final dayKey = key.endsWith('Night')
                      ? key.substring(0, key.length - 'Night'.length)
                      : key;
                  final fallback = key.startsWith('bgColor')
                      ? data['bgColor'] ?? 0x66ecac30
                      : key.startsWith('textColor')
                      ? data['textColor'] ?? 0xffecac30
                      : key.startsWith('borderColor')
                      ? data['borderColor'] ?? 0xff63c37d
                      : data['underlineColor'] ?? 0xffecac30;
                  final initial = Color(
                    ((value ?? data[dayKey] ?? fallback) as int) & 0xffffffff,
                  );
                  if (ArchiveSheetNavigator.isDetail(context)) {
                    setState(() {
                      initialColor = initial;
                      editingColor = editingColor == key ? null : key;
                    });
                    return;
                  }
                  final picked = await showJellySheet<int>(
                    context: context,
                    reduceMotion:
                        widget.reduceMotion ??
                        MediaQuery.disableAnimationsOf(context),
                    secondary: true,
                    size: ArchiveSheetSize.large,
                    builder: (_) => _ReaderColorSheet(initial: initial),
                  );
                  if (picked != null && mounted) {
                    setState(() => data[key] = picked);
                  }
                },
                child: const AppText('自选…'),
              );
            },
          ),
        ],
      ),
      if (editingColor == key)
        _ReaderColorSheet(
          key: ValueKey(key),
          initial: initialColor,
          onDone: (value) => setState(() {
            if (value != null) data[key] = value;
            editingColor = null;
          }),
        ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    if (data['fontPath'] case final String path when path.trim().isNotEmpty) {
      ReaderRuleFontCache.instance.ensurePath(path);
    }
    return AnimatedBuilder(
      animation: ReaderRuleFontCache.instance,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final previewRule = ReaderHighlightRule.fromJson({
      ...data,
      'pattern': '_',
      'regex': false,
    });
    var previewHits = readerRuleHits(sampleText, [
      previewRule,
    ], title: previewRule.scope == 1);
    if (previewHits.isEmpty && sampleText.isNotEmpty) {
      previewHits = [
        (
          start: 0,
          end: sampleText.length,
          rule: previewRule,
          continuesBefore: false,
          continuesAfter: false,
        ),
      ];
    }
    const previewFont = 16.0;
    const previewLineHeight = 1.72;
    final previewBase = TextStyle(
      color: night ? Colors.white : Colors.black,
      fontSize: previewFont,
      height: previewLineHeight,
    );
    final previewPoints = readerRuleBoundaries(sampleText, previewHits).toList()
      ..sort();
    final previewSpans = <InlineSpan>[];
    for (var i = 0; i + 1 < previewPoints.length; i++) {
      final start = previewPoints[i], end = previewPoints[i + 1];
      if (end <= start) continue;
      final rule = readerRuleAt(previewHits, start, end)?.rule;
      final spacing = readerRuleLetterSpacingAfter(
        sampleText,
        previewHits,
        start,
        end,
      );
      previewSpans.add(
        TextSpan(
          text: sampleText.substring(start, end),
          style:
              (rule == null
                      ? const TextStyle()
                      : readerRuleRenderStyle(
                          rule,
                          night,
                          baseFontSize: previewFont,
                          baseLineHeight: previewLineHeight,
                        ))
                  .copyWith(letterSpacing: spacing == 0 ? null : spacing),
        ),
      );
    }
    final previewSpan = TextSpan(style: previewBase, children: previewSpans);
    final previewRanges = [
      for (final hit in previewHits)
        if (hit.rule.paintsBackground || hit.rule.paintsUnderline)
          ReaderRulePaintRange(hit.start, hit.end, hit.rule),
    ];
    final hasBorder =
        data['borderColor'] != null || data['borderColorNight'] != null;
    final hasImage = data['bgImage'] != null;
    final hasFont = data['fontPath'] != null;
    return ListView(
      padding: _padding,
      children: [
        ArchiveSheetHeading(
          title: widget.rule == null ? '新增高亮规则' : '编辑高亮规则',
          code: 'READER / HIGHLIGHT',
        ),
        TextFormField(
          initialValue: data['name'],
          decoration: const InputDecoration(labelText: '名称（可选）'),
          onChanged: (v) => data['name'] = v,
        ),
        TextFormField(
          initialValue: data['pattern'],
          decoration: const InputDecoration(labelText: '关键词或表达式'),
          maxLength: 512,
          onChanged: (v) => data['pattern'] = v,
        ),
        _toggle(
          context,
          '正则表达式',
          data['regex'],
          (v) => setState(() => data['regex'] = v),
        ),
        _toggle(
          context,
          '启用规则',
          data['enabled'],
          (v) => setState(() => data['enabled'] = v),
        ),
        choices('targetScope', ReaderHighlightRule.scopes),
        const SizedBox(height: 14),
        const ArchiveSection(title: '颜色与文字', code: 'READER / TEXT'),
        Wrap(
          spacing: 8,
          children: [
            for (final dark in [false, true])
              GlassTextButton(
                compact: true,
                selected: dark == night,
                onPressed: () => setState(() => night = dark),
                child: AppText(dark ? '夜间配色' : '日间配色'),
              ),
          ],
        ),
        if (night) const AppText('夜间颜色选「默认」时沿用日间配色。'),
        colors(night ? 'bgColorNight' : 'bgColor', '背景色'),
        colors(night ? 'textColorNight' : 'textColor', '文字颜色'),
        const SizedBox(height: 4),
        const AppText('字重'),
        Wrap(
          spacing: 8,
          children: [
            for (final item in const [(300, '细体'), (400, '常规'), (700, '加粗')])
              GlassTextButton(
                compact: true,
                selected: data['fontWeight'] == item.$1,
                onPressed: () => setState(() => data['fontWeight'] = item.$1),
                child: AppText(item.$2),
              ),
          ],
        ),
        _toggle(
          context,
          '斜体',
          data['isItalic'],
          (v) => setState(() => data['isItalic'] = v),
        ),
        ReaderValueSlider(
          sliderKey: const ValueKey('reader-rule-font-size'),
          stepper: true,
          label: '命中字号',
          min: -10,
          max: 10,
          divisions: 20,
          value: ((data['fontSizeOffset'] as num?) ?? 0).toDouble(),
          format: (v) {
            final offset = v.round();
            return offset == 0 ? '默认' : '${offset > 0 ? '+' : ''}$offset pt';
          },
          onCommitted: (v) =>
              setState(() => data['fontSizeOffset'] = v.round()),
        ),
        const ArchiveSection(title: '命中排版', code: 'READER / MATCH SPACING'),
        const AppText('字距只加在命中前、后，行距会参与横向分页和竖排重排。'),
        ReaderValueSlider(
          sliderKey: const ValueKey('reader-rule-spacing-before'),
          stepper: true,
          label: '前字距',
          min: 0,
          max: 40,
          divisions: 80,
          value: (data['letterSpacingBefore'] as num).toDouble(),
          format: (v) => '${v.toStringAsFixed(1)} dp',
          onCommitted: (v) => setState(() => data['letterSpacingBefore'] = v),
        ),
        ReaderValueSlider(
          sliderKey: const ValueKey('reader-rule-spacing-after'),
          stepper: true,
          label: '后字距',
          min: 0,
          max: 40,
          divisions: 80,
          value: (data['letterSpacingAfter'] as num).toDouble(),
          format: (v) => '${v.toStringAsFixed(1)} dp',
          onCommitted: (v) => setState(() => data['letterSpacingAfter'] = v),
        ),
        ReaderValueSlider(
          sliderKey: const ValueKey('reader-rule-line-top'),
          stepper: true,
          label: '行上距',
          min: 0,
          max: 40,
          divisions: 80,
          value: (data['lineSpacingTop'] as num).toDouble(),
          format: (v) => '${v.toStringAsFixed(1)} dp',
          onCommitted: (v) => setState(() => data['lineSpacingTop'] = v),
        ),
        ReaderValueSlider(
          sliderKey: const ValueKey('reader-rule-line-bottom'),
          stepper: true,
          label: '行下距',
          min: 0,
          max: 40,
          divisions: 80,
          value: (data['lineSpacingBottom'] as num).toDouble(),
          format: (v) => '${v.toStringAsFixed(1)} dp',
          onCommitted: (v) => setState(() => data['lineSpacingBottom'] = v),
        ),
        const ArchiveSection(title: '线条与边框', code: 'READER / LINE'),
        choices('underlineMode', ReaderHighlightRule.lines),
        const SizedBox(height: 12),
        if (data['underlineMode'] != 0) ...[
          colors(night ? 'underlineColorNight' : 'underlineColor', '线条颜色'),
          ReaderValueSlider(
            sliderKey: const ValueKey('reader-rule-width'),
            stepper: true,
            label: '粗细',
            min: .5,
            max: 10,
            divisions: 19,
            value: data['underlineWidth'],
            format: (v) => '${v.toStringAsFixed(1)} dp',
            onCommitted: (v) => setState(() => data['underlineWidth'] = v),
          ),
          ReaderValueSlider(
            sliderKey: const ValueKey('reader-rule-underline-offset'),
            stepper: true,
            label: '线条偏移',
            min: 0,
            max: 24,
            divisions: 48,
            value: (data['underlineOffset'] as num).toDouble(),
            format: (v) => '${v.toStringAsFixed(1)} dp',
            onCommitted: (v) => setState(() => data['underlineOffset'] = v),
          ),
          if (data['underlineMode'] == 5) ...[
            TextFormField(
              key: ValueKey(
                'reader-rule-svg-${data['underlineSvgPath'] ?? ''}',
              ),
              initialValue: data['underlineSvgPath']?.toString() ?? '',
              maxLength: 4096,
              decoration: const InputDecoration(
                labelText: 'SVG 路径数据',
                hintText: '例如 M0 50 L100 50',
              ),
              onChanged: (v) => data['underlineSvgPath'] = v,
            ),
          ],
        ],
        _toggle(
          context,
          '边框',
          hasBorder,
          (v) => setState(() {
            data['borderColor'] = v ? 0xff63c37d : null;
            data['borderColorNight'] = null;
          }),
        ),
        if (hasBorder) ...[
          colors(night ? 'borderColorNight' : 'borderColor', '边框颜色'),
          ReaderValueSlider(
            sliderKey: const ValueKey('reader-rule-border-width'),
            stepper: true,
            label: '边框粗细',
            min: .5,
            max: 20,
            divisions: 39,
            value: (data['borderWidth'] as num).toDouble(),
            format: (v) => '${v.toStringAsFixed(1)} dp',
            onCommitted: (v) => setState(() => data['borderWidth'] = v),
          ),
          ReaderValueSlider(
            sliderKey: const ValueKey('reader-rule-border-radius'),
            stepper: true,
            label: '圆角',
            min: 0,
            max: 48,
            divisions: 48,
            value: (data['borderRadius'] as num).toDouble(),
            format: (v) => '${v.round()} dp',
            onCommitted: (v) => setState(() => data['borderRadius'] = v),
          ),
        ],
        const ArchiveSection(title: '背景与字体', code: 'READER / ASSETS'),
        _toggle(
          context,
          '背景图片',
          hasImage,
          (v) => setState(() => data['bgImage'] = v ? '' : null),
        ),
        if (hasImage) ...[
          TextFormField(
            key: ValueKey('reader-rule-bg-image-${data['bgImage']}'),
            initialValue: data['bgImage']?.toString() ?? '',
            maxLength: 4096,
            decoration: const InputDecoration(labelText: '图片路径或 data URI'),
            onChanged: (v) => data['bgImage'] = v,
          ),
          GlassTextButton(
            fullWidth: true,
            onPressed: () => _pickRuleAsset(font: false),
            child: const AppText('选择背景图片'),
          ),
          const AppText('背景图只读取本机文件，不会联网；图片会复制到应用内部。'),
          choices('bgImageFit', const ['平铺', '拉伸', '裁切', '九宫格']),
          ReaderValueSlider(
            sliderKey: const ValueKey('reader-rule-image-scale'),
            stepper: true,
            label: '背景缩放',
            min: .1,
            max: 5,
            divisions: 49,
            value: (data['bgImageScale'] as num)
                .toDouble()
                .clamp(.1, 5)
                .toDouble(),
            format: (v) => '${v.toStringAsFixed(1)}x',
            onCommitted: (v) => setState(() => data['bgImageScale'] = v),
          ),
          if (data['bgImageFit'] == 3) ...[
            ReaderValueSlider(
              sliderKey: const ValueKey('reader-rule-image-left'),
              stepper: true,
              label: '向左延伸',
              min: -48,
              max: 48,
              divisions: 192,
              value: (data['bgLengthOffsetLeft'] as num).toDouble(),
              format: (v) => '${v.toStringAsFixed(1)} dp',
              onCommitted: (v) =>
                  setState(() => data['bgLengthOffsetLeft'] = v),
            ),
            ReaderValueSlider(
              sliderKey: const ValueKey('reader-rule-image-right'),
              stepper: true,
              label: '向右延伸',
              min: -48,
              max: 48,
              divisions: 192,
              value: (data['bgLengthOffsetRight'] as num).toDouble(),
              format: (v) => '${v.toStringAsFixed(1)} dp',
              onCommitted: (v) =>
                  setState(() => data['bgLengthOffsetRight'] = v),
            ),
            _toggle(
              context,
              '手动九宫格',
              data['manualNineSlice'] == true,
              (v) => setState(() => data['manualNineSlice'] = v),
            ),
            if (data['manualNineSlice'] != true)
              const AppText('自动切线读取 .9.png 引导边，其他图片按三等分。'),
            if (data['manualNineSlice'] == true)
              for (final field in const [
                ('npLeft', '左侧切边'),
                ('npRight', '右侧切边'),
                ('npTop', '上方切边'),
                ('npBottom', '下方切边'),
              ])
                ReaderValueSlider(
                  sliderKey: ValueKey('reader-rule-${field.$1}'),
                  stepper: true,
                  label: field.$2,
                  min: 0,
                  max: 1,
                  divisions: 100,
                  value: (data[field.$1] as num).toDouble(),
                  format: (v) => '${(v * 100).round()}%',
                  onCommitted: (v) => setState(() => data[field.$1] = v),
                ),
          ],
        ],
        _toggle(
          context,
          '自定义字体',
          hasFont,
          (v) => setState(() => data['fontPath'] = v ? '' : null),
        ),
        if (hasFont) ...[
          TextFormField(
            key: ValueKey('reader-rule-font-${data['fontPath']}'),
            initialValue: data['fontPath']?.toString() ?? '',
            maxLength: 4096,
            decoration: const InputDecoration(labelText: '字体文件路径'),
            onChanged: (v) => data['fontPath'] = v,
          ),
          GlassTextButton(
            fullWidth: true,
            onPressed: () => _pickRuleAsset(font: true),
            child: const AppText('选择字体文件'),
          ),
        ],
        const ArchiveSection(title: '效果预览', code: 'READER / PREVIEW'),
        const SizedBox(height: 8),
        TextFormField(
          initialValue: sampleText,
          decoration: const InputDecoration(labelText: '预览文字'),
          onChanged: (v) => setState(() => sampleText = v),
        ),
        ContentPanel(
          backgroundColor: night
              ? const Color(0xff252526)
              : const Color(0xfffaf7ef),
          child: ReaderRuleDecoration(
            style: previewBase,
            ranges: previewRanges,
            night: night,
            child: Text.rich(previewSpan, style: previewBase),
          ),
        ),
        if (error != null)
          AppText(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 14),
        GlassTextButton(
          fullWidth: true,
          onPressed: save,
          child: const AppText('保存规则'),
        ),
      ],
    );
  }
}

String _colorHex(Color color) =>
    '#${(color.toARGB32() & 0xffffffff).toRadixString(16).padLeft(8, '0').toUpperCase()}';

int? _parseColorHex(String text) {
  var value = text.trim();
  if (value.startsWith('#')) value = value.substring(1);
  if (value.startsWith('0x') || value.startsWith('0X')) {
    value = value.substring(2);
  }
  if (value.length == 6) value = 'FF$value';
  if (value.length != 8) return null;
  final parsed = int.tryParse(value, radix: 16);
  return parsed == null ? null : parsed & 0xffffffff;
}

class _ReaderColorSheet extends StatefulWidget {
  const _ReaderColorSheet({super.key, required this.initial, this.onDone});
  final ValueChanged<int?>? onDone;
  final Color initial;
  @override
  State<_ReaderColorSheet> createState() => _ReaderColorSheetState();
}

class _ReaderColorSheetState extends State<_ReaderColorSheet> {
  late HSVColor hsv = HSVColor.fromColor(widget.initial);
  late final hex = TextEditingController(text: _colorHex(widget.initial));
  bool valid = true;

  void change(HSVColor value) {
    setState(() {
      hsv = value;
      valid = true;
      hex.text = _colorHex(value.toColor());
    });
  }

  void edit(String value) {
    final parsed = _parseColorHex(value);
    setState(() {
      valid = parsed != null;
      if (parsed != null) hsv = HSVColor.fromColor(Color(parsed));
    });
  }

  @override
  void dispose() {
    hex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    shrinkWrap: true,
    primary: false,
    physics: widget.onDone == null
        ? null
        : const NeverScrollableScrollPhysics(),
    padding: widget.onDone == null ? _padding : EdgeInsets.zero,
    children: [
      if (widget.onDone == null)
        const ArchiveSheetHeading(title: '自选高亮颜色', code: 'READER / COLOR')
      else
        const ArchiveSection(title: '自选高亮颜色', code: 'READER / COLOR'),
      const SizedBox(height: 14),
      Container(
        height: 52,
        decoration: BoxDecoration(
          color: hsv.toColor(),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      const SizedBox(height: 14),
      TextField(
        key: const ValueKey('reader-rule-color-hex'),
        controller: hex,
        maxLength: 9,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(
          labelText: '十六进制颜色（#AARRGGBB）',
          errorText: valid ? null : '请输入六位或八位十六进制颜色',
          border: const OutlineInputBorder(),
        ),
        onChanged: edit,
      ),
      const SizedBox(height: 8),
      for (final item in const [
        ('色相', 0),
        ('饱和度', 1),
        ('明度', 2),
        ('透明度', 3),
      ]) ...[
        ReaderValueSlider(
          sliderKey: ValueKey('reader-rule-color-${item.$2}'),
          stepper: true,
          label: item.$1,
          value: switch (item.$2) {
            0 => hsv.hue / 360,
            1 => hsv.saturation,
            2 => hsv.value,
            _ => hsv.alpha,
          },
          min: 0,
          max: 1,
          divisions: item.$2 == 0 ? 360 : 100,
          format: (v) =>
              item.$2 == 0 ? '${(v * 360).round()}°' : '${(v * 100).round()}%',
          onPreview: (v) => change(switch (item.$2) {
            0 => hsv.withHue(v * 360),
            1 => hsv.withSaturation(v),
            2 => hsv.withValue(v),
            _ => hsv.withAlpha(v),
          }),
          onCommitted: (v) => change(switch (item.$2) {
            0 => hsv.withHue(v * 360),
            1 => hsv.withSaturation(v),
            2 => hsv.withValue(v),
            _ => hsv.withAlpha(v),
          }),
        ),
      ],
      const SizedBox(height: 10),
      GlassTextButton(
        fullWidth: true,
        onPressed: valid
            ? () {
                final value = hsv.toColor().toARGB32();
                if (widget.onDone case final done?) {
                  done(value);
                } else {
                  ArchiveSheetNavigator.finish(context, value);
                }
              }
            : null,
        child: const AppText('使用此颜色'),
      ),
      if (widget.onDone case final done?)
        GlassTextButton(
          fullWidth: true,
          onPressed: () => done(null),
          child: const AppText('取消'),
        ),
    ],
  );
}
