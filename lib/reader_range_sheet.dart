import 'package:flutter/material.dart';
import 'app_ui.dart';
import 'catalog.dart';
import 'offline_repository.dart';

Set<int> readerRangeIds(List<NovelChapter> chapters, int first, int last) {
  if (first < 1 || last > chapters.length || first > last) {
    throw const FormatException('请检查起止章序');
  }
  final ids = chapters.sublist(first - 1, last).map((c) => c.id).toSet();
  if (ids.length != last - first + 1 || ids.any((n) => n <= 0)) {
    throw const FormatException('目录缺少有效的章节标识');
  }
  return ids;
}

class ReaderRangeSheet extends StatefulWidget {
  const ReaderRangeSheet({
    super.key,
    required this.book,
    required this.index,
    required this.refresh,
    required this.repository,
  });
  final Novel book;
  final OfflineNovelRepository repository;
  final int index;
  final bool refresh;
  @override
  State<ReaderRangeSheet> createState() => _ReaderRangeSheetState();
}

class _ReaderRangeSheetState extends State<ReaderRangeSheet> {
  late final first = TextEditingController(text: '${widget.index + 1}');
  late final last = TextEditingController(
    text: '${widget.refresh ? widget.index + 1 : widget.book.chapters.length}',
  );
  @override
  void dispose() {
    first.dispose();
    last.dispose();
    super.dispose();
  }

  void choose(int start, int end) => setState(() {
    first.text = '$start';
    last.text = '$end';
  });
  @override
  Widget build(BuildContext context) {
    final book = widget.book;
    final n = book.chapters.length;
    final start = int.tryParse(first.text.trim()) ?? 0,
        end = int.tryParse(last.text.trim()) ?? 0;
    final valid = start >= 1 && end >= start && end <= n;
    final verb = widget.refresh ? '刷新' : '下载';
    return AnimatedBuilder(
      animation: widget.repository.bookChanges(book.id),
      builder: (context, _) {
        final job = widget.repository.jobFor(book.id);
        final active = job?.active == true;
        final cached = widget.repository.cache.book(book.id)?.chapterBytes;
        final count = valid
            ? book.chapters
                  .getRange(start - 1, end)
                  .where((c) => cached?.containsKey(c.id) == true)
                  .length
            : 0;
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            ArchiveSection(
              title: '按范围$verb',
              code: widget.refresh ? 'READER / REFRESH' : 'READER / DOWNLOAD',
            ),
            const SizedBox(height: 12),
            AppText('共 $n 章 · 正在阅读第 ${widget.index + 1} 章'),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final option in [
                  ('本章', widget.index + 1, widget.index + 1),
                  ('后续章节', widget.index + 2, n),
                  ('从本章起', widget.index + 1, n),
                  ('全书', 1, n),
                ])
                  if (option.$2 <= n)
                    GlassTextButton(
                      compact: true,
                      selected: start == option.$2 && end == option.$3,
                      onPressed: () => choose(option.$2, option.$3),
                      child: AppText(option.$1),
                    ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                for (final field in [first, last]) ...[
                  if (field == last) const SizedBox(width: 14),
                  Expanded(
                    child: TextField(
                      controller: field,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: field == first ? '起始章序' : '结束章序',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
            AppText(
              valid
                  ? '已选 ${end - start + 1} 章 · 已缓存 $count 章'
                  : '请输入 1–$n 之间的章序，结束章序不能早于起始章序。',
            ),
            if (valid)
              AppText(
                '${book.chapters[start - 1].title} → ${book.chapters[end - 1].title}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 12),
            if (active) ...[
              LinearProgressIndicator(
                value: job!.total == 0 ? null : job.completed / job.total,
              ),
              AppText('${job.label} · ${job.completed}/${job.total}'),
            ] else
              AppText(
                widget.refresh
                    ? '重新获取正文，成功后覆盖本机缓存及手动修改。'
                    : '保留已缓存的正文，补齐缺少的章节和插图。',
              ),
            const SizedBox(height: 16),
            GlassTextButton(
              fullWidth: true,
              onPressed: active
                  ? () => widget.repository.cancel(book.id)
                  : valid
                  ? () => Navigator.pop(context, (start, end))
                  : null,
              child: AppText(active ? '停止任务' : '开始$verb'),
            ),
            const SizedBox(height: 10),
            GlassTextButton(
              fullWidth: true,
              onPressed: () => Navigator.pop(context),
              child: const AppText('取消'),
            ),
          ],
        );
      },
    );
  }
}
