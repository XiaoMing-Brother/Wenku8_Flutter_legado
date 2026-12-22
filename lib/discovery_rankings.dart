import 'dart:convert';
import 'book_sources/book_source.dart';
import 'book_sources/book_sources_page.dart' show BookSourceRankingPage;
import 'library_source_access.dart';
import 'app_interactions.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_palette.dart';
import 'app_search_field.dart';
import 'app_ui.dart';
import 'book_sources/fanqie_library_categories.dart';
import 'catalog.dart';
import 'dock_layout.dart';
import 'feature_pages.dart';
import 'library_state.dart';
import 'official_books.dart';
import 'pages.dart' show openDetail, openInSourceSearch;
import 'ui_skin.dart';

/// 发现页直接请求起点/番茄官网榜单接口，不经过书源规则，也不要求导入书源。
class DiscoveryRankingsPage extends StatefulWidget {
  const DiscoveryRankingsPage({
    super.key,
    required this.state,
    required this.repository,
    required this.onSearch,
    this.showHeader = true,
    this.compactMainPageControls = false,
    this.scrollController,
  });

  final LibraryState state;
  final NovelRepository repository;
  final VoidCallback onSearch;
  final bool showHeader;
  final bool compactMainPageControls;
  final ScrollController? scrollController;

  Widget buildHeader(BuildContext context) => Row(
    children: [
      const Expanded(
        child: ArchiveMasthead(title: '发现', code: 'DISCOVERY / BOOKS'),
      ),
      GlassIconButton(
        key: const ValueKey('discovery-search'),
        icon: CupertinoIcons.search,
        label: '搜索书籍',
        onPressed: onSearch,
      ),
    ],
  );

  @override
  State<DiscoveryRankingsPage> createState() => DiscoveryRankingsPageState();
}

class DiscoveryRankingsPageState extends State<DiscoveryRankingsPage> {
  late final _scrollController = widget.scrollController ?? ScrollController();
  late final _ownsScrollController = widget.scrollController == null;
  OfficialSite _site = OfficialSite.qidian;
  String _rankingId = officialRankings.first.id;
  String _qidianCategoryId = '';
  String _fanqieCategoryId = '1141';
  String _qimaoCategoryId = '';
  bool _fanqieLibrary = false;
  String _fanqieLibraryGender = '-1';
  String _fanqieLibraryCategoryId = '';
  List<Novel> _items = const [];
  Object? _error;
  int _page = 0;
  bool _hasMore = false;
  bool _loading = false;
  bool _loaded = false;
  int _generation = 0;
  final _firstPages =
      <String, ({DateTime saved, OfficialRankingPage result})>{};
  // 番茄官方榜单目录（动态，来自 core）；不再使用写死的旧榜单兜底。
  List<OfficialRanking> _fanqieBoards = const [];
  List<OfficialCategory> _fanqieCoreCategories = const [];
  bool _fanqieCoreLoading = false;
  bool _fanqieCatalogUnavailable = false;
  Future<void>? _fanqieCoreFuture;

  List<OfficialRanking> get _rankings {
    if (_site == OfficialSite.fanqie && !_fanqieLibrary) {
      return _fanqieBoards;
    }
    return officialRankings.where((item) => item.site == _site).toList();
  }

  OfficialRanking? get _ranking {
    final rankings = _rankings;
    for (final item in rankings) {
      if (item.id == _rankingId) {
        return _rankingWithCategory(item);
      }
    }
    if (rankings.isEmpty) return null;
    return _rankingWithCategory(rankings.first);
  }

  String get _contentKey {
    if (_site == OfficialSite.fanqie && _fanqieLibrary) {
      return 'fanqie-library-$_fanqieLibraryGender-'
          '$_fanqieLibraryCategoryId';
    }
    final ranking = _ranking;
    if (ranking == null) return '${_site.name}-empty';
    return '${ranking.id}-${ranking.categoryId ?? ''}';
  }

  String get _fanqieLibraryCategoryName {
    for (final category in fanqieLibraryCategories) {
      if (category.id == _fanqieLibraryCategoryId) return category.name;
    }
    return '';
  }

  Set<String> _fanqieChannelCategoryIds(String gender) {
    for (final channel in fanqieLibraryChannels) {
      if (channel.gender == gender) return channel.categoryIds;
    }
    return const {};
  }

