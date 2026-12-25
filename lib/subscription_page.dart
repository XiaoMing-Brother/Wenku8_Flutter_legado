import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_interactions.dart';
import 'archive_search_page.dart';
import 'app_ui.dart';
import 'book_documents.dart';
import 'feature_pages.dart';
import 'local_platform.dart';
import 'offline_repository.dart';
import 'book_sources/book_source.dart';
import 'book_sources/book_sources_page.dart' show showBookSourceLoginSheet;
import 'book_sources/library_sources_repository.dart';
import 'subscription_feed.dart';
import 'book_sources/book_source_transport.dart';
import 'subscription_import.dart';
import 'subscription_source.dart';
import 'subscription_store.dart';
import 'catalog.dart';
import 'book_sources/book_source_repository.dart';

class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({
    super.key,
    required this.reduceMotion,
    required this.repository,
  });

  final bool reduceMotion;
  final NovelRepository repository;

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  final _search = TextEditingController();
  final _feeds = <Uri, SubscriptionFeed>{};
  final _subscriptionStore = SubscriptionSourceStore();
  List<SubscriptionSource>? _sources;
  _SubscriptionFilter _filter = _SubscriptionFilter.all;
  String? _groupFilter;
  bool _loading = true;
  bool _busy = false;

  BookSourceRepository? get _sourceRepository {
    final repository = widget.repository;
    if (repository is OfflineNovelRepository) {
      final remote = repository.remote;
      if (remote is LibrarySourcesRepository) return remote.bookSources;
      if (remote is BookSourceRepository) return remote;
      return null;
    }
    if (repository is LibrarySourcesRepository) return repository.bookSources;
    if (repository is BookSourceRepository) return repository;
    return null;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final sources = await _readSources();
      if (!mounted) return;
      setState(() => _sources = sources);
    } catch (_) {
      if (mounted) setState(() => _sources = null);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<List<SubscriptionSource>> _readSources() => _subscriptionStore.load();

  Future<void> _save(Iterable<SubscriptionSource> next) async {
    final ordered = await _subscriptionStore.save(next);
    if (mounted) setState(() => _sources = ordered);
  }

  void _feedback(String message) =>
      showNovelFeedback(context, message, reduceMotion: widget.reduceMotion);

  Future<void> _add() async {
    if (_busy || _sources == null) return;
    final form = GlobalKey<FormState>();
    final text = await showJellySheet<String>(
      context: context,
      reduceMotion: widget.reduceMotion,
      size: ArchiveSheetSize.small,
      builder: (sheet) {
        void submit() {
          if (form.currentState!.validate()) form.currentState!.save();
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ArchiveSection(
                  title: '添加订阅源',
                  code: 'SUBSCRIPTIONS / ADD SOURCE',
                ),
                const SizedBox(height: 14),
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'RSS 或 Atom 地址 / Legado 订阅源',
                    hintText: 'https://example.com/feed.xml',
                  ),
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  validator: (value) {
                    final input = (value ?? '').trim();
                    if (input.startsWith('{') || input.startsWith('[')) {
                      return null;
                    }
                    final source = SubscriptionSource.fromLegado({
                      'sourceUrl': input,
                    });
                    if (source.uri == null) return '请输入有效的 HTTP 或 HTTPS 订阅地址';
                    if (_sources!.any((item) => item.uri == source.uri)) {
                      return '已添加此订阅源';
                    }
                    return null;
                  },
                  onFieldSubmitted: (_) => submit(),
                  onSaved: (value) => Navigator.pop(sheet, value!.trim()),
                ),
                const SizedBox(height: 20),
                GlassTextButton(
                  fullWidth: true,
                  onPressed: submit,
                  child: const AppText('添加订阅源'),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || text == null || _busy) return;
    if (text.startsWith('{') || text.startsWith('[')) {
      await _importText(text);
      return;
    }
    final source = SubscriptionSource.fromLegado({'sourceUrl': text});
    final uri = source.uri;
    if (uri == null) return;
    setState(() => _busy = true);
    try {
      // `地址,{规则}` 是 Legado 的单地址订阅源，不需要再探测 RSS 标题。
      if (source.usesRuleEngine) {
        await _save([..._sources!, source]);
        if (mounted) {
          setState(_search.clear);
          _feedback('已添加订阅源');
        }
        return;
      }
      final feed = await fetchSubscriptionFeed(uri);
      if (!mounted) return;
      await _save([..._sources!, SubscriptionSource.url(uri, feed.title)]);
      if (!mounted) return;
      _feeds[uri] = feed;
      setState(_search.clear);
      _feedback('已添加订阅源');
    } catch (error) {
      if (mounted) _feedback(_feedError(error, '添加订阅源失败，请检查网络和地址后重试'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 编辑订阅源名称与分组；分组写在 Legado 订阅源的 `sourceGroup` 上。
  Future<void> _edit(SubscriptionSource source) async {
    if (_busy || source.uri == null) return;
    final nameController = TextEditingController(text: source.title);
    final groupController = TextEditingController(
      text: source.groups.join(','),
    );
    final result = await showJellySheet<(String, String)>(
      context: context,
      reduceMotion: widget.reduceMotion,
      size: ArchiveSheetSize.medium,
      builder: (sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ArchiveSection(title: '编辑订阅源', code: 'SUBSCRIPTIONS / EDIT'),
            const SizedBox(height: 8),
            CupertinoTextField(
              key: const ValueKey('subscription-edit-title'),
              controller: nameController,
              placeholder: '名称',
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 10),
            CupertinoTextField(
              key: const ValueKey('subscription-edit-group'),
              controller: groupController,
              placeholder: '分组（多个用逗号分隔）',
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            const SizedBox(height: 10),
            _RowDetail(text: source.address),
            const Spacer(),
            GlassTextButton(
              fullWidth: true,
              key: const ValueKey('subscription-edit-save'),
              onPressed: () => Navigator.pop(sheet, (
                nameController.text.trim(),
                groupController.text.trim(),
              )),
              child: const AppText('保存'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
    groupController.dispose();
    if (result == null || !mounted) return;
    final (name, group) = result;
    final groups = group
        .split(RegExp(r'[,;，；]'))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
    await _save([
      for (final item in _sources!)
        if (item.uri == source.uri)
          item.copyWith(
            title: name.isEmpty ? source.title : name,
            groups: groups,
          )
        else
          item,
    ]);
    _feeds.remove(source.uri);
    _feedback('已保存订阅源');
  }

  Future<void> _remove(SubscriptionSource source) async {
    if (_busy) return;
    final uri = source.uri;
    if (uri == null) return;
    final confirmed = await confirmNovelAction(
      context,
      title: '删除订阅源？',
      message: '「${source.title}」会从本机的订阅列表移除，原网站文章和本机书架会保留。如需再次查看，请重新添加订阅地址。',
      destructive: true,
      confirmLabel: '删除订阅源',
      reduceMotion: widget.reduceMotion,
    );
    if (!mounted || !confirmed || _busy) return;
    setState(() => _busy = true);
    try {
      final engineAvailable =
          LocalPlatform.android &&
          widget.repository is OfflineNovelRepository &&
          ((widget.repository as OfflineNovelRepository).remote
                  is LibrarySourcesRepository ||
              (widget.repository as OfflineNovelRepository).remote
                  is BookSourceRepository);
      if (engineAvailable) {
        try {
          final remote = (widget.repository as OfflineNovelRepository).remote;
          final transport = remote is LibrarySourcesRepository
              ? remote.bookSources.transport
              : (remote as BookSourceRepository).transport;
          await transport.removeTransientSource(uri.toString());
        } on Object {
          // 已打开的阅读页会在页面销毁时清理运行态源。
        }
      }
      await _save([
        for (final item in _sources!)
          if (item.uri != uri) item,
      ]);
      _feeds.remove(uri);
      if (mounted) _feedback('已删除订阅源');
    } catch (_) {
      if (mounted) _feedback('删除订阅源失败，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleEnabled(SubscriptionSource source) async {
    if (_busy) return;
    final enabled = !source.enabled;
    await _save([
      for (final item in _sources!)
        if (item.uri == source.uri) item.copyWith(enabled: enabled) else item,
    ]);
    _feedback(enabled ? '已启用「${source.title}」' : '已停用「${source.title}」');
  }

  Future<void> _top(SubscriptionSource source) async {
    if (_busy) return;
    await _save([
      source,
      for (final item in _sources!)
        if (item.uri != source.uri) item,
    ]);
    _feedback('已置顶「${source.title}」');
  }

  Future<List<({String title, String url})>> _loadCategories(
    SubscriptionSource source,
  ) async {
    final raw = source.raw;
    final configured = legadoSubscriptionCategories('${raw['sortUrl'] ?? ''}');
    if (configured.isNotEmpty || '${raw['sortUrl'] ?? ''}'.trim().isEmpty) {
      return configured;
    }
    final library = _sourceLibrary;
    if (!LocalPlatform.android || library == null) {
      _feedback('该订阅源的动态分类需要 Android Legado 引擎');
      return const [];
    }
    try {
      await library.transport.upsertTransientRssSource(raw);
      final bookSource = BookSource.forRss(raw);
      final login = await library.loginInfo(bookSource);
      if (!login.loggedIn && (login.needsWebLogin || login.fields.isNotEmpty)) {
        await _showLogin(bookSource);
      }
      final value = await library.transport.loadRssCategories(
        sourceKey: source.address,
        requestUrl: '${raw['sortUrl']}',
      );
      if (value.isEmpty) _feedback('订阅源没有返回分类');
      return value;
    } catch (error) {
      _feedback(_feedError(error, '读取订阅分类失败'));
      return const [];
    }
  }

  BookSourceRepository? get _sourceLibrary {
    return _sourceRepository;
  }

  Future<void> _showLogin(BookSource source) => showBookSourceLoginSheet(
    context,
    library: _sourceLibrary!,
    source: source,
    reduceMotion: widget.reduceMotion,
    onFeedback: (message, {error = false}) => _feedback(message),
  );

  /// 订阅源需要登录时直接复用书源登录弹层（表单/网页登录都支持）。
  Future<void> _login(SubscriptionSource source) async {
    if (_busy) return;
    final library = _sourceLibrary;
    if (!LocalPlatform.android || library == null) {
      _feedback('登录订阅源需要 Android Legado 引擎');
      return;
    }
    setState(() => _busy = true);
    try {
      await library.transport.upsertTransientRssSource(source.raw);
      await _showLogin(BookSource.forRss(source.raw));
    } catch (error) {
      if (mounted) _feedback(_feedError(error, '登录订阅源失败'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openSubscription(SubscriptionSource source) async {
    if (_busy) return;
    final uri = source.uri;
    if (uri == null) return;
    if (source.singleUrl) {
      final target = source.singleUrlTarget;
      if (target == null) {
        _feedback('订阅源地址无效');
        return;
      }
      await pushNovelPage<void>(
        context,
        _SubscriptionWebPage(
          source: source,
          uri: target,
          reduceMotion: widget.reduceMotion,
        ),
        reduceMotion: widget.reduceMotion,
      );
      return;
    }
    final startHtml = '${source.raw['startHtml'] ?? ''}';
    if (startHtml.trimLeft().startsWith('<')) {
      await pushNovelPage<void>(
        context,
        _SubscriptionWebPage(
          source: source,
          uri: uri,
          startHtml: startHtml,
          reduceMotion: widget.reduceMotion,
        ),
        reduceMotion: widget.reduceMotion,
      );
      return;
    }
    final categories = await _loadCategories(source);
    if (!mounted) return;
    var requestUrl = source.address;
    if (categories.length == 1) {
      requestUrl = categories.single.url;
    } else if (categories.isNotEmpty) {
      final selected = await showJellySheet<String>(
        context: context,
        reduceMotion: widget.reduceMotion,
        size: ArchiveSheetSize.medium,
        builder: (sheet) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ArchiveSection(
                title: '订阅分类',
                code: 'SUBSCRIPTIONS / CATEGORIES',
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView.separated(
                  itemCount: categories.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (_, index) {
                    final category = categories[index];
                    return _SubscriptionRow(
                      title: category.title.isEmpty ? '默认分类' : category.title,
                      detail: '',
                      onTap: () => Navigator.pop(sheet, category.url),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
      if (selected == null) return;
      requestUrl = selected;
    }
    if (!mounted) return;
    await pushNovelPage<void>(
      context,
      _SubscriptionArticlesPage(
        uri: uri,
        title: source.title,
        initialFeed: _feeds.remove(uri),
        legadoSource: source.raw,
        requestUrl: requestUrl,
        reduceMotion: widget.reduceMotion,
        repository: widget.repository,
      ),
      reduceMotion: widget.reduceMotion,
    );
  }

  Future<void> _importLocal() async {
    if (_busy || _sources == null) return;
    final documents = BookDocuments();
    BookDocumentSelection? selected;
    try {
      selected = await documents.pickBookSource();
      if (!mounted || selected == null) return;
      final path = selected.path;
      if (path == null) throw const FormatException('读取订阅源文件失败');
      final file = File(path);
      if (await file.length() > 16 * 1024 * 1024) {
        throw const FormatException('订阅源文件超过 16 MB，请分批导入');
      }
      final String text;
      try {
        text = utf8.decode(await file.readAsBytes());
      } on FormatException {
        throw const FormatException('请选择 UTF-8 编码的订阅源 JSON 文件');
      }
      if (!mounted) return;
      await _importText(text);
    } catch (error) {
      if (mounted) _feedback(_feedError(error, '导入订阅源失败，请重试'));
    } finally {
      if (selected != null) {
        try {
          await documents.releaseBooks([selected]);
        } catch (_) {
          // 导入结果与文件选择器临时副本的清理无关。
        }
      }
    }
  }

  /// 网络导入：接受订阅源 JSON 地址、`sourceUrls` 索引地址或直接粘贴 JSON。
  Future<void> _importOnline() async {
    if (_busy || _sources == null) return;
    final controller = TextEditingController();
    final form = GlobalKey<FormState>();
    try {
      final text = await showJellySheet<String>(
        context: context,
        reduceMotion: widget.reduceMotion,
        size: ArchiveSheetSize.medium,
        builder: (sheet) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ArchiveSection(
                  title: '网络导入',
                  code: 'SUBSCRIPTIONS / IMPORT LINK',
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: TextFormField(
                    controller: controller,
                    expands: true,
                    maxLines: null,
                    keyboardType: TextInputType.multiline,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: '订阅源地址或 JSON',
                      hintText: 'https://example.com/rss-sources.json',
                      alignLabelWithHint: true,
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? '请输入订阅源地址或 JSON 内容'
                        : null,
                  ),
                ),
                const SizedBox(height: 14),
                GlassTextButton(
                  fullWidth: true,
                  onPressed: () {
                    if (form.currentState!.validate()) {
                      Navigator.pop(sheet, controller.text.trim());
                    }
                  },
                  child: const AppText('读取订阅源'),
                ),
              ],
            ),
          ),
        ),
      );
      if (!mounted || text == null) return;
      await _importText(text);
    } finally {
      controller.dispose();
    }
  }

  /// 预览并合并 Legado 订阅源；同名源按导入内容更新，保留本机启用状态与排序。
  Future<void> _importText(String text) async {
    if (_busy || _sources == null) return;
    setState(() => _busy = true);
    final LegadoSubscriptionImport result;
    try {
      result = await loadLegadoSubscriptions(text);
    } catch (error) {
      if (mounted) {
        _feedback(_feedError(error, '导入订阅源失败，请重试'));
        setState(() => _busy = false);
      }
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    final known = {for (final source in _sources!) source.uri};
    final items = [
      for (final source in result.sources)
        (source: source, update: known.contains(source.uri)),
    ];
    if (items.isEmpty) {
      _feedback(
        result.skipped.isEmpty
            ? '没有可导入的订阅源'
            : '没有可导入的订阅源：${result.skipped.first.reason}',
      );
      return;
    }
    final updates = items.where((item) => item.update).length;
    final confirmed = await showJellySheet<bool>(
      context: context,
      reduceMotion: widget.reduceMotion,
      heightFactor: .76,
      confirmation: true,
      builder: (sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ArchiveSection(
              title: '导入 Legado 订阅源',
              centeredTitle: true,
              centeredTitleStyle: confirmationTitleStyle,
              code: 'SUBSCRIPTIONS / IMPORT',
            ),
            const SizedBox(height: 12),
            AppText(
              '${items.length} 个可导入 · $updates 个更新 · ${result.skipped.length} 个跳过',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const _RowDetail(text: '已存在的订阅源会更新规则与分组，保留本机的启用状态和排序；视频、音频订阅源会跳过。'),
            const SizedBox(height: 14),
            Expanded(
              child: ListView.separated(
                padding: EdgeInsets.zero,
                itemCount: items.length + result.skipped.length,
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (context, index) {
                  if (index >= items.length) {
                    final item = result.skipped[index - items.length];
                    return _SubscriptionRow(
                      title: item.name,
                      detail: item.reason,
                    );
                  }
                  final item = items[index];
                  return _SubscriptionRow(
                    title: item.source.title,
                    detail:
                        '${item.update ? '更新' : '新增'} · ${_detailOf(item.source)}',
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            ConfirmationActions(
              onCancel: () => Navigator.pop(sheet),
              onConfirm: () => Navigator.pop(sheet, true),
              confirmLabel: '导入 ${items.length} 个订阅源',
            ),
          ],
        ),
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      final merged = <Uri, SubscriptionSource>{
        for (final source in _sources!) source.uri!: source,
      };
      for (final item in items) {
        final uri = item.source.uri!;
        final current = merged[uri];
        merged[uri] = current == null
            ? item.source.copyWith(order: merged.length + 1)
            : item.source.copyWith(
                enabled: current.enabled,
                order: current.order,
              );
      }
      final next = merged.values.toList()
        ..sort((a, b) => a.order.compareTo(b.order));
      await _save(next);
      if (!mounted) return;
      _feeds.clear();
      setState(_search.clear);
      _feedback(
        updates == 0
            ? '已导入 ${items.length} 个订阅源'
            : '已导入 ${items.length} 个订阅源，更新 $updates 个',
      );
    } catch (error) {
      if (mounted) _feedback(_feedError(error, '导入订阅源失败，请重试'));
    }
  }

  Future<void> _export() async {
    final sources = _sources;
    if (sources == null || sources.isEmpty) {
      _feedback('还没有可导出的订阅源');
      return;
    }
    final text = const JsonEncoder.withIndent(
      '  ',
    ).convert([for (final source in sources) source.toJson()]);
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) _feedback('已复制 ${sources.length} 个订阅源 JSON');
  }

  List<String> get _allGroups {
    final groups = <String>{};
    for (final source in _sources ?? const <SubscriptionSource>[]) {
      groups.addAll(source.groups);
    }
    return groups.toList()..sort();
  }

  List<SubscriptionSource> get _visibleSources {
    final query = _search.text.trim().toLowerCase();
    return [
      for (final source in _sources ?? const <SubscriptionSource>[])
        if (_matches(source, query)) source,
    ];
  }

  bool _matches(SubscriptionSource source, String query) {
    if (query.isNotEmpty) {
      final haystack =
          '${source.title}\n${source.groupLabel}\n${source.address}\n${source.comment}'
              .toLowerCase();
      if (!haystack.contains(query)) return false;
    }
    if (_groupFilter != null && !source.groups.contains(_groupFilter)) {
      return false;
    }
    return switch (_filter) {
      _SubscriptionFilter.all => true,
      _SubscriptionFilter.enabled => source.enabled,
      _SubscriptionFilter.disabled => !source.enabled,
      _SubscriptionFilter.login => source.needsLogin,
      _SubscriptionFilter.ungrouped => source.groups.isEmpty,
    };
  }

  String _detailOf(SubscriptionSource source) => [
    if (source.groupLabel.isNotEmpty) source.groupLabel,
    source.uri?.host ?? source.address,
    if (!source.enabled) '已停用',
    if (source.needsLogin) '需登录',
  ].join(' · ');

  String _statusText(int visibleCount, {required bool searching}) {
    if (_busy) return '正在处理订阅源…';
    final total = _sources?.length ?? 0;
    final scopes = [
      if (searching) '搜索结果',
      if (_filter != _SubscriptionFilter.all) _filter.label,
      if (_groupFilter != null) '分组：$_groupFilter',
    ];
    if (scopes.isEmpty) return '$total 个订阅源';
    return '$visibleCount/$total 个订阅源 · ${scopes.join(' · ')}';
  }

  Future<void> _chooseFilters(List<String> groups) async {
    var filter = _filter;
    var group = _groupFilter;
    final result = await showJellySheet<(_SubscriptionFilter, String?)>(
      context: context,
      reduceMotion: widget.reduceMotion,
      size: ArchiveSheetSize.medium,
      builder: (sheet) => StatefulBuilder(
        builder: (context, update) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ArchiveSection(
                title: '筛选订阅源',
                code: 'SUBSCRIPTIONS / FILTERS',
              ),
              const SizedBox(height: 16),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final value in _SubscriptionFilter.values)
                          if (value != _SubscriptionFilter.ungrouped)
                            GlassTextButton(
                              key: ValueKey(
                                'subscription-filter-${value.name}',
                              ),
                              compact: true,
                              selected: filter == value,
                              onPressed: () => update(() => filter = value),
                              child: AppText(value.label),
                            ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        GlassTextButton(
                          key: const ValueKey('subscription-group-all'),
                          compact: true,
                          selected:
                              group == null &&
                              filter != _SubscriptionFilter.ungrouped,
                          onPressed: () => update(() {
                            group = null;
                            if (filter == _SubscriptionFilter.ungrouped) {
                              filter = _SubscriptionFilter.all;
                            }
                          }),
                          child: const AppText('全部分组'),
                        ),
                        GlassTextButton(
                          key: const ValueKey('subscription-group-ungrouped'),
                          compact: true,
                          selected: filter == _SubscriptionFilter.ungrouped,
                          onPressed: () => update(() {
                            group = null;
                            filter = filter == _SubscriptionFilter.ungrouped
                                ? _SubscriptionFilter.all
                                : _SubscriptionFilter.ungrouped;
                          }),
                          child: const AppText('未分组'),
                        ),
                        for (final value in groups)
                          GlassTextButton(
                            key: ValueKey('subscription-group-$value'),
                            compact: true,
                            selected: group == value,
                            onPressed: () => update(() {
                              if (filter == _SubscriptionFilter.ungrouped) {
                                filter = _SubscriptionFilter.all;
                              }
                              group = group == value ? null : value;
                            }),
                            child: AppText(
                              value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              GlassTextButton(
                fullWidth: true,
                onPressed: () => Navigator.pop(sheet, (filter, group)),
                child: const AppText('应用筛选'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _filter = result.$1;
      _groupFilter = result.$2;
    });
  }

  void _clearFilters() {
    setState(() {
      _filter = _SubscriptionFilter.all;
      _groupFilter = null;
    });
  }

  Future<void> _manageGroups() async {
    final groups = _allGroups;
    if (groups.isEmpty) {
      _feedback('还没有分组');
      return;
    }
    final counts = {
      for (final group in groups)
        group: _sources!
            .where((source) => source.groups.contains(group))
            .length,
    };
    final action = await showJellySheet<({String action, String group})>(
      context: context,
      reduceMotion: widget.reduceMotion,
      size: ArchiveSheetSize.medium,
      builder: (sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ArchiveSection(title: '分组管理', code: 'SUBSCRIPTIONS / GROUPS'),
            const SizedBox(height: 14),
            Expanded(
              child: ListView.separated(
                padding: EdgeInsets.zero,
                itemCount: groups.length,
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (_, index) {
                  final group = groups[index];
                  return ContentPanel(
                    onTap: () =>
                        Navigator.pop(sheet, (action: 'rename', group: group)),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText(group, style: appListTitleStyle(context)),
                              const SizedBox(height: 4),
                              _RowDetail(text: '${counts[group]} 个订阅源'),
                            ],
                          ),
                        ),
                        GlassMenuAnchor(
                          child: Builder(
                            builder: (anchor) => CompactRowMenuButton(
                              label: '分组操作',
                              onPressed: () async {
                                final value = await showGlassMenu<String>(
                                  context: anchor,
                                  reduceMotion: widget.reduceMotion,
                                  builder: (menu) => Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      GlassMenuItem(
                                        label: '重命名分组',
                                        icon: CupertinoIcons.pencil,
                                        onPressed: () =>
                                            Navigator.pop(menu, 'rename'),
                                      ),
                                      GlassMenuItem(
                                        label: '删除分组',
                                        icon: CupertinoIcons.delete,
                                        order: 1,
                                        onPressed: () =>
                                            Navigator.pop(menu, 'delete'),
                                      ),
                                    ],
                                  ),
                                );
                                if (value == null || !sheet.mounted) return;
                                Navigator.pop(sheet, (
                                  action: value,
                                  group: group,
                                ));
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action.action) {
      case 'rename':
        await _renameGroup(action.group);
      case 'delete':
        await _deleteGroup(action.group);
    }
  }

  Future<void> _renameGroup(String old) async {
    final controller = TextEditingController(text: old);
    try {
      final name = await showJellySheet<String>(
        context: context,
        reduceMotion: widget.reduceMotion,
        size: ArchiveSheetSize.medium,
        builder: (sheet) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ArchiveSection(
                title: '重命名分组',
                code: 'SUBSCRIPTIONS / GROUP',
              ),
              const SizedBox(height: 14),
              CupertinoTextField(
                controller: controller,
                placeholder: '分组名称',
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              const Spacer(),
              GlassTextButton(
                fullWidth: true,
                onPressed: () => Navigator.pop(sheet, controller.text.trim()),
                child: const AppText('保存'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || name == null) return;
      final value = name.trim();
      if (value.isEmpty || value == old) return;
      if (_allGroups.contains(value)) {
        _feedback('已存在同名分组');
        return;
      }
      if (_groupFilter == old) setState(() => _groupFilter = value);
      await _save([
        for (final source in _sources!)
          if (source.groups.contains(old))
            source.copyWith(
              groups: [
                for (final group in source.groups)
                  if (group == old) value else group,
              ],
            )
          else
            source,
      ]);
      _feedback('已重命名分组');
    } finally {
      controller.dispose();
    }
  }

  Future<void> _deleteGroup(String group) async {
    final count = _sources!
        .where((source) => source.groups.contains(group))
        .length;
    final confirmed = await confirmNovelAction(
      context,
      title: '删除分组？',
      message: '「$group」会从 $count 个订阅源移除，订阅源和文章都会保留。',
      destructive: true,
      confirmLabel: '删除分组',
      reduceMotion: widget.reduceMotion,
    );
    if (!mounted || !confirmed) return;
    if (_groupFilter == group) setState(() => _groupFilter = null);
    await _save([
      for (final source in _sources!)
        if (source.groups.contains(group))
          source.copyWith(
            groups: [
              for (final item in source.groups)
                if (item != group) item,
            ],
          )
        else
          source,
    ]);
    _feedback('已删除分组「$group」');
  }

  @override
  Widget build(BuildContext context) {
    final searching = _search.text.trim().isNotEmpty;
    final sources = _sources;
    final visible = _visibleSources;
    final groups = _allGroups;
    final filtering =
        _filter != _SubscriptionFilter.all || _groupFilter != null;
    final padding = ArchiveSearchPage.listPadding(
      context,
      hasDock: sources != null,
      hasSearch: sources != null,
    );
    return ArchiveSearchPage(
      title: '订阅',
      code: 'SUBSCRIPTIONS / SOURCES',
      actions: [
        GlassMenuAnchor(
          child: Builder(
            builder: (anchor) => GlassIconButton(
              icon: CupertinoIcons.ellipsis,
              label: '订阅菜单',
              onPressed: sources == null || _busy
                  ? null
                  : () async {
                      final action = await showGlassMenu<String>(
                        context: anchor,
                        reduceMotion: widget.reduceMotion,
                        builder: (menu) => Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            GlassMenuItem(
                              label: '网络导入',
                              icon: CupertinoIcons.link,
                              order: 1,
                              onPressed: () => Navigator.pop(menu, 'online'),
                            ),
                            GlassMenuItem(
                              label: '本地导入',
                              icon: CupertinoIcons.folder,
                              order: 2,
                              onPressed: () => Navigator.pop(menu, 'local'),
                            ),
                            GlassMenuItem(
                              label: '导出全部订阅源',
                              icon: CupertinoIcons.square_arrow_up,
                              order: 3,
                              onPressed: () => Navigator.pop(menu, 'export'),
                            ),
                          ],
                        ),
                      );
                      if (!mounted) return;
                      switch (action) {
                        case 'online':
                          await _importOnline();
                        case 'local':
                          await _importLocal();
                        case 'export':
                          await _export();
                      }
                    },
            ),
          ),
        ),
      ],
      reduceMotion: widget.reduceMotion,
      showSearch: sources != null,
      controller: _search,
      hint: '搜索名称、地址或分组',
      onChanged: (_) => setState(() {}),
      status: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: _RowDetail(
          text: _statusText(visible.length, searching: searching),
        ),
      ),
      dock: sources == null
          ? null
          : ArchiveActionDock(
              addLabel: '添加订阅源',
              onAdd: _busy ? null : (_) => _add(),
              actions: [
                ArchiveDockAction(
                  icon: CupertinoIcons.line_horizontal_3_decrease,
                  label: '筛选',
                  selected: filtering,
                  onPressed: _busy ? null : (_) => _chooseFilters(groups),
                ),
                ArchiveDockAction(
                  icon: CupertinoIcons.folder,
                  label: '分组',
                  onPressed: _busy ? null : (_) => _manageGroups(),
                ),
              ],
            ),
      child: _loading
          ? const Center(child: CupertinoActivityIndicator())
          : sources == null
          ? ContentNotice(
              icon: CupertinoIcons.exclamationmark_circle,
              title: '读取订阅列表失败',
              onRetry: () {
                setState(() => _loading = true);
                _load();
              },
            )
          : visible.isEmpty
          ? Padding(
              padding: padding,
              child: searching || filtering
                  ? ContentNotice(
                      icon: CupertinoIcons.search,
                      title: '未找到订阅源',
                      actionLabel: searching ? '清除搜索' : '清除筛选',
                      onRetry: searching
                          ? () => setState(_search.clear)
                          : _clearFilters,
                    )
                  : ContentNotice(
                      icon: CupertinoIcons.antenna_radiowaves_left_right,
                      title: '还没有订阅源',
                      message: '添加 RSS 或 Atom 地址，或从 Legado 导入订阅源 JSON。',
                      actionLabel: '添加订阅源',
                      onRetry: _busy ? null : _add,
                    ),
            )
          : ListView.separated(
              padding: padding,
              itemCount: visible.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (context, index) {
                final source = visible[index];
                final isTop =
                    _sources!.isNotEmpty && _sources!.first.uri == source.uri;
                return _SubscriptionRow(
                  title: source.title,
                  detail: _detailOf(source),
                  onTap: () => _openSubscription(source),
                  trailing: _busy
                      ? null
                      : GlassMenuAnchor(
                          child: Builder(
                            builder: (anchor) => CompactRowMenuButton(
                              label: '订阅源操作',
                              onPressed: () async {
                                final action = await showGlassMenu<String>(
                                  context: anchor,
                                  reduceMotion: widget.reduceMotion,
                                  builder: (menu) => Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (!isTop)
                                        GlassMenuItem(
                                          label: '置顶',
                                          icon: CupertinoIcons.arrow_up_to_line,
                                          onPressed: () =>
                                              Navigator.pop(menu, 'top'),
                                        ),
                                      GlassMenuItem(
                                        label: '编辑名称与分组',
                                        icon: CupertinoIcons.pencil,
                                        order: 1,
                                        onPressed: () =>
                                            Navigator.pop(menu, 'edit'),
                                      ),
                                      if (source.needsLogin)
                                        GlassMenuItem(
                                          label: '登录订阅源',
                                          icon:
                                              CupertinoIcons.person_crop_circle,
                                          order: 2,
                                          onPressed: () =>
                                              Navigator.pop(menu, 'login'),
                                        ),
                                      GlassMenuItem(
                                        order: 3,
                                        label: source.enabled
                                            ? '停用订阅源'
                                            : '启用订阅源',
                                        icon: source.enabled
                                            ? CupertinoIcons.pause_fill
                                            : CupertinoIcons.play_circle,
                                        onPressed: () =>
                                            Navigator.pop(menu, 'toggle'),
                                      ),
                                      GlassMenuItem(
                                        order: 4,
                                        label: '删除订阅源',
                                        icon: CupertinoIcons.delete,
                                        onPressed: () =>
                                            Navigator.pop(menu, 'remove'),
                                      ),
                                    ],
                                  ),
                                );
                                if (!mounted) return;
                                switch (action) {
                                  case 'top':
                                    await _top(source);
                                  case 'edit':
                                    await _edit(source);
                                  case 'login':
                                    await _login(source);
                                  case 'toggle':
                                    await _toggleEnabled(source);
                                  case 'remove':
                                    await _remove(source);
                                }
                              },
                            ),
                          ),
                        ),
                );
              },
            ),
    );
  }
}

enum _SubscriptionFilter {
  all('全部状态'),
  enabled('已启用'),
  disabled('已停用'),
  login('需要登录'),
  ungrouped('未分组');

  const _SubscriptionFilter(this.label);
  final String label;
}

/// Legado 的整页订阅源（singleUrl）和带 startHtml 的起始页：直接用网页视图打开，
/// 和 Legado 一样不解析文章列表。
class _SubscriptionWebPage extends StatefulWidget {
  const _SubscriptionWebPage({
    required this.source,
    required this.uri,
    this.startHtml,
    required this.reduceMotion,
  });

  final SubscriptionSource source;
  final Uri uri;
  final String? startHtml;
  final bool reduceMotion;

  @override
  State<_SubscriptionWebPage> createState() => _SubscriptionWebPageState();
}

class _SubscriptionWebPageState extends State<_SubscriptionWebPage> {
  InAppWebViewController? _controller;
  bool _loading = true;
  bool _firstLoad = true;
  bool _canGoBack = false;
  String? _error;

  Map<String, String> get _requestHeaders {
    final raw = widget.source.raw['header'];
    Object? decoded = raw;
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(raw);
      } on FormatException {
        decoded = null;
      }
    }
    if (decoded is! Map) return const {};
    return {
      for (final entry in decoded.entries)
        if (entry.value is String && '${entry.value}'.trim().isNotEmpty)
          '${entry.key}': '${entry.value}',
    };
  }

  String? get _userAgent {
    for (final entry in _requestHeaders.entries) {
      if (entry.key.toLowerCase() == 'user-agent') return entry.value;
    }
    return null;
  }

  String get _startStyle {
    final startStyle = '${widget.source.raw['startStyle'] ?? ''}';
    if (startStyle.trim().isNotEmpty) return startStyle;
    return '${widget.source.raw['style'] ?? ''}'.trim();
  }

  bool get _loadWithBaseUrl =>
      '${widget.source.raw['loadWithBaseUrl'] ?? ''}'.trim().toLowerCase() !=
      'false';

  InAppWebViewInitialData _startData() {
    var html = widget.startHtml ?? '';
    final startJs = '${widget.source.raw['startJs'] ?? ''}'.trim();
    if (startJs.isNotEmpty) {
      final script = '<script>$startJs</script>';
      final end = html.toLowerCase().lastIndexOf('</body>');
      html = end >= 0 ? html.replaceRange(end, end, script) : '$html$script';
    }
    final style = _startStyle;
    if (style.isNotEmpty) html = '<style>$style</style>$html';
    return InAppWebViewInitialData(
      data: html,
      mimeType: 'text/html',
      encoding: 'utf-8',
      baseUrl: WebUri(_loadWithBaseUrl ? widget.uri.toString() : 'about:blank'),
    );
  }

  Future<void> _goBack() async {
    final controller = _controller;
    if (controller != null && await controller.canGoBack()) {
      await controller.goBack();
      return;
    }
    if (mounted) Navigator.maybePop(context);
  }

  Future<void> _reload() async {
    final controller = _controller;
    if (controller == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    await controller.reload();
  }

  Future<void> _openExternal() async {
    final current = (await _controller?.getUrl())?.toString() ?? '';
    final target = subscriptionUri(current) ?? widget.uri;
    if (await launchUrl(target, mode: LaunchMode.externalApplication)) return;
    if (mounted) {
      showNovelFeedback(context, '打开浏览器失败', reduceMotion: widget.reduceMotion);
    }
  }

  Future<void> _syncHistory(InAppWebViewController controller) async {
    final canGoBack = await controller.canGoBack();
    if (!mounted || canGoBack == _canGoBack) return;
    setState(() => _canGoBack = canGoBack);
  }

  Widget _menu() => GlassMenuAnchor(
    child: Builder(
      builder: (anchor) => GlassIconButton(
        icon: CupertinoIcons.ellipsis,
        label: '订阅页面菜单',
        onPressed: () async {
          final action = await showGlassMenu<String>(
            context: anchor,
            reduceMotion: widget.reduceMotion,
            builder: (menu) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GlassMenuItem(
                  label: '刷新页面',
                  icon: CupertinoIcons.arrow_clockwise,
                  order: 1,
                  onPressed: () => Navigator.pop(menu, 'refresh'),
                ),
                GlassMenuItem(
                  label: '在浏览器中打开',
                  icon: CupertinoIcons.arrow_up_right,
                  order: 2,
                  onPressed: () => Navigator.pop(menu, 'external'),
                ),
              ],
            ),
          );
          if (!mounted || action == null) return;
          switch (action) {
            case 'refresh':
              await _reload();
            case 'external':
              await _openExternal();
          }
        },
      ),
    ),
  );

  InAppWebViewSettings get _settings => InAppWebViewSettings(
    javaScriptEnabled: true,
    domStorageEnabled: true,
    databaseEnabled: true,
    thirdPartyCookiesEnabled: true,
    mediaPlaybackRequiresUserGesture: false,
    useShouldOverrideUrlLoading: true,
    supportMultipleWindows: true,
    javaScriptCanOpenWindowsAutomatically: false,
    allowFileAccess: false,
    allowContentAccess: false,
    mixedContentMode: MixedContentMode.MIXED_CONTENT_COMPATIBILITY_MODE,
    builtInZoomControls: true,
    displayZoomControls: false,
    userAgent: _userAgent,
  );

  @override
  Widget build(BuildContext context) {
    final windowPadding = MediaQuery.paddingOf(context);
    final injectJs = '${widget.source.raw['injectJs'] ?? ''}'.trim();
    return PopScope(
      canPop: !_canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_goBack());
      },
      child: ArchiveFeaturePage(
        title: widget.source.title,
        code: 'SUBSCRIPTIONS / PAGE',
        onBack: _canGoBack ? () => unawaited(_goBack()) : null,
        actions: [_menu()],
        child: Padding(
          padding: EdgeInsets.only(
            top: windowPadding.top + FrostedHeader.toolbarHeight,
            bottom: windowPadding.bottom,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              InAppWebView(
                initialUrlRequest: widget.startHtml == null
                    ? URLRequest(
                        url: WebUri(widget.uri.toString()),
                        headers: _requestHeaders,
                      )
                    : null,
                initialData: widget.startHtml == null ? null : _startData(),
                initialSettings: _settings,
                onWebViewCreated: (controller) => _controller = controller,
                onLoadStart: (controller, url) {
                  if (mounted) {
                    setState(() {
                      _loading = true;
                      _error = null;
                    });
                  }
                },
                onLoadStop: (controller, url) async {
                  if (!mounted) return;
                  setState(() {
                    _loading = false;
                    _firstLoad = false;
                    _error = null;
                  });
                  await _syncHistory(controller);
                  if (injectJs.isEmpty) return;
                  try {
                    await controller.evaluateJavascript(source: injectJs);
                  } on Object {
                    // 注入脚本只增强页面交互，失败不影响页面本身。
                  }
                },
                onUpdateVisitedHistory: (controller, url, isReload) {
                  unawaited(_syncHistory(controller));
                },
                onReceivedError: (controller, request, error) {
                  if (request.isForMainFrame == false) return;
                  if (!mounted) return;
                  setState(() {
                    _loading = false;
                    _firstLoad = false;
                    _error = error.description.isEmpty
                        ? '网络连接失败'
                        : error.description;
                  });
                },
                shouldOverrideUrlLoading: (controller, action) async {
                  final uri = action.request.url;
                  if (uri == null) return NavigationActionPolicy.CANCEL;
                  final scheme = uri.scheme.toLowerCase();
                  if (scheme == 'http' ||
                      scheme == 'https' ||
                      scheme == 'about' ||
                      scheme == 'data' ||
                      scheme == 'blob' ||
                      scheme == 'javascript') {
                    return NavigationActionPolicy.ALLOW;
                  }
                  try {
                    await launchUrl(
                      Uri.parse(uri.toString()),
                      mode: LaunchMode.externalApplication,
                    );
                  } on Object {
                    // 不支持的协议直接忽略。
                  }
                  return NavigationActionPolicy.CANCEL;
                },
                onCreateWindow: (controller, action) async {
                  final request = action.request;
                  if (request.url == null) return false;
                  await controller.loadUrl(urlRequest: request);
                  return false;
                },
              ),
              if (_loading && _firstLoad)
                const Center(child: CupertinoActivityIndicator()),
              if (_error != null)
                ColoredBox(
                  color: Theme.of(context).colorScheme.surface,
                  child: ContentNotice(
                    icon: CupertinoIcons.exclamationmark_triangle,
                    title: '页面加载失败',
                    message: _error,
                    actionLabel: '重试',
                    onRetry: _loading ? null : _reload,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubscriptionArticlesPage extends StatefulWidget {
  const _SubscriptionArticlesPage({
    required this.uri,
    required this.title,
    required this.initialFeed,
    required this.legadoSource,
    required this.requestUrl,
    required this.reduceMotion,
    required this.repository,
  });

  final Uri uri;
  final String title;
  final SubscriptionFeed? initialFeed;
  final Map<String, dynamic>? legadoSource;
  final String requestUrl;
  final bool reduceMotion;
  final NovelRepository repository;

  @override
  State<_SubscriptionArticlesPage> createState() =>
      _SubscriptionArticlesPageState();
}

class _SubscriptionArticlesPageState extends State<_SubscriptionArticlesPage> {
  SubscriptionFeed? _feed;
  String? _nextPage;
  int _page = 1;
  final _visited = <String>{};
  bool _opening = false;
  String? _error;
  bool _loading = false;
  BookSourceTransport? _activeTransport;
  bool get _needsEngine =>
      widget.legadoSource != null &&
      usesLegadoSubscriptionEngine(widget.legadoSource!);

  /// Android 上所有订阅源都交给 Legado 引擎，请求头、Cookie、编码和 JS 规则
  /// 都和 Legado 保持一致；其他平台只在没有规则时退回内置 RSS 解析。
  bool get _useEngine => LocalPlatform.android && widget.legadoSource != null;

  BookSourceTransport get _transport {
    final repository = widget.repository;
    final remote = repository is OfflineNovelRepository
        ? repository.remote
        : repository;
    if (remote is LibrarySourcesRepository) return remote.bookSources.transport;
    if (remote is BookSourceRepository) return remote.transport;
    throw const FormatException('Android Legado 引擎不可用');
  }

  List<SubscriptionArticle> _articles = const [];

  @override
  void initState() {
    super.initState();
    _feed = widget.initialFeed;
    if (_feed != null) _articles = _feed!.articles;
    if (_feed == null) _refresh();
  }

  @override
  void dispose() {
    final transport = _activeTransport;
    if (transport != null) {
      unawaited(transport.removeTransientSource(widget.uri.toString()));
    }
    super.dispose();
  }

  Future<void> _refresh() => _loadArticles();

  Future<void> _loadArticles({bool more = false}) async {
    if (_loading || (more && _nextPage == null)) return;
    final page = more ? _page + 1 : 1;
    final requestUrl = more ? _nextPage! : widget.requestUrl;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_useEngine) {
        try {
          await _loadEngine(page, requestUrl, more: more);
          return;
        } on Object {
          if (_needsEngine) rethrow;
          // 原生引擎不可用时，普通 RSS 仍用内置解析兜底。
        }
      }
      if (_needsEngine) {
        throw const FormatException('此订阅源使用 Legado 规则，请在 Android 上打开');
      }
      final feed = await fetchSubscriptionFeed(widget.uri);
      if (!mounted) return;
      setState(() {
        _feed = feed;
        _articles = feed.articles;
        _nextPage = null;
      });
    } catch (error) {
      if (!mounted) return;
      final message = _feedError(error, '加载失败，请检查网络后重试');
      setState(() => _error = message);
      if (_feed != null) {
        showNovelFeedback(context, message, reduceMotion: widget.reduceMotion);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadEngine(
    int page,
    String requestUrl, {
    required bool more,
  }) async {
    final config = widget.legadoSource!;
    final transport = _transport;
    _activeTransport = transport;
    try {
      await transport.upsertTransientRssSource(config);
    } on Object {
      // 原生请求仍直接使用导入的 RSS 配置执行。
    }
    final response = await transport.loadRssArticles(
      sourceKey: widget.uri.toString(),
      requestUrl: requestUrl,
      rule: config,
      page: page,
    );
    final received = <SubscriptionArticle>[
      for (final value in response['articles'] as List? ?? const [])
        if (value is Map)
          (
            title: '${value['title'] ?? '未命名文章'}',
            summary: '${value['summary'] ?? ''}',
            image: '${value['image'] ?? ''}',
            published: '${value['published'] ?? ''}',
            link: _articleUri(value['link']),
          ),
    ];
    if (!mounted) return;
    setState(() {
      if (!more) _visited.clear();
      _visited.add(requestUrl);
      final seen = more ? _articles.toSet() : <SubscriptionArticle>{};
      final added = received.where(seen.add).toList();
      _articles = [...(more ? _articles : <SubscriptionArticle>[]), ...added];
      final next = response['nextPage'] as String?;
      final numbered =
          '${config['ruleNextPage'] ?? ''}'.trim().toUpperCase() == 'PAGE';
      _nextPage =
          added.isNotEmpty &&
              next != null &&
              (numbered || !_visited.contains(next))
          ? next
          : null;
      _page = page;
      _feed = (title: widget.title, articles: _articles);
    });
  }

  Future<void> _open(SubscriptionArticle article) async {
    final link = article.link;
    if (link == null || _opening) return;
    _opening = true;
    try {
      final config = widget.legadoSource;
      if (_useEngine && '${config?['ruleContent'] ?? ''}'.trim().isNotEmpty) {
        final response = await _transport.loadRssArticleContent(
          sourceKey: widget.uri.toString(),
          url: link.toString(),
          title: article.title,
          rule: config!,
        );
        final content = response['content'] as String? ?? '';
        if (content.trim().isEmpty) throw const FormatException('正文规则没有匹配到内容');
        final base = _articleUri(response['url']) ?? link;
        if (!mounted) return;
        await showJellySheet<void>(
          context: context,
          reduceMotion: widget.reduceMotion,
          size: ArchiveSheetSize.large,
          builder: (sheet) => Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ArchiveSection(
                  title: article.title,
                  code: 'SUBSCRIPTIONS / ARTICLE',
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: InAppWebView(
                    initialData: InAppWebViewInitialData(
                      data:
                          '<meta name="viewport" content="width=device-width, initial-scale=1">$content',
                      baseUrl: WebUri(base.toString()),
                    ),
                    initialSettings: InAppWebViewSettings(
                      useShouldOverrideUrlLoading: true,
                      javaScriptEnabled: false,
                      incognito: true,
                      allowFileAccess: false,
                      allowContentAccess: false,
                      javaScriptCanOpenWindowsAutomatically: false,
                      thirdPartyCookiesEnabled: false,
                    ),
                    shouldOverrideUrlLoading: (_, _) async =>
                        NavigationActionPolicy.CANCEL,
                  ),
                ),
                const SizedBox(height: 12),
                GlassTextButton(
                  fullWidth: true,
                  onPressed: () => Navigator.pop(sheet),
                  child: const AppText('完成阅读'),
                ),
              ],
            ),
          ),
        );
        return;
      }
      if (await launchUrl(link, mode: LaunchMode.externalApplication)) return;
      if (mounted) {
        showNovelFeedback(context, '打开原文失败', reduceMotion: widget.reduceMotion);
      }
    } catch (error) {
      if (mounted) {
        showNovelFeedback(
          context,
          _feedError(error, '打开原文失败'),
          reduceMotion: widget.reduceMotion,
        );
      }
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final articles = _articles;
    return ArchiveFeaturePage(
      title: _feed?.title ?? widget.title,
      code: 'SUBSCRIPTIONS / ARTICLES',
      actions: [
        _pageMenu(
          '文章菜单',
          '刷新文章',
          CupertinoIcons.arrow_clockwise,
          widget.reduceMotion,
          _loading ? null : _refresh,
        ),
      ],
      child: Padding(
        padding: featurePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_feed != null) ...[
              _RowDetail(text: _loading ? '正在刷新…' : '${articles.length} 篇文章'),
              const SizedBox(height: 14),
            ],
            Expanded(
              child: _loading && _feed == null
                  ? const Center(child: CupertinoActivityIndicator())
                  : articles.isEmpty
                  ? ContentNotice(
                      icon: CupertinoIcons.doc_text,
                      title: _error == null ? '暂无文章' : '订阅源加载失败',
                      message: _error,
                      actionLabel: _error == null ? '刷新文章' : '重试',
                      onRetry: _loading ? null : _refresh,
                    )
                  : ListView.separated(
                      padding: EdgeInsets.zero,
                      itemCount: articles.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (_, index) {
                        final article = articles[index];
                        final link = article.link;
                        return _SubscriptionRow(
                          title: article.title,
                          detail: article.published.isEmpty
                              ? article.summary
                              : '${article.published} · ${article.summary}',
                          onTap: link == null ? null : () => _open(article),
                        );
                      },
                    ),
            ),
            if (_useEngine && _nextPage != null) ...[
              const SizedBox(height: 14),
              GlassTextButton(
                onPressed: _loading ? null : () => _loadArticles(more: true),
                child: AppText(_loading ? '正在加载…' : '加载更多文章'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Uri? _articleUri(Object? value) {
  if (value is! String || subscriptionUri(value) == null) return null;
  return Uri.tryParse(value.trim());
}

String _feedError(Object error, String fallback) => switch (error) {
  FormatException(:final message) => message,
  TimeoutException() => '订阅源请求超时，请重试',
  _ => fallback,
};

Widget _pageMenu(
  String label,
  String action,
  IconData icon,
  bool reduceMotion,
  VoidCallback? onSelect,
) => GlassMenuAnchor(
  child: Builder(
    builder: (anchor) => GlassIconButton(
      icon: CupertinoIcons.ellipsis,
      label: label,
      onPressed: onSelect == null
          ? null
          : () async {
              if (await _menu(anchor, action, icon, reduceMotion) &&
                  anchor.mounted) {
                onSelect();
              }
            },
    ),
  ),
);

Future<bool> _menu(
  BuildContext context,
  String label,
  IconData icon,
  bool reduceMotion,
) async =>
    await showGlassMenu<bool>(
      context: context,
      reduceMotion: reduceMotion,
      builder: (menu) => GlassMenuItem(
        label: label,
        icon: icon,
        onPressed: () => Navigator.pop(menu, true),
      ),
    ) ??
    false;

class _SubscriptionRow extends StatelessWidget {
  const _SubscriptionRow({
    required this.title,
    required this.detail,
    this.onTap,
    this.trailing,
  });

  final String title, detail;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ContentPanel(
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
                style: appListTitleStyle(context),
              ),
              if (detail.isNotEmpty) ...[
                const SizedBox(height: 4),
                _RowDetail(text: detail),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    ),
  );
}

class _RowDetail extends StatelessWidget {
  const _RowDetail({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => AppText(
    text,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: appListDetailStyle(context),
  );
}
