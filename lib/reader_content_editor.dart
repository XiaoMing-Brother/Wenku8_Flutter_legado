import 'package:flutter/material.dart';

import 'app_ui.dart';

/// 编辑当前章节的正文。
///
/// 只在章节已经缓存时可用：联网书的正文以缓存为准。编辑的是**纯文本段落**，
/// 保存后本章的富文本标记（注音、强调、脚注）会失效——段落结构变了，原来的
/// 字符区间全部作废。
class ReaderContentEditor extends StatefulWidget {
  const ReaderContentEditor({
    super.key,
    required this.chapterTitle,
    required this.paragraphs,
    this.maxLength = 200000,
    this.onSave,
  });

  final String chapterTitle;
  final List<String> paragraphs;
  final int maxLength;

  /// 取消确认时返回 null，保留草稿供继续修改。
  final Future<bool?> Function(BuildContext, List<String>)? onSave;

  @override
  State<ReaderContentEditor> createState() => _ReaderContentEditorState();
}

class _ReaderContentEditorState extends State<ReaderContentEditor> {
  late final _controller = TextEditingController(
    text: widget.paragraphs.join('\n\n'),
  );
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final paragraphs = readerEditedParagraphs(_controller.text);
    if (paragraphs.isEmpty) {
      setState(() => _error = '正文不能为空');
      return;
    }
    final save = widget.onSave;
    if (save != null) {
      FocusScope.of(context).unfocus();
      setState(() => _saving = true);
      bool? saved;
      try {
        saved = await save(context, paragraphs);
      } on Object {
        saved = false;
      }
      if (!mounted) return;
      if (saved != true) {
        setState(() {
          _saving = false;
          if (saved == false) _error = '保存失败，请重试';
        });
        return;
      }
    }
    Navigator.pop(context, paragraphs);
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxHeight < 320;
        final panel = Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              ArchiveSection(title: '编辑正文', code: 'READER / EDIT CONTENT'),
              AppText(
                widget.chapterTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              if (!compact)
                AppText(
                  '空行分段。保存后本章的注音、强调和脚注标记会失效，只保留纯文本。',
                  style: TextStyle(fontSize: 12, height: 1.5, color: muted),
                ),
              const SizedBox(height: 12),
              Flexible(
                child: TextField(
                  key: const ValueKey('reader-content-editor-field'),
                  controller: _controller,
                  readOnly: _saving,
                  maxLines: null,
                  expands: true,
                  maxLength: widget.maxLength,
                  textAlignVertical: TextAlignVertical.top,
                  style: const TextStyle(fontSize: 14, height: 1.6),
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    errorText: _error,
                    counterStyle: const TextStyle(fontSize: 11),
                  ),
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: GlassTextButton(
                      key: const ValueKey('reader-content-editor-cancel'),
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      child: const AppText('取消'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GlassTextButton(
                      key: const ValueKey('reader-content-editor-save'),
                      onPressed: _saving ? null : _save,
                      child: const AppText('保存'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
        if (!compact) return panel;
        return SingleChildScrollView(
          child: SizedBox(height: 320, child: panel),
        );
      },
    );
  }
}

/// 把编辑结果拆成段落列表；空行与纯空白段落会被丢弃。
List<String> readerEditedParagraphs(String text) => [
  for (final part in text.split(RegExp(r'\n\s*\n')))
    if (part.trim().isNotEmpty) part.trim(),
];