  OfficialRanking _rankingWithCategory(OfficialRanking item) {
    return switch (item.site) {
      OfficialSite.qidian => item.copyWith(categoryId: _qidianCategoryId),
      OfficialSite.fanqie => item.copyWith(categoryId: _fanqieCategoryId),
      OfficialSite.qimao => item.copyWith(
        categoryId: _qimaoCategoryId,
        clearCategoryId: item.kind == 'new' || _qimaoCategoryId.isEmpty,
      ),
      OfficialSite.shuqi => item,
      OfficialSite.jinjiang => item,
    };
  }

  List<OfficialCategory> get _categories {
    final ranking = _ranking;
    if (ranking == null) return const [];
    return switch (_site) {
      OfficialSite.qidian => qidianCategories,
      OfficialSite.fanqie => _fanqieCoreCategories,
      OfficialSite.qimao =>
        ranking.kind == 'new'
            ? const []
            : ranking.gender == 'girl'
            ? qimaoFemaleCategories
            : qimaoMaleCategories,
      OfficialSite.shuqi => const [],
      OfficialSite.jinjiang => const [],
    };
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    unawaited(_load(reset: true));
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    if (_ownsScrollController) _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_hasMore || _loading || _error != null) return;
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (!position.hasContentDimensions || position.extentAfter > 480) return;
    unawaited(_load(reset: false));
  }

  Future<void> _load({required bool reset, bool refresh = false}) async {
    final generation = ++_generation;
    final library = _site == OfficialSite.fanqie && _fanqieLibrary;
    final ranking = _ranking;
    final page = reset ? 1 : _page + 1;
    final key = _contentKey;
    if (reset && _scrollController.hasClients && _scrollController.offset > 0) {
      _scrollController.jumpTo(0);
    }
    if (!library && ranking == null) {
      setState(() {
        _loading = false;
        _loaded = true;
        _items = const [];
        _error = null;
        _page = 0;
        _hasMore = false;
      });
      return;
    }
    final cached = reset && !refresh ? _firstPages[key] : null;
    setState(() {
      _loading = true;
      if (reset) {
        _items = const [];
        _error = null;
        _page = 0;
        _hasMore = false;
        _loaded = false;
      }
    });
    try {
      final fromCache =
          cached != null &&
          DateTime.now().difference(cached.saved) < const Duration(minutes: 5);
      final result = fromCache
          ? cached.result
          : library
          ? await OfficialBookService.fanqieLibrary(
              gender: _fanqieLibraryGender,
              categoryId: _fanqieLibraryCategoryId.isEmpty
                  ? '-1'
                  : _fanqieLibraryCategoryId,
              categoryName: _fanqieLibraryCategoryName,
              page: page,
            )
          : await OfficialBookService.ranking(ranking!, page);
      if (!mounted || generation != _generation) return;
      if (reset && !fromCache) {
        _firstPages.remove(key);
        if (result.books.isNotEmpty) {
          _firstPages[key] = (saved: DateTime.now(), result: result);
        }
        if (_firstPages.length > 24) _firstPages.remove(_firstPages.keys.first);
      }
      final ids = {
        if (!reset)
          for (final book in _items) book.id,
      };
      final next = [
        for (final book in result.books)
          if (book.title.trim().isNotEmpty &&
              ids.add(OfficialBookService.idFor(book)))
            book.toNovel(),
      ];
      final items = [if (!reset) ..._items, ...next];
      setState(() {
        _items = List.unmodifiable(items);
        _page = page;
        _hasMore = next.isNotEmpty && result.hasMore;
        _loaded = true;
        _error = null;
      });
    } on Object catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() => _error = error);
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  String _formatGridWordCount(int? value) {
    if (value == null || value <= 0) return '';
    if (value >= 10000) {
      final text = (value / 10000)
          .toStringAsFixed(2)
          .replaceFirst(RegExp(r'0+$'), '')
          .replaceFirst(RegExp(r'\.$'), '');
      return '$text万字';
    }
    return '$value字';
  }

  String _bookMeta(Novel book) {
    final parts = <String>[
      if (book.genre.trim().isNotEmpty) book.genre.trim(),
      if (_formatGridWordCount(book.wordCount).isNotEmpty)
        _formatGridWordCount(book.wordCount),
    ];
    return parts.join(' · ');
  }

  Future<void> _selectSite(OfficialSite site) async {
    if (site == _site) return;
    OfficialRanking? first;
    for (final item in officialRankings) {
      if (item.site == site) {
        first = item;
        break;
      }
    }
    final waitFanqieCatalog =
        site == OfficialSite.fanqie && _fanqieBoards.isEmpty;
    setState(() {
      _site = site;
      _rankingId = first?.id ?? '';
      if (site == OfficialSite.qidian) {
        _qidianCategoryId = '';
      } else if (site == OfficialSite.fanqie) {
        _fanqieCategoryId = '';
        _fanqieLibrary = false;
        _fanqieLibraryGender = '-1';
        _fanqieLibraryCategoryId = '';
      } else if (site == OfficialSite.qimao) {
        _qimaoCategoryId = '';
      }
      _items = const [];
      _error = null;
      _page = 0;
      _hasMore = false;
      _loaded = false;
      if (waitFanqieCatalog) _loading = true;
    });
    if (site == OfficialSite.fanqie) {
      if (waitFanqieCatalog) await _ensureFanqieCore();
      if (!mounted || _site != site) return;
      setState(_syncFanqieRankingSelection);
    }
    await _load(reset: true);
  }

  Future<void> _selectRanking(OfficialRanking ranking) async {
    if (ranking.id == _rankingId && (_loaded || _loading)) return;
    final genderChanged =
        ranking.site == OfficialSite.qimao &&
        ranking.gender != _ranking?.gender;
    setState(() {
      _rankingId = ranking.id;
      if (ranking.site == OfficialSite.qidian) {
        _qidianCategoryId = '';
      } else if (genderChanged) {
        _qimaoCategoryId = '';
      }
    });
    await _load(reset: true);
  }

  Future<void> _selectCategory(OfficialCategory category) async {
    final current = switch (_site) {
      OfficialSite.qidian => _qidianCategoryId,
      OfficialSite.fanqie => _fanqieCategoryId,
      OfficialSite.qimao => _qimaoCategoryId,
      OfficialSite.shuqi => '',
      OfficialSite.jinjiang => '',
    };
    if (category.id == current && (_loaded || _loading)) return;
    setState(() {
      if (_site == OfficialSite.qidian) {
        _qidianCategoryId = category.id;
      } else if (_site == OfficialSite.fanqie) {
        _fanqieCategoryId = category.id;
      } else if (_site == OfficialSite.qimao) {
        _qimaoCategoryId = category.id;
      }
    });
    await _load(reset: true);
  }

  Future<void> _selectFanqieMode({required bool library}) async {
    if (library == _fanqieLibrary) return;
    final waitFanqieCatalog = !library && _fanqieBoards.isEmpty;
    setState(() {
      _fanqieLibrary = library;
      _items = const [];
      _error = null;
      _page = 0;
      _hasMore = false;
      _loaded = false;
      if (waitFanqieCatalog) _loading = true;
    });
    if (!library) {
      if (waitFanqieCatalog) await _ensureFanqieCore();
      if (!mounted || _site != OfficialSite.fanqie || _fanqieLibrary) return;
      setState(_syncFanqieRankingSelection);
    }
    await _load(reset: true);
  }

  Future<void> _selectFanqieLibraryChannel(String gender) async {
    if (gender == _fanqieLibraryGender) return;
    final allowed = _fanqieChannelCategoryIds(gender);
    setState(() {
      _fanqieLibraryGender = gender;
      if (_fanqieLibraryCategoryId.isNotEmpty &&
          !allowed.contains(_fanqieLibraryCategoryId)) {
        _fanqieLibraryCategoryId = '';
      }
    });
    await _load(reset: true);
  }

  Future<void> _chooseFanqieLibraryCategory() async {
    final allowed = _fanqieChannelCategoryIds(_fanqieLibraryGender);
    final categories = [
      for (final category in fanqieLibraryCategories)
        if (allowed.isEmpty || allowed.contains(category.id)) category,
    ];
    final selected = await showJellySheet<String>(
      context: context,
      reduceMotion: MediaQuery.disableAnimationsOf(context),
      heightFactor: .8,
      maxWidth: 560,
      builder: (_) => _FanqieCategoryPicker(
        categories: categories,
        selectedId: _fanqieLibraryCategoryId,
      ),
    );
    if (!mounted || selected == null) return;
    if (selected == _fanqieLibraryCategoryId) return;
    setState(() => _fanqieLibraryCategoryId = selected);
    await _load(reset: true);
  }

  Future<void> _refresh() async {
    final needsCatalog =
        _site == OfficialSite.fanqie &&
        !_fanqieLibrary &&
        _fanqieBoards.isEmpty;
    if (needsCatalog) {
      setState(() {
        _loading = true;
        _fanqieCatalogUnavailable = false;
        _error = null;
      });
      await _ensureFanqieCore(refresh: true);
      if (!mounted || _site != OfficialSite.fanqie || _fanqieLibrary) return;
      setState(_syncFanqieRankingSelection);
    }
    await _load(reset: true, refresh: true);
  }

  /// 目录返回后才决定番茄默认榜，避免先渲染写死榜再被动态榜替换。
  void _syncFanqieRankingSelection() {
    if (_site != OfficialSite.fanqie ||
        _fanqieLibrary ||
        _fanqieBoards.isEmpty) {
      return;
    }
    if (_fanqieBoards.any((ranking) => ranking.id == _rankingId)) return;
    _rankingId = _fanqieBoards.first.id;
    _fanqieCategoryId = '';
  }

  /// 拉取番茄官方榜单目录（动态）。核心不可用时展示失败态，不使用旧榜兜底。
  Future<void> _ensureFanqieCore({bool refresh = false}) {
    if (!refresh && _fanqieBoards.isNotEmpty) return Future.value();
    final pending = _fanqieCoreFuture;
    if (pending != null) return pending;
    final future = _fetchFanqieCore(refresh: refresh);
    _fanqieCoreFuture = future;
    return future;
  }

  Future<void> _fetchFanqieCore({required bool refresh}) async {
    if (mounted) {
      setState(() {
        _fanqieCoreLoading = true;
        _fanqieCatalogUnavailable = false;
      });
    }
    try {
      final set = await OfficialBookService.fanqieRankCatalog(refresh: refresh);
      if (!mounted) return;
      if (set != null && set.boards.isNotEmpty) {
        setState(() {
          _fanqieBoards = set.boards;
          _fanqieCoreCategories = set.categories;
          _fanqieCatalogUnavailable = false;
        });
      } else {
        setState(() => _fanqieCatalogUnavailable = true);
      }
    } on Object {
      if (mounted) setState(() => _fanqieCatalogUnavailable = true);
    } finally {
      _fanqieCoreFuture = null;
      if (mounted) setState(() => _fanqieCoreLoading = false);
    }
  }

  Future<void> _openBook(Novel book) async {
    if (_site.supportsDirectReading) {
      openDetail(
        context,
        book,
        widget.state,
        widget.repository,
        coverHeroTag: CoverHeroTag(this, book.id),
        promptAddToShelfOnExit: true,
      );
      return;
    }
    await openInSourceSearch(context, book, widget.state, widget.repository);
  }

  @override
  Widget build(BuildContext context) => GlassHeaderLayout(
    showHeader: widget.showHeader,
    header: widget.buildHeader(context),
    body: CompactMainPageControls(
      enabled: widget.compactMainPageControls,
      child: _buildBody(context),
    ),
  );

  Widget _buildBody(BuildContext context) {
    final rankings = _rankings;
    final ranking = _ranking;
    final library = _site == OfficialSite.fanqie && _fanqieLibrary;
    final bottomInset = DockLayout.scrollPaddingOf(context);
    return RefreshIndicator.noSpinner(
      onRefresh: _refresh,
      child: CustomScrollView(
        key: PageStorageKey('official-discovery-$_contentKey'),
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: featurePadding(context).copyWith(
              top:
                  MediaQuery.paddingOf(context).top +
                  FrostedHeader.toolbarHeight +
                  10,
              bottom: 0,
            ),
            sliver: SliverToBoxAdapter(
              child: _headerSection(context, rankings, ranking),
            ),
          ),
          if (_loading && _items.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                child: BookCollectionSkeleton(
                  rows: 5,
                  label: library ? '正在读取书库' : '正在读取榜单',
                ),
              ),
            )
          else if (_error != null && _items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: true,
              child: ContentNotice(
                icon: CupertinoIcons.wifi_exclamationmark,
                title: library ? '书库加载失败' : '榜单加载失败',
                message: _errorText(_error!),
                onRetry: _refresh,
              ),
            )
          else if (!library &&
              _site == OfficialSite.fanqie &&
              _fanqieBoards.isEmpty &&
              _fanqieCatalogUnavailable)
            SliverFillRemaining(
              hasScrollBody: true,
              child: ContentNotice(
                icon: CupertinoIcons.wifi_exclamationmark,
                title: '番茄榜单加载失败',
                message: '动态榜单目录暂时不可用，请检查网络后重试。',
                onRetry: _refresh,
              ),
            )
          else if (_loaded && _items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: true,
              child: ContentNotice(
                icon: CupertinoIcons.book,
                title: library ? '书库暂无书籍' : '榜单暂无书籍',
                message: library ? '换一个分类，或下拉刷新后重试。' : '换一个榜单，或下拉刷新后重试。',
                onRetry: _refresh,
              ),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 10,
                  childAspectRatio: .48,
                ),
                delegate: SliverChildBuilderDelegate((context, index) {
                  final book = _items[index];
                  final hero = CoverHeroTag(this, book.id);
                  return _bookGridCard(book, hero);
                }, childCount: _items.length),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, 14, 24, bottomInset),
                child: _footer(context),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _bookGridCard(Novel book, Object hero) => JellyTapSurface(
    key: ValueKey(('official-grid-book', _contentKey, book.id)),
    onTap: () => _openBook(book),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NovelCover(
              book,
              width: width,
              height: width * 1.4,
              heroTag: hero,
              fadeIn: true,
            ),
            const SizedBox(height: 7),
            AppText(
              book.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: UiSkinTokens.of(context).modern
                  ? ModernTypography.cardTitle
                  : const TextStyle(
                      fontSize: 13,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                    ),
            ),
            const SizedBox(height: 2),
            AppText(
              book.author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: UiSkinTokens.of(context).modern ? 12 : 11,
                height: 1.3,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (_bookMeta(book).isNotEmpty) ...[
              const SizedBox(height: 2),
              AppText(
                _bookMeta(book),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: UiSkinTokens.of(context).modern ? 11 : 10,
                  height: 1.3,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        );
      },
    ),
  );

  Future<void> _openModules(List<Map<String,dynamic>> modules) async {
    final library = bookSourceLibraryOf(widget.repository);
    if (library == null) return;
    final sources = {for (final source in library.sources) source.key:source};
    final module = await showJellySheet<Map<String,dynamic>>(
      context:context, reduceMotion: widget.state.reduceMotion, heightFactor:.82,
      builder: (sheet) => ListView.separated(
        padding: const EdgeInsets.fromLTRB(24,8,24,24),
        itemCount: modules.length + 1,
        separatorBuilder: (_,_) => const SizedBox(height:14),
        itemBuilder: (_,index) {
          if(index == 0) return const ArchiveSection(title:'首页模块',code:'DISCOVERY / MODULES');
          final item = modules[index-1];
          final sourceUrl = item['sourceUrl']?.toString() ?? '';
          final group = item['group']?.toString().trim() ?? '';
          final source = sources[sourceUrl];
          final ready = source != null && source.enabled && source.enabledExplore;
          return ContentPanel(
            onTap: ready ? () => Navigator.pop(sheet,item) : null,
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              AppText(item['title']?.toString() ?? '',style:const TextStyle(fontWeight:FontWeight.w600)),
              AppText([if(group.isNotEmpty) group,source?.name ?? sourceUrl,if(!ready) '请导入并启用对应书源与发现'].join(' · '),
                maxLines:2, overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:12,height:1.4,color:Theme.of(sheet).colorScheme.onSurfaceVariant)),
            ]),
          );
        },
      ),
    );
    if(!mounted || module == null) return;
    final source = sources[module['sourceUrl']?.toString()];
    if(source == null) return;
    dynamic args = module['args'];
    if(args is String) {
      try { args=jsonDecode(args); } on FormatException { args=null; }
    }
    await pushNovelPage<void>(context,BookSourceRankingPage(
      source:source, library:library,
      kind:BookSourceExploreKind(
        title:module['title']?.toString() ?? '',
        url:module['url']?.toString() ?? '',
      ),
      values:{if(args is Map) for(final entry in args.entries) entry.key.toString():entry.value.toString()},
      onOpenBook:(page,book)=>openDetail(page,book,widget.state,widget.repository),
    ),reduceMotion:widget.state.reduceMotion);
  }

  Widget _headerSection(
    BuildContext context,
    List<OfficialRanking> rankings,
    OfficialRanking? ranking,
  ) {
    final library = _site == OfficialSite.fanqie && _fanqieLibrary;
    final catalogPending =
        _site == OfficialSite.fanqie &&
        !library &&
        _fanqieBoards.isEmpty &&
        _fanqieCoreLoading;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListenableBuilder(listenable:widget.state.organization,builder:(context,_) {
          final modules = widget.state.organization.homepageModules
              .where((item) =>
                  item['isEnabled'] == true &&
                  (item['url']?.toString().trim().isNotEmpty ?? false))
              .toList();
          if(modules.isEmpty || bookSourceLibraryOf(widget.repository)==null) return const SizedBox.shrink();
          return Padding(padding:const EdgeInsets.only(bottom:14),child:GlassTextButton(
            fullWidth:true,onPressed:()=>_openModules(modules),child:const AppText('首页模块')));
        }),
        ArchiveSegmentedControl<OfficialSite>(
          values: OfficialSite.values,
          value: _site,
          labelOf: (site) => site.label,
          keyOf: (site) => ValueKey('official-site-${site.name}'),
          onChanged: _selectSite,
        ),
        if (_site == OfficialSite.fanqie) ...[
          const SizedBox(height: 12),
          ArchiveSegmentedControl<bool>(
            values: const [false, true],
            value: _fanqieLibrary,
            compact: true,
            labelOf: (library) => library ? '分类书库' : '排行榜',
            keyOf: (library) => ValueKey(
              library ? 'fanqie-mode-library' : 'fanqie-mode-ranking',
            ),
            onChanged: (library) => _selectFanqieMode(library: library),
          ),
        ],
        if (library) ...[
          const SizedBox(height: 18),
          _filterRow('频道', [
            for (final channel in fanqieLibraryChannels)
              ArchiveFilterChip(
                key: ValueKey('fanqie-library-channel-${channel.gender}'),
                label: channel.name,
                selected: channel.gender == _fanqieLibraryGender,
                onPressed: () => _selectFanqieLibraryChannel(channel.gender),
              ),
          ]),
          const SizedBox(height: 8),
          _filterRow('分类', [
            ArchiveFilterChip(
              key: const ValueKey('fanqie-library-category'),
              label: _fanqieLibraryCategoryId.isEmpty
                  ? '全部书籍'
                  : _fanqieLibraryCategoryName,
              selected: _fanqieLibraryCategoryId.isNotEmpty,
              trailing: const ArchiveIcon(
                CupertinoIcons.chevron_down,
                size: 12,
              ),
              onPressed: _chooseFanqieLibraryCategory,
            ),
          ]),
        ] else ...[
          const SizedBox(height: 18),
          if (catalogPending)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: AppText(
                '正在读取番茄榜单…',
                style: TextStyle(fontSize: 12, color: muted),
              ),
            )
          else if (rankings.isNotEmpty)
            _filterRow('榜单', [
              for (final item in rankings)
                ArchiveFilterChip(
                  key: ValueKey('official-rank-${item.id}'),
                  label: item.title,
                  selected: item.id == ranking?.id,
                  onPressed: () => _selectRanking(item),
                ),
            ]),
          if (!catalogPending && _categories.isNotEmpty) ...[
            const SizedBox(height: 8),
            _filterRow('分类', [
              for (final category in _categories)
                ArchiveFilterChip(
                  key: ValueKey('official-category-${category.id}'),
                  label: category.name,
                  selected: category.id == (ranking?.categoryId ?? ''),
                  onPressed: () => _selectCategory(category),
                ),
            ]),
          ],
        ],
        const SizedBox(height: 18),
      ],
    );
  }

  Widget _filterRow(String label, List<Widget> children) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      children: [
        SizedBox(
          width: 30,
          child: AppText(
            label,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.2,
              letterSpacing: .3,
              color: muted,
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final child in children)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: child,
                  ),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _footer(BuildContext context) {
    if (_loading && _items.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: BookCollectionSkeleton(rows: 2, label: '正在加载更多书籍'),
        ),
      );
    }
    if (_error != null && _items.isNotEmpty) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppText(
            '加载下一页失败，已保留当前榜单',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          GlassTextButton(
            onPressed: () => _load(reset: false),
            child: const AppText('重试'),
          ),
        ],
      );
    }
    if (_hasMore) {
      return Center(
        child: GlassTextButton(
          onPressed: _loading ? null : () => _load(reset: false),
          child: AppText(_loading ? '正在加载…' : '加载更多'),
        ),
      );
    }
    return Center(
      child: AppText(
        '已显示全部 ${_items.length} 本',
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  String _errorText(Object error) => '$error';
}

class _FanqieCategoryPicker extends StatefulWidget {
  const _FanqieCategoryPicker({
    required this.categories,
    required this.selectedId,
  });

  final List<FanqieLibraryCategory> categories;
  final String selectedId;

  @override
  State<_FanqieCategoryPicker> createState() => _FanqieCategoryPickerState();
}

class _FanqieCategoryPickerState extends State<_FanqieCategoryPicker> {
  final _query = TextEditingController();
  String _group = fanqieLibraryGroups.first;

  @override
  void initState() {
    super.initState();
    for (final category in widget.categories) {
      if (category.id == widget.selectedId) {
        _group = category.group;
        break;
      }
    }
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final keyword = _query.text.trim();
    final searching = keyword.isNotEmpty;
    final categories = [
      for (final category in widget.categories)
        if (searching
            ? category.name.contains(keyword)
            : category.group == _group)
          category,
    ];
    final showAll = !searching && _group == fanqieLibraryGroups.first;
    return SizedBox(
      height: math.min(600, MediaQuery.sizeOf(context).height * .76),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: ArchiveSection(title: '选择分类', code: 'LIBRARY / CATEGORIES'),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: AppSearchField(
              controller: _query,
              hint: '搜索分类，如悬疑、种田',
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 92,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(12, 2, 6, 24),
                    children: [
                      for (final group in fanqieLibraryGroups)
                        _groupButton(context, group),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  color: Theme.of(context).dividerColor.withValues(alpha: .55),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: categories.isEmpty && !showAll
                      ? ContentNotice(
                          icon: CupertinoIcons.search,
                          title: '没有匹配的分类',
                          message: '换个关键词再试试。',
                          secondaryAction: searching
                              ? GlassTextButton(
                                  onPressed: () => setState(_query.clear),
                                  child: const AppText('清除搜索'),
                                )
                              : null,
                        )
                      : GridView.builder(
                          key: ValueKey(
                            'fanqie-category-grid-${searching ? keyword : _group}',
                          ),
                          padding: const EdgeInsets.fromLTRB(0, 2, 20, 24),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                mainAxisExtent: 44,
                              ),
                          itemCount: categories.length + (showAll ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (showAll && index == 0) {
                              return _tagChip(context, '', '全部书籍');
                            }
                            final category =
                                categories[index - (showAll ? 1 : 0)];
                            return _tagChip(
                              context,
                              category.id,
                              category.name,
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _groupButton(BuildContext context, String group) {
    final selected = group == _group;
    final action = Theme.of(context).extension<AppTonalColors>()?.action;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        button: true,
        selected: selected,
        child: JellyTapSurface(
          onTap: () => setState(() {
            _query.clear();
            _group = group;
          }),
          haptic: HapticCue.selection,
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : NovelMotion.enter,
            curve: NovelMotion.settle,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
            decoration: BoxDecoration(
              color: selected && action != null
                  ? action.withValues(alpha: .09)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: AppText(
              _groupLabel(group),
              maxLines: 2,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.3,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? action : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tagChip(BuildContext context, String id, String name) {
    final selected = id == widget.selectedId;
    final action = Theme.of(context).extension<AppTonalColors>()?.action;
    return ContentPanel(
      key: ValueKey('fanqie-library-category-option-$id'),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      radius: 9,
      backgroundColor: selected && action != null
          ? action.withValues(alpha: .10)
          : Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest.withValues(alpha: .55),
      borderColor: selected && action != null
          ? action.withValues(alpha: .42)
          : Theme.of(context).dividerColor.withValues(alpha: .45),
      onTap: () => Navigator.pop(context, id),
      child: Center(
        child: AppText(
          name,
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            height: 1.2,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? action : null,
          ),
        ),
      ),
    );
  }

  String _groupLabel(String group) => group == '主分类' ? '热门标签' : group;
}
