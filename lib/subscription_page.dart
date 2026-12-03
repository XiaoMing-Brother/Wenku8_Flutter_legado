import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_interactions.dart';
import 'app_search_field.dart';
import 'app_ui.dart';
import 'book_documents.dart';
import 'feature_pages.dart';
import 'local_platform.dart';
import 'offline_repository.dart';
import 'book_sources/book_source.dart';
import 'book_sources/library_sources_repository.dart';
import 'subscription_feed.dart';
import 'book_sources/book_source_transport.dart';
import 'subscription_import.dart';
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
  static const _key = 'subscription.sources.v1';
  final _search = TextEditingController();
  final _feeds = <Uri, SubscriptionFeed>{};
  final _definitions = <Uri, Map<String, dynamic>>{};
  final _preferences = SharedPreferencesAsync();
  Map<Uri, String>? _sources;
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
      final raw = await _preferences.getString(_key);
      final decoded = raw == null ? <String, dynamic>{} : jsonDecode(raw);
      final entries = decoded is Map<String, dynamic>
          ? decoded
          : decoded is List
          ? <String, dynamic>{
              for (final row in decoded.whereType<Map>())
                '${row['uri'] ?? ''}': row,
            }
          : throw const FormatException('订阅数据格式错误');
      if (!mounted) return;
      setState(() {
        _definitions.clear();
        _sources = {};
        for (final entry in entries.entries) {
          final row = entry.value is Map<String, dynamic>
              ? entry.value as Map<String, dynamic>
              : {'uri': entry.key, 'title': entry.value};
          final address = row['uri'] is String
              ? row['uri'] as String
              : entry.key;
          final uri = subscriptionUri(address);
          if (uri == null) continue;
          _sources![uri] = row['title'] is String
              ? row['title'] as String
              : uri.host;
          if (row['legadoSource'] is Map<String, dynamic>) {
            _definitions[uri] = row['legadoSource'] as Map<String, dynamic>;
          }
        }
      });
    } catch (_) {
      if (mounted) setState(() => _sources = null);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save(
    Map<Uri, String> next, {
    Map<Uri, Map<String, dynamic>>? imported,
  }) async {
    final definitions = {..._definitions, ...?imported};
    await _preferences.setString(
      _key,
      jsonEncode({
        for (final entry in next.entries)
          entry.key.toString(): {
            'uri': entry.key.toString(),
            'title': entry.value,
            'legadoSource': ?definitions[entry.key],
          },
      }),
    );
    if (mounted) {
      setState(() {
        _sources = next;
        _definitions
          ..clear()
          ..addEntries(
            definitions.entries.where((entry) => next.containsKey(entry.key)),
          );
      });
    }
  }

  void _feedback(String message) =>
      showNovelFeedback(context, message, reduceMotion: widget.reduceMotion);

  Future<void> _add() async {
    if (_busy || _sources == null) return;
    final form = GlobalKey<FormState>();
    final uri = await showJellySheet<Uri>(
      context: context,
      reduceMotion: widget.reduceMotion,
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
                    labelText: 'RSS 或 Atom 地址',
                    hintText: 'https://example.com/feed.xml',
                  ),
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  validator: (value) {
                    final uri = subscriptionUri(value ?? '');
                    if (uri == null) return '请输入有效的 HTTP 或 HTTPS 订阅地址';
                    if (_sources!.containsKey(uri)) return '已添加此订阅源';
                    return null;
                  },
                  onFieldSubmitted: (_) => submit(),
                  onSaved: (value) =>
                      Navigator.pop(sheet, subscriptionUri(value!)),
                ),
                const SizedBox(height: 20),
                GlassTextButton(
                  onPressed: submit,
                  child: const AppText('添加订阅源'),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || uri == null || _busy) return;
    setState(() => _busy = true);
    try {
      final feed = await fetchSubscriptionFeed(uri);
      if (!mounted) return;
      await _save({..._sources!, uri: feed.title});
      if (!mounted) return;
      _feeds[uri] = feed;
      _search.clear();
      _feedback('已添加订阅源');
    } catch (error) {
      if (mounted) _feedback(_feedError(error, '添加订阅源失败，请检查网络和地址后重试'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 编辑订阅源名称与分组；分组写在 Legado 订阅源的 `sourceGroup` 上。
  Future<void> _edit(Uri uri, String title) async {
    if (_busy) return;
    final config = _definitions[uri];
    final nameController = TextEditingController(text: title);
    final groupController = TextEditingController(
      text: config == null ? '' : _groupOf(config),
    );
    final result = await showJellySheet<(String, String)>(
      context: context,
      reduceMotion: widget.reduceMotion,
      heightFactor: .52,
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
              placeholder: '分组（可留空）',
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            const SizedBox(height: 10),
            _RowDetail(text: uri.toString()),
            const Spacer(),
            GlassTextButton(
              key: const ValueKey('subscription-edit-save'),
              onPressed: () => Navigator.pop(
                sheet,
                (nameController.text.trim(), groupController.text.trim()),
              ),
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
    final sources = _sources;
    if (sources == null) return;
    await _save(
      {...sources, uri: name.isEmpty ? title : name},
      imported: {
        if (config != null) uri: {...config, 'sourceGroup': group},
      },
    );
  }

  Future<void> _remove(Uri uri, String title) async {
    if (_busy) return;
    final confirmed = await confirmNovelAction(
      context,
      title: '删除订阅源？',
      message: '「$title」会从本机的订阅列表移除，原网站文章和本机书架会保留。如需再次查看，请重新添加订阅地址。',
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
          if (_definitions.containsKey(uri)) {
            final remote = (widget.repository as OfflineNovelRepository).remote;
            final transport = remote is LibrarySourcesRepository
                ? remote.bookSources.transport
                : (remote as BookSourceRepository).transport;
            await transport.removeTransientSource(uri.toString());
          }
        } on Object {
          // 已打开的阅读页会在页面销毁时清理运行态源。
        }
      }
      await _save({..._sources!}..remove(uri));
      _feeds.remove(uri);
      if (mounted) _feedback('已删除订阅源');
    } catch (_) {
      if (mounted) _feedback('删除订阅源失败，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<List<({String title, String url})>> _loadCategories(
    Uri uri,
    Map<String, dynamic> definition,
    String title,
  ) async {
    final configured = legadoSubscriptionCategories(
      '${definition['sortUrl'] ?? ''}',
    );
    if (configured.isNotEmpty ||
        '${definition['sortUrl'] ?? ''}'.trim().isEmpty) {
      return configured;
    }
    if (!LocalPlatform.android || _sourceLibrary == null) {
      _feedback('该订阅源的动态分类需要 Android Legado 引擎');
      return const [];
    }
    try {
      final library = _sourceLibrary!;
      final transport = library.transport;
      await transport.upsertTransientRssSource(definition);
      final source = BookSource.forRss(definition);
      final login = await library.loginInfo(source);
      final auth = login;
      if (auth.needsWebLogin) {
        if (auth.hasWebLoginUrl) {
          final result = await library.webLogin(source, url: auth.loginUrl);
          if (result == null) return const [];
        } else {
          _feedback('该订阅源使用脚本网页登录，请在 Legado 中完成登录');
          return const [];
        }
      } else if (auth.fields.isNotEmpty) {
        final values = await _loginForm(auth, source);
        if (values == null) return const [];
        final result = await library.login(source, values);
        if (result.needsWebLogin) {
          if (!result.hasWebLoginUrl) {
            _feedback('该订阅源需要脚本网页登录，请在 Legado 中完成登录');
            return const [];
          }
          final completed = await library.webLogin(
            source,
            url: result.loginUrl,
          );
          if (completed == null) return const [];
        }
      }
      final value = await transport.loadRssCategories(
        sourceKey: uri.toString(),
        requestUrl: '${definition['sortUrl']}',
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

  Future<Map<String, String>?> _loginForm(
    BookSourceLoginState state,
    BookSource source,
  ) async {
    final controllers = <String, TextEditingController>{
      for (final field in state.fields.where((field) => !field.isButton))
        field.name: TextEditingController(
          text: state.values[field.name] ?? field.defaultValue,
        ),
    };
    try {
      return await showJellySheet<Map<String, String>>(
        context: context,
        reduceMotion: widget.reduceMotion,
        heightFactor: .82,
        builder: (sheet) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ArchiveSection(
                title: '订阅源登录',
                code: 'SUBSCRIPTIONS / LOGIN',
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView.separated(
                  itemCount: state.fields.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (_, index) {
                    final field = state.fields[index];
                    final controller = controllers[field.name];
                    if (field.isButton) return const SizedBox.shrink();
                    if (field.isSelect && field.chars.isNotEmpty) {
                      return DropdownButtonFormField<String>(
                        initialValue: field.chars.contains(controller!.text)
                            ? controller.text
                            : field.chars.first,
                        decoration: InputDecoration(labelText: field.title),
                        items: [
                          for (final value in field.chars)
                            DropdownMenuItem(value: value, child: Text(value)),
                        ],
                        onChanged: (value) => controller.text = value ?? '',
                      );
                    }
                    if (field.isToggle) {
                      return StatefulBuilder(
                        builder: (context, refresh) {
                          final enabled =
                              controller!.text == 'true' ||
                              controller.text == '1';
                          return SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: Text(field.title),
                            value: enabled,
                            onChanged: (value) =>
                                refresh(() => controller.text = '$value'),
                          );
                        },
                      );
                    }
                    return TextField(
                      controller: controller,
                      obscureText: field.isPassword,
                      decoration: InputDecoration(labelText: field.title),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              GlassTextButton(
                onPressed: () async {
                  final values = {
                    for (final entry in controllers.entries)
                      entry.key: entry.value.text,
                  };
                  for (final button in state.fields.where(
                    (field) => field.isButton && field.action.isNotEmpty,
                  )) {
                    final action = await _sourceLibrary!.loginAction(
                      source,
                      button.action,
                      values: values,
                    );
                    if (action.openUrl.startsWith('http://') ||
                        action.openUrl.startsWith('https://')) {
                      final completed = await _sourceLibrary!.webLogin(
                        source,
                        url: action.openUrl,
                      );
                      if (completed != null && sheet.mounted) {
                        Navigator.pop(sheet, values);
                      }
                    } else if (action.fields.isNotEmpty) {
                      if (sheet.mounted) Navigator.pop(sheet, action.values);
                    } else {
                      values.addAll(action.values);
                    }
                  }
                  if (sheet.mounted) Navigator.pop(sheet, values);
                },
                child: const AppText('登录'),
              ),
            ],
          ),
        ),
      );
    } finally {
      for (final controller in controllers.values) {
        controller.dispose();
      }
    }
  }

  Future<void> _openSubscription(Uri uri, String title) async {
    if (_busy) return;
    final legacy = _definitions[uri];
    final categories = legacy == null
        ? const <({String title, String url})>[]
        : await _loadCategories(uri, legacy, title);
    if (!mounted) return;
    var requestUrl = '${legacy?['sourceUrl'] ?? uri}';
    if (categories.length == 1) {
      requestUrl = categories.single.url;
    } else if (categories.isNotEmpty) {
      final selected = await showJellySheet<String>(
        context: context,
        reduceMotion: widget.reduceMotion,
        heightFactor: .65,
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
        title: title,
        initialFeed: _feeds.remove(uri),
        legadoSource: legacy,
        requestUrl: requestUrl,
        reduceMotion: widget.reduceMotion,
        repository: widget.repository,
      ),
      reduceMotion: widget.reduceMotion,
    );
  }

  Future<void> _importLegado() async {
    if (_busy || _sources == null) return;
    setState(() => _busy = true);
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
      final result = parseLegadoSubscriptions(text, _sources!.keys);
      final confirmed = await showJellySheet<bool>(
        context: context,
        reduceMotion: widget.reduceMotion,
        heightFactor: .7,
        builder: (sheet) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ArchiveSection(
                title: '导入 Legado 订阅源',
                code: 'SUBSCRIPTIONS / IMPORT',
              ),
              const SizedBox(height: 12),
              AppText(
                '${result.sources.length} 个可导入 · ${result.skipped.length} 个跳过',
              ),
              const SizedBox(height: 8),
              const _RowDetail(
                text: 'Legado 已存储的分组和订阅配置会保存在本机。暂不支持的规则仍会保留，后续兼容时无需重新导入。',
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView.separated(
                  padding: EdgeInsets.zero,
                  itemCount: result.sources.length + result.skipped.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (context, index) {
                    if (index < result.skipped.length) {
                      final item = result.skipped[index];
                      return _SubscriptionRow(
                        title: item.name,
                        detail: item.reason,
                      );
                    }
                    final source = result.sources.elementAt(
                      index - result.skipped.length,
                    );
                    return _SubscriptionRow(
                      title: source.title,
                      detail: source.group.isEmpty
                          ? source.uri.host
                          : '${source.group} · ${source.uri.host}',
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              GlassTextButton(
                onPressed: () =>
                    Navigator.pop(sheet, result.sources.isEmpty ? null : true),
                child: AppText(
                  result.sources.isEmpty
                      ? '关闭'
                      : '导入 ${result.sources.length} 个订阅源',
                ),
              ),
            ],
          ),
        ),
      );
      if (!mounted || confirmed != true) return;
      await _save(
        {
          ..._sources!,
          for (final source in result.sources) source.uri: source.title,
        },
        imported: {
          for (final source in result.sources) source.uri: source.config,
        },
      );
      if (mounted) {
        setState(_search.clear);
        _feedback('已导入 ${result.sources.length} 个订阅源');
      }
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
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importLegadoSource() async {
    final repository = _sourceRepository;
    if (_busy || _sources == null || repository == null) return;
    setState(() => _busy = true);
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
      final text = utf8.decode(await file.readAsBytes());
      final result = parseLegadoSubscriptions(text, _sources!.keys);
      if (!mounted || result.sources.isEmpty) {
        if (mounted) _feedback('文件中没有新的可导入订阅源');
        return;
      }
      final imported = await showJellySheet<bool>(
        context: context,
        reduceMotion: widget.reduceMotion,
        heightFactor: .75,
        builder: (sheet) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ArchiveSection(
                title: '导入 Legado 配置',
                code: 'SUBSCRIPTIONS / CONFIGURATION',
              ),
              const SizedBox(height: 12),
              AppText('${result.sources.length} 个新订阅源，原始规则会保存在本机。导入后无需重复选择文件。'),
              const SizedBox(height: 14),
              Expanded(
                child: ListView.separated(
                  itemCount: result.sources.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (_, index) {
                    final source = result.sources[index];
                    return _SubscriptionRow(
                      title: source.title,
                      detail: source.group.isEmpty
                          ? source.uri.host
                          : '${source.group} · ${source.uri.host}',
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              GlassTextButton(
                onPressed: () => Navigator.pop(sheet, true),
                child: AppText('导入 ${result.sources.length} 个订阅源'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || imported != true) return;
      final updated = {..._sources!};
      final definitions = <Uri, Map<String, dynamic>>{};
      for (final source in result.sources) {
        updated[source.uri] = source.title;
        definitions[source.uri] = source.config;
      }
      await repository.importSources(text);
      await _save(updated, imported: definitions);
      if (mounted) _feedback('已导入订阅配置');
    } catch (error) {
      if (mounted) _feedback(_feedError(error, '导入订阅配置失败'));
    } finally {
      if (selected != null) {
        try {
          await documents.releaseBooks([selected]);
        } catch (_) {
          // 选择器临时文件由文件选择流程负责清理。
        }
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final sources = _sources;
    final visible =
        sources?.entries
            .where(
              (entry) =>
                  entry.value.toLowerCase().contains(query) ||
                  entry.key.host.contains(query),
            )
            .toList() ??
        [];
    return ArchiveFeaturePage(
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
                              label: '添加订阅源',
                              icon: CupertinoIcons.add,
                              onPressed: () => Navigator.pop(menu, 'add'),
                            ),
                            GlassMenuItem(
                              label: '导入 Legado 订阅源',
                              icon: CupertinoIcons.folder,
                              order: 1,
                              onPressed: () => Navigator.pop(menu, 'import'),
                            ),
                            GlassMenuItem(
                              label: '导入 Legado 配置',
                              icon: CupertinoIcons.square_arrow_down,
                              order: 2,
                              onPressed: () =>
                                  Navigator.pop(menu, 'source-import'),
                            ),
                          ],
                        ),
                      );
                      if (!mounted) return;
                      if (action == 'add') await _add();
                      if (action == 'import') await _importLegado();
                      if (action == 'source-import') {
                        await _importLegadoSource();
                      }
                    },
            ),
          ),
        ),
      ],
      child: Padding(
        padding: featurePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (sources != null) ...[
              AppSearchField(
                controller: _search,
                hint: '搜索订阅源',
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              _RowDetail(text: _busy ? '正在处理订阅源…' : '${visible.length} 个订阅源'),
              const SizedBox(height: 14),
            ],
            Expanded(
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
                  ? ContentNotice(
                      icon: query.isEmpty
                          ? CupertinoIcons.antenna_radiowaves_left_right
                          : CupertinoIcons.search,
                      title: query.isEmpty ? '还没有订阅源' : '未找到订阅源',
                      message: query.isEmpty
                          ? '添加 RSS 或 Atom 地址后即可查看文章。'
                          : null,
                      actionLabel: query.isEmpty ? '添加订阅源' : '清除搜索',
                      onRetry: query.isEmpty
                          ? (_busy ? null : _add)
                          : () => setState(_search.clear),
                    )
                  : ListView.separated(
                      padding: EdgeInsets.zero,
                      itemCount: visible.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        final MapEntry(key: uri, value: title) = visible[index];
                        return _SubscriptionRow(
                          title: title,
                          detail:
                              _definitions[uri] == null ||
                                  _groupOf(_definitions[uri]!).isEmpty
                              ? uri.host
                              : '${_groupOf(_definitions[uri]!)} · ${uri.host}',
                          onTap: () => _openSubscription(uri, title),
                          trailing: _busy
                              ? null
                              : GlassMenuAnchor(
                                  child: Builder(
                                    builder: (anchor) => CompactRowMenuButton(
                                      label: '订阅源操作',
                                      onPressed: () async {
                                        final action = await showGlassMenu<
                                          String
                                        >(
                                          context: anchor,
                                          reduceMotion: widget.reduceMotion,
                                          builder: (menu) => Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              GlassMenuItem(
                                                label: '编辑名称与分组',
                                                icon: CupertinoIcons.pencil,
                                                onPressed: () => Navigator.pop(
                                                  menu,
                                                  'edit',
                                                ),
                                              ),
                                              GlassMenuItem(
                                                order: 1,
                                                label: '删除订阅源',
                                                icon: CupertinoIcons.delete,
                                                onPressed: () => Navigator.pop(
                                                  menu,
                                                  'remove',
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (!mounted) return;
                                        if (action == 'edit') {
                                          await _edit(uri, title);
                                        } else if (action == 'remove') {
                                          await _remove(uri, title);
                                        }
                                      },
                                    ),
                                  ),
                                ),
                        );
                      },
                    ),
            ),
          ],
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
  bool get _legacy =>
      widget.legadoSource != null &&
      usesLegadoSubscriptionEngine(widget.legadoSource!);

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
      if (_legacy) {
        if (!LocalPlatform.android) {
          throw const FormatException('此订阅源使用 Legado 规则，请在 Android 上打开');
        }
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
          _articles = [
            ...(more ? _articles : <SubscriptionArticle>[]),
            ...added,
          ];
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
      } else {
        final feed = await fetchSubscriptionFeed(widget.uri);
        if (!mounted) return;
        setState(() {
          _feed = feed;
          _articles = feed.articles;
          _nextPage = null;
        });
      }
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

  Future<void> _open(SubscriptionArticle article) async {
    final link = article.link;
    if (link == null || _opening) return;
    _opening = true;
    try {
      final config = widget.legadoSource;
      if (_legacy &&
          LocalPlatform.android &&
          '${config?['ruleContent'] ?? ''}'.trim().isNotEmpty) {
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
          heightFactor: .86,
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
            if (_legacy && _nextPage != null) ...[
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
                style: const TextStyle(fontWeight: FontWeight.w600),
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

String _groupOf(Map<String, dynamic> source) => source['sourceGroup'] is String
    ? (source['sourceGroup'] as String).trim()
    : '';

class _RowDetail extends StatelessWidget {
  const _RowDetail({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => AppText(
    text,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontSize: 12,
      height: 1.4,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}
