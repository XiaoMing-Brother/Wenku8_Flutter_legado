import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show compute, setEquals;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';

import 'app_ui.dart';
import 'app_palette.dart';
import 'app_window_insets.dart';
import 'app_search_field.dart';
import 'setting_menu.dart';
import 'cover_images.dart';
import 'change_cover_sheet.dart';
import 'font_settings_page.dart';
import 'palette_settings_page.dart';
import 'my_page.dart';
import 'official_books.dart';
import 'illustration_layout_page.dart';
import 'illustration_placement.dart';
import 'automatic_illustrations.dart';
import 'local_book_series.dart';
import 'local_book_batch_page.dart';
import 'app_interactions.dart';
import 'book_search_page.dart';
import 'tag_works_page.dart';
import 'archive_carousel.dart';
import 'archive_progress.dart';
import 'backup_page.dart';
import 'haptic_settings_page.dart';
import 'book_collection_layout.dart';
import 'book_collection_mode.dart';
import 'book_shelf_preferences.dart';
import 'book_shelf_content_preferences.dart';
import 'book_shelf_content_projection.dart';
import 'book_collection_view_options.dart';
import 'book_collection_region_toolbar.dart';
import 'book_collection_grid.dart';
import 'book_grid_density.dart';
import 'book_categories.dart';
import 'book_group_manager_page.dart';
import 'book_list_import_page.dart';
import 'bookshelf_scope.dart';
import 'book_source_badge.dart';
import 'book_search.dart';
import 'book_sources/book_source.dart';
import 'book_sources/book_source_transport.dart';
import 'book_sources/book_source_library.dart';
import 'book_sources/book_source_search_scope.dart';
import 'book_sources/book_source_scope_sheet.dart';
import 'book_sources/fanqie_review_service.dart';
import 'book_sources/inline_review.dart';
import 'book_sources/library_sources_repository.dart';
import 'book_sources/paragraph_bubble.dart';
import 'book_sources/paragraph_review_service.dart';
import 'book_sources/qimao_review_service.dart';
import 'reader_paragraph_review.dart';
import 'blocked_tags_controls.dart';
import 'catalog.dart';
import 'glass_dock.dart';
import 'home_navigation.dart';
import 'library_state.dart';
import 'library_source_access.dart';
import 'shelf_batch_page.dart';
import 'shelf_row_display.dart';
import 'pending_book.dart';
import 'book_read_record_sheet.dart';
import 'reading_activity.dart';
import 'reading_moment_cover.dart';
import 'reading_moments.dart';
import 'reading_moments_ui.dart';
import 'reading_moments_settings_page.dart';
import 'reading_widget_settings_page.dart';
import 'reading_visual_theme.dart';
import 'library_toolbar.dart';
import 'library_workspace.dart';
import 'library_reflow.dart';
import 'library_search_repository.dart';
import 'listening/controller.dart';
import 'listening/models.dart' show hasSpeechText, ListeningPhase;
import 'listening/floating_bar.dart';
import 'listening/widgets.dart';
import 'listening/custom_tts_page.dart';
import 'listening/reader_target.dart';
import 'local_platform.dart';
import 'local_books.dart';
import 'publisher_fonts.dart';
import 'user_fonts.dart' show followAppFont;
import 'local_library_page.dart';
import 'local_library_preferences.dart';
import 'local_book_editor.dart';
import 'local_book_importer.dart';
import 'local_text_reference.dart';
import 'local_text_recovery.dart';
import 'native_effects.dart' show NativeGlassGroup;
import 'lan_handoff_widgets.dart';
import 'network_status.dart';
import 'novel_feed_controller.dart';
import 'offline_cache.dart' show formatCacheBytes;
import 'offline_repository.dart';
import 'offline_widgets.dart';
import 'low_performance_page.dart';
import 'frame_rate_settings.dart';
import 'reader_catalogue.dart';
import 'reader_chrome.dart';
import 'reader_tap_surface.dart';
import 'reader_semantics.dart';
import 'reader_touch_surface.dart';
import 'reader_article_boundary.dart';
import 'reader_appearance.dart';
import 'reader_handoff_navigation.dart';
import 'reader_background.dart';
import 'reader_content.dart';
import 'reader_content_editor.dart';
import 'reader_chapter_heading.dart';
import 'reader_chapter_title.dart';
import 'reader_rich_content.dart';
import 'reader_scroll_stream.dart';
import 'discovery_rankings.dart';
import 'book_identity.dart';
import 'reader_resegment.dart';
import 'dock_layout.dart';
import 'reader_follow_scroll.dart';
import 'reader_listening_follow.dart';
import 'reader_illustrations.dart';
import 'reader_volume_illustrations.dart';
import 'local_image_layout.dart';
import 'reader_find.dart';
import 'reader_book_find.dart';
import 'reader_annotations.dart';
import 'reader_annotation_editor.dart';
import 'reader_embedded_vertical.dart';
import 'lan_reading_sync.dart';
import 'lan_reading_page.dart';
import 'reader_pagination.dart';
import 'reader_paged_view.dart';
import 'reader_vertical_text.dart';
import 'reader_reflow.dart';
import 'reader_turn_motion.dart';
import 'reader_header_footer.dart';
import 'reader_tip.dart';
import 'reader_review_sheet.dart';
import 'reader_more_sheet.dart';
import 'reader_selection.dart';
import 'reader_underline.dart';
import 'reader_dictionary.dart';
import 'replace_rules/replace_rule_store.dart';
import 'replace_rules/replace_rule_engine.dart';
import 'replace_rules/replace_rule.dart';
import 'replace_rules/replace_rules_page.dart';
import 'dict_rules/dict_rule_store.dart';
import 'dict_rules/dict_rules_page.dart';
import 'txt_toc_rules/txt_toc_rule_store.dart';
import 'txt_toc_rules/txt_toc_rules_page.dart';
import 'reader_landing_highlight.dart';
import 'reader_tools.dart';
import 'reader_status.dart';
import 'reader_scroll_location.dart';
import 'reader_source_progress.dart';
import 'reader_preferences.dart';
import 'chinese_conversion.dart';
import 'book_overrides.dart';
import 'reader_pre_download.dart';
import 'reader_punctuation.dart';
import 'reader_text.dart';
import 'reading_history.dart';
import 'recent_searches.dart';
import 'ui_notifiers.dart';
import 'route_identity.dart';
import 'feature_pages.dart';
import 'legacy_import_page.dart';

export 'app_ui.dart' show sectionHeader;

part 'pages_detail_actions.dart';
part 'pages_detail_directory.dart';
part 'pages_detail_identity.dart';
part 'pages_detail_manage.dart';
part 'pages_detail_shelf.dart';
part 'pages_home_search.dart';
part 'pages_home_workspace.dart';
part 'pages_reader_actions.dart';
part 'pages_reader_artwork.dart';
part 'pages_reader_content_view.dart';
part 'pages_reader_content.dart';
part 'pages_reader_controls.dart';
part 'pages_reader_dock.dart';
part 'pages_reader_editing.dart';
part 'pages_reader_exit.dart';
part 'pages_reader_listening.dart';
part 'pages_reader_navigation.dart';
part 'pages_reader_paged.dart';
part 'pages_reader_position.dart';
part 'pages_reader_progress.dart';
part 'pages_reader_review.dart';
part 'pages_reader_scaffold.dart';
part 'pages_reader_scroll.dart';
part 'pages_reader_typography.dart';
part 'pages_settings_sections.dart';
part 'pages_shelf_preview.dart';
part 'pages_shelf_rows.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.state,
    required this.repository,
    this.network,
  });
  final LibraryState state;
  final NovelRepository repository;
  final NetworkStatus? network;

  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  void openShelf() {
    if (_searchOpen) _closeSearch();
    _selectTab(_navigation.destination(1));
  }

  late final _navigation = HomeNavigation(widget.state, widget.network);
  late List<int> _visibleTabs;
  final _visitedTabs = <int>{};
  static final _scrollPlatforms = TargetPlatform.values.toSet();
  late final _tabScrolls = [
    for (var i = 0; i < _dockItems.length; i++)
      ScrollController(debugLabel: 'home-tab-$i'),
  ];
  final _searchScroll = ScrollController(debugLabel: 'home-search');
  static const _dockItems = [
    GlassDockItem(CupertinoIcons.house, '发现'),
    GlassDockItem(CupertinoIcons.book, '书架', symbol: ArchiveSymbol.shelf),
    GlassDockItem(CupertinoIcons.folder, '本地'),
    GlassDockItem(CupertinoIcons.person_crop_circle, '我的'),
  ];
  late final _searchFeed = NovelFeedController(
    widget.repository,
    search: true,
    mergeSourceResults: true,
  )..searchField = BookSearchField.title;
  late final BookSourceLibrary? _sources = _bookSourceLibrary;
  BookSourceLibrary? get _bookSourceLibrary {
    final repository = widget.repository;
    if (repository is OfflineNovelRepository) return repository.bookSources;
    if (repository is LibrarySourcesRepository) return repository.bookSources;
    if (repository is BookSourceLibrary) {
      return repository as BookSourceLibrary;
    }
    return null;
  }

  String? get _searchScopeLabel {
    final library = _bookSourceLibrary;
    return library == null || library.searchScope.isAll
        ? null
        : library.searchScopeLabel;
  }

  VoidCallback? get _openSearchScopeAction {
    final library = _bookSourceLibrary;
    return library == null ? null : () => _openSearchScope(library);
  }

  LocalBookStore? get _localBooks => widget.repository is OfflineNovelRepository
      ? (widget.repository as OfflineNovelRepository).local
      : null;
  late final _localSearch = NovelFeedController(
    LibrarySearchRepository(
      source: widget.repository,
      state: widget.state,
      local: _localBooks,
      localOnly: true,
    ),
    search: true,
  )..searchField = BookSearchField.title;
  int _searchScope = 0;
  NovelFeedController get _activeSearch => switch (_searchScope) {
    1 => _searchFeed,
    2 => _localSearch,
    _ => _searchFeed,
  };
  final _localLibrary = LocalLibraryController();
  final _discoverHeaderKey = GlobalKey<DiscoveryRankingsPageState>();
  final _shelfKey = GlobalKey<_ShelfPageState>();
  List<Widget> _pageWidgets = const [];
  List<WidgetBuilder> _headers = const [];
  int _tab = 0;
  double _tabDirection = 1;
  int? _outgoingTab;
  bool _searchOpen = false;
  bool _searchMounted = false;
  bool _searchCovered = false;
  bool _searchFocusPending = false;
  final _searchText = TextEditingController();
  final _searchFocus = FocusNode(
    debugLabel: 'inline-search',
    canRequestFocus: false,
  );
  bool _searchStarted = false;
  bool? _routeCurrent;
  String _lastRecordedSearch = '';
  late final AnimationController _searchExpansion =
      AnimationController(
        vsync: this,
        duration: NovelMotion.enter,
        reverseDuration: NovelMotion.exit,
      )..addStatusListener((status) {
        if (!mounted) return;
        if (status == AnimationStatus.dismissed && !_searchOpen) {
          setState(() => _searchMounted = false);
        } else if (status == AnimationStatus.completed && _searchOpen) {
          setState(() => _searchCovered = true);
          _focusOpenedSearch();
        }
      });
  late final AnimationController _pageTransition =
      AnimationController(vsync: this, duration: NovelMotion.enter, value: 1)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() => _outgoingTab = null);
          }
        });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _visibleTabs = _navigation.tabs;
    _tab = _navigation.destination(widget.state.startPage.index);
    _visitedTabs.add(_tab);
    _navigation.addListener(_navigationChanged);
    _searchText.addListener(_searchEdited);
    _searchFeed.addListener(_searchSucceeded);
    _sources?.changes.addListener(_bookSourcesChanged);
    widget.state.blockedTagsChanges.addListener(_blockedTagsChanged);
    _blockedTagsChanged();
    if (widget.repository case final OfflineNovelRepository offline) {
      unawaited(offline.loadCache().catchError((Object _) {}));
    }
    final discover = DiscoveryRankingsPage(
      key: _discoverHeaderKey,
      headerKey: _discoverHeaderKey,
      state: widget.state,
      repository: widget.repository,
      showHeader: false,
      compactMainPageControls: true,
      onSearch: _openSearch,
    );
    final shelf = ShelfPage(
      key: _shelfKey,
      books: const [],
      state: widget.state,
      repository: widget.repository,
      showHeader: false,
      compactMainPageControls: true,
      onSearch: _openSearch,
      navigation: _navigation,
    );
    final settings = MyPage(
      state: widget.state,
      repository: widget.repository,
      showHeader: false,
    );
    final local = widget.repository is OfflineNovelRepository
        ? (widget.repository as OfflineNovelRepository).local
        : null;
    final localPage = local == null
        ? null
        : LocalLibraryPage(
            books: local,
            state: widget.state,
            controller: _localLibrary,
            showHeader: false,
            compactMainPageControls: true,
            onSearch: _openSearch,
            onOpen: (page, book) => openDetail(
              page,
              book,
              widget.state,
              widget.repository,
              entry: ReadingEntry.local,
            ),
            onOpenWithCover: (page, book, tag) => openDetail(
              page,
              book,
              widget.state,
              widget.repository,
              coverHeroTag: tag,
              entry: ReadingEntry.local,
            ),
          );
    _headers = [
      discover.buildHeader,
      (context) => shelf.buildHeader(
        context,
        onLayoutSettings: () => _shelfKey.currentState?._openShelfSettings(),
        onSelect: () => _shelfKey.currentState?.openBatch(),
      ),
      localPage?.buildHeader ??
          (_) => const ArchiveMasthead(title: '本地', code: 'LOCAL / LIBRARY'),
      settings.buildHeader,
    ];
    _pageWidgets =
        [
              discover,
              shelf,
              localPage ?? const Center(child: AppText('当前演示数据源未启用本地书库')),
              settings,
            ].indexed
            .map(
              (entry) => PrimaryScrollController(
                controller: _tabScrolls[entry.$1],
                automaticallyInheritForPlatforms: _scrollPlatforms,
                child: RepaintBoundary(child: Atmosphere(child: entry.$2)),
              ),
            )
            .toList(growable: false);
  }

  void _blockedTagsChanged() {
    _searchFeed.setBlockedTags(widget.state.blockedTags);
  }

  void _bookSourcesChanged() {
    if (mounted) setState(() {});
  }

  void _navigationChanged() {
    if (!mounted) return;
    final tabs = _navigation.tabs;
    final next = _navigation.destination(_tab);
    if (_searchOpen && !tabs.contains(_searchScope)) _closeSearch();
    setState(() {
      _visibleTabs = tabs;
    });
    if (next != _tab) _selectTab(next);
    if (_searchOpen && _searchScope == 1 && _routeCurrent != false) {
      _searchFeed.refresh();
    }
  }

  void _routeChanged(ModalRoute<dynamic>? route) {
    final current = route?.isCurrent;
    // An obscured route also pauses search work: results cannot be seen, and
    // native requests would keep competing with the page now in front.
    if (current == false) {
      if (_searchOpen || _searchMounted) _cancelSearchRequests();
    }
    _routeCurrent = current;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _cancelSearchRequests();
    }
  }

  void _cancelSearchRequests() {
    _searchFocusPending = false;
    _searchFeed.cancelScheduledSearch();
    _localSearch.cancelScheduledSearch();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.state.blockedTagsChanges.removeListener(_blockedTagsChanged);
    _navigation.removeListener(_navigationChanged);
    _sources?.changes.removeListener(_bookSourcesChanged);
    _navigation.dispose();
    _pageTransition.dispose();
    _searchExpansion.dispose();
    _searchText.dispose();
    _searchFocus.dispose();
    _searchFeed.dispose();
    _localSearch.dispose();
    _localLibrary.dispose();
    for (final scroll in _tabScrolls) {
      scroll.dispose();
    }
    _searchScroll.dispose();
    super.dispose();
  }

  bool get _reduceMotion =>
      widget.state.reduceMotion || MediaQuery.disableAnimationsOf(context);

  void _openSearch() {
    _searchFocus.canRequestFocus = true;
    _searchScope = _tab;
    final feed = _activeSearch;
    _searchText.value = TextEditingValue(
      text: feed.query,
      selection: TextSelection.collapsed(offset: feed.query.length),
    );
    _searchFocusPending = true;
    if (_searchScope != 0) {
      feed.refresh();
    } else if (!_searchStarted ||
        (_searchFeed.page == 0 && !_searchFeed.loading)) {
      _searchStarted = true;
      _searchFeed.loadInitial();
    }
    setState(() {
      _searchOpen = true;
      _searchMounted = true;
    });
    if (_reduceMotion) {
      _searchExpansion.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusOpenedSearch();
      });
    } else {
      _searchExpansion.forward();
    }
  }

  void _focusOpenedSearch() {
    if (!_searchFocusPending ||
        !_searchOpen ||
        _searchFocus.context == null ||
        _routeCurrent == false) {
      return;
    }
    _searchFocusPending = false;
    _searchFocus.requestFocus();
  }

  void _dismissSearchKeyboard() {
    _searchFocusPending = false;
    _searchFocus.unfocus();
  }

  void _closeSearch() {
    _dismissSearchKeyboard();
    _searchFocus.canRequestFocus = false;
    _cancelSearchRequests();
    setState(() {
      _searchOpen = false;
      _searchCovered = false;
    });
    if (_reduceMotion) {
      _searchExpansion.value = 0;
    } else {
      _searchExpansion.reverse();
    }
  }

  void _searchEdited() {
    if (!_searchOpen) return;
    if (!_searchText.value.composing.isCollapsed) {
      _activeSearch.cancelScheduledSearch();
      return;
    }
    _activeSearch.scheduleSearch(_searchText.text);
  }

  void _searchSucceeded() {
    if (_searchScope == 2 ||
        _searchFeed.loading ||
        _searchFeed.error != null ||
        _searchFeed.page < 1) {
      return;
    }
    final query = _searchFeed.query.trim();
    if (query == _lastRecordedSearch) return;
    _lastRecordedSearch = query;
    unawaited(
      widget.state.recordSearch(query).catchError((Object _) {
        if (_lastRecordedSearch == query) _lastRecordedSearch = '';
        if (mounted) showNovelFeedback(context, '最近搜索保存失败');
      }),
    );
  }

  void _recallSearch(String query) {
    _searchText.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
    _searchFeed.searchFor(query);
    _dismissSearchKeyboard();
  }

  void _scrollTabToTop(int index) {
    for (final position in _tabScrolls[index].positions.toList()) {
      if (position.pixels <= position.minScrollExtent) continue;
      if (_reduceMotion) {
        position.jumpTo(position.minScrollExtent);
      } else {
        unawaited(
          position.animateTo(
            position.minScrollExtent,
            duration: NovelMotion.enter,
            curve: NovelMotion.ease,
          ),
        );
      }
    }
  }

  void _selectTab(int index) {
    if (index == _tab || !_visibleTabs.contains(index)) return;
    if (index == 2) _localLibrary.refresh?.call();
    FocusManager.instance.primaryFocus?.unfocus();
    final reduceMotion =
        widget.state.reduceMotion || MediaQuery.disableAnimationsOf(context);
    setState(() {
      if (index != _tab) {
        _tabDirection = index > _tab ? 1 : -1;
        _outgoingTab = reduceMotion ? null : _tab;
        if (reduceMotion) {
          _pageTransition.value = 1;
        } else {
          _pageTransition.forward(from: 0);
        }
      }
      _tab = index;
      _visitedTabs.add(index);
    });
  }

  Widget _tabPlane(int index) {
    if (!_visitedTabs.contains(index)) {
      return SizedBox.shrink(key: ValueKey('home-tab-unvisited-$index'));
    }
    final active = index == _tab;
    final outgoing = index == _outgoingTab;
    final animation = (active || outgoing) && !_reduceMotion
        ? _pageTransition
        : const AlwaysStoppedAnimation<double>(1);
    return RetainedPane(
      key: ValueKey('home-tab-$index'),
      active: !_searchCovered && (active || outgoing),
      child: ExcludeFocus(
        excluding: !active || _searchMounted,
        child: TickerMode(
          enabled: active && !_searchCovered,
          child: HeroMode(
            enabled: active && !_searchMounted,
            child: IgnorePointer(
              ignoring: !active || _searchMounted,
              child: ExcludeSemantics(
                excluding: !active || _searchMounted,
                child: ArchivePlaneTransition(
                  key: ValueKey('home-archive-plane-$index'),
                  animation: animation,
                  kind: outgoing
                      ? ArchivePlaneKind.outgoing
                      : ArchivePlaneKind.incoming,
                  direction: _tabDirection,
                  child: ArchiveMotionScope(
                    animation: animation,
                    enabled: active && !_reduceMotion,
                    child: _pageWidgets[index],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _HomeRouteBinding(
    onChanged: _routeChanged,
    child: PrimaryScrollController(
      // The scaffold's iOS status-bar scroll action follows the visible page.
      // Search has its own position and must not also move the retained tab.
      controller: _searchMounted ? _searchScroll : _tabScrolls[_tab],
      automaticallyInheritForPlatforms: _scrollPlatforms,
      child: _buildWorkspace(context),
    ),
  );

  Future<void> _selectSearchField(BookSearchField field) async {
    if (_activeSearch.searchField == field) return;
    _dismissSearchKeyboard();
    final pending = _activeSearch.selectSearchField(field);
    setState(() {});
    await pending;
  }

  Future<void> _openSearchScope(BookSourceLibrary library) async {
    _dismissSearchKeyboard();
    final previous = library.searchScope;
    final applied = await showBookSourceScopeSheet(
      context: context,
      library: library,
      reduceMotion: _reduceMotion,
    );
    if (!mounted || applied == null || applied == previous) return;
    if (_searchFeed.query.trim().isNotEmpty) {
      await _searchFeed.refresh();
    }
    if (!mounted) return;
    setState(() {});
    showNovelFeedback(
      context,
      '搜索范围：${library.searchScopeLabel}',
      haptic: HapticCue.selection,
    );
  }
}

/// Route focus only changes search lifecycle bookkeeping. Keep that inherited
/// dependency out of the home shell's retained workspace and layout builders.
class _HomeRouteBinding extends StatefulWidget {
  const _HomeRouteBinding({required this.onChanged, required this.child});
  final ValueChanged<ModalRoute<dynamic>?> onChanged;
  final Widget child;

  @override
  State<_HomeRouteBinding> createState() => _HomeRouteBindingState();
}

class _HomeRouteBindingState extends State<_HomeRouteBinding> {
  ModalRoute<dynamic>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    widget.onChanged(_route);
  }

  @override
  Widget build(BuildContext context) =>
      RouteIdentity(route: _route, child: widget.child);
}

/// Discovery mirrors Legado's source-first model: pick a book source, then
/// search inside it or open one of its explore categories.
/// Refresh keeps the resolved view mounted. Only a thin progress line appears
/// below the header; existing books never return to loading placeholders.
class FeedRefresh extends StatelessWidget {
  const FeedRefresh({super.key, required this.feed, required this.child});
  final NovelFeedController feed;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: RefreshIndicator.noSpinner(
          onStatusChange: (status) {
            if (status == RefreshIndicatorStatus.armed) {
              AppHaptics.play(context, HapticCue.selection);
            }
          },
          onRefresh: () async {
            await feed.refresh();
            if (context.mounted) {
              AppHaptics.play(
                context,
                feed.refreshFailed ? HapticCue.error : HapticCue.success,
              );
            }
          },
          child: child,
        ),
      ),
      if (feed.refreshing)
        Positioned(
          top:
              MediaQuery.paddingOf(context).top +
              FrostedHeader.toolbarHeight +
              6,
          left: 24,
          right: 24,
          height: 8,
          child: IgnorePointer(
            child: const RefreshProgress(
              key: ValueKey('feed-refresh-progress'),
              label: '正在刷新书籍',
            ),
          ),
        ),
    ],
  );
}

/// Keeps pagination placeholders in the same layout as the visible books.
class FeedFooter extends StatelessWidget {
  const FeedFooter({
    super.key,
    required this.feed,
    this.horizontalPadding = 24,
    this.grid = false,
    this.gridDensity = const BookGridDensity.auto(),
  });
  final NovelFeedController feed;
  final double horizontalPadding;
  final bool grid;
  final BookGridDensity gridDensity;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: 20, horizontal: horizontalPadding),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (feed.loading && !feed.refreshing) ...[
          if (feed.tagProgressLabel case final progress?) ...[
            AppText(
              progress,
              key: const ValueKey('tag-search-progress'),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
          ],
          BookCollectionSkeleton(
            rows: 2,
            label: '正在加载更多书籍',
            grid: grid,
            gridDensity: gridDensity,
          ),
        ] else if (feed.error != null) ...[
          AppText(
            feed.refreshFailed
                ? '刷新失败，已保留原列表'
                : feed.hasLoaded
                ? '加载下一页失败'
                : '搜索尚未完成，已保留找到的书籍',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
          GlassTextButton(onPressed: feed.retry, child: const AppText('重试')),
        ] else if (feed.hasMore)
          GlassTextButton(
            onPressed: feed.loadMore,
            child: const AppText('加载更多'),
          )
        else if (feed.items.isNotEmpty)
          AppText(
            feed.searchNotice == null ? '已经到底了' : '已显示当前可用结果',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
      ],
    ),
  );
}

Future<Novel?> matchPendingBook(
  BuildContext context,
  Novel pending,
  LibraryState state,
  NovelRepository repository, {
  bool openAfterMatch = true,
  Object? coverHeroTag,
  bool fromCache = false,
  bool promptAddToShelfOnExit = true,
  ReadingEntry entry = ReadingEntry.shelf,
}) async {
  if (!isPendingBook(pending.id)) return pending;
  final selected = await showJellySheet<Novel>(
    context: context,
    reduceMotion: state.reduceMotion,
    heightFactor: .85,
    maxWidth: 720,
    builder: (_) => _PendingBookMatchSheet(
      pending: pending,
      repository: repository,
      library: bookSourceLibraryOf(repository),
    ),
  );
  if (!context.mounted || selected == null) return null;
  final record = state.pendingBook(pending.id);
  if (record == null) {
    showNovelFeedback(context, '待匹配记录已不存在', haptic: HapticCue.error);
    return null;
  }
  try {
    await state.replacePendingShelfBook(record, selected);
  } on Object {
    if (context.mounted) {
      showNovelFeedback(context, '匹配结果保存失败，请重试', haptic: HapticCue.error);
    }
    return null;
  }
  if (!context.mounted) return selected;
  showNovelFeedback(
    context,
    '已匹配《${selected.title}》',
    haptic: HapticCue.selection,
  );
  if (openAfterMatch) {
    openDetail(
      context,
      selected,
      state,
      repository,
      coverHeroTag: coverHeroTag,
      fromCache: fromCache,
      entry: entry,
      promptAddToShelfOnExit: promptAddToShelfOnExit,
    );
  }
  return selected;
}

/// 发现页里只能浏览的平台（七猫、书旗等）点书时，不直连官网正文，
/// 而是在用户已导入的书源里按书名/作者搜索匹配，选中后再打开详情阅读。
Future<void> openInSourceSearch(
  BuildContext context,
  Novel book,
  LibraryState state,
  NovelRepository repository,
) async {
  final query = Novel(
    id: book.id,
    title: book.title,
    author: book.author,
    genre: book.genre,
    summary: book.summary,
    colors: book.colors,
    coverUrl: book.coverUrl,
    wordCount: book.wordCount,
  );
  final selected = await showJellySheet<Novel>(
    context: context,
    reduceMotion: state.reduceMotion,
    heightFactor: .85,
    maxWidth: 720,
    builder: (_) => _PendingBookMatchSheet(
      pending: query,
      repository: repository,
      library: bookSourceLibraryOf(repository),
    ),
  );
  if (!context.mounted || selected == null) return;
  openDetail(
    context,
    selected,
    state,
    repository,
    entry: ReadingEntry.discovery,
    promptAddToShelfOnExit: true,
  );
}

void openDetail(
  BuildContext context,
  Novel novel,
  LibraryState state,
  NovelRepository repository, {
  Object? coverHeroTag,
  bool fromCache = false,
  bool forceDetails = false,
  bool promptAddToShelfOnExit = true,
  ReadingEntry entry = ReadingEntry.discovery,
}) {
  if (isPendingBook(novel.id)) {
    unawaited(
      matchPendingBook(
        context,
        novel,
        state,
        repository,
        coverHeroTag: coverHeroTag,
        fromCache: fromCache,
        entry: entry,
        promptAddToShelfOnExit: promptAddToShelfOnExit,
      ),
    );
    return;
  }
  if (state.directReadingOn(entry) && !forceDetails) {
    unawaited(
      pushNovelPage<void>(
        context,
        ReaderLoaderPage(
          novel: novel,
          state: state,
          repository: repository,
          fromCache: fromCache,
          promptAddToShelfOnExit: promptAddToShelfOnExit,
        ),
        reduceMotion: state.reduceMotion,
        slot: ('reader-entry', novel.id),
      ),
    );
    return;
  }
  if (LibraryWorkspace.open(
    context,
    novel.id,
    (_) => fromCache
        ? DetailPage(
            novel: novel,
            state: state,
            repository: repository,
            fromCache: true,
            promptAddToShelfOnExit: promptAddToShelfOnExit,
          )
        : DetailLoaderPage(
            novel: novel,
            state: state,
            repository: repository,
            promptAddToShelfOnExit: promptAddToShelfOnExit,
          ),
  )) {
    return;
  }
  unawaited(
    pushNovelPage<void>(
      context,
      fromCache
          ? DetailPage(
              novel: novel,
              state: state,
              repository: repository,
              fromCache: true,
              coverHeroTag: coverHeroTag,
              promptAddToShelfOnExit: promptAddToShelfOnExit,
            )
          : DetailLoaderPage(
              novel: novel,
              state: state,
              repository: repository,
              coverHeroTag: coverHeroTag,
              promptAddToShelfOnExit: promptAddToShelfOnExit,
            ),
      reduceMotion: state.reduceMotion,
      paperFlight: coverHeroTag != null,
      slot: 'detail',
      explorationKey: ('book', novel.id),
    ),
  );
}

/// 阅读器正文开篇插屏（起点/番茄式「书封首屏」）：封面、书名、作者、三列元数据、
/// 简介，以及「来源 + 开始阅读」。打开书正式进正文前显示这一屏。
class BookOpeningPage extends StatelessWidget {
  const BookOpeningPage({
    super.key,
    required this.novel,
    required this.mode,
    required this.onOpen,
    this.fontFamily,
    this.fontFamilyFallback = const [],
  });

  final Novel novel;
  final ReaderMode mode;
  final VoidCallback onOpen;

  /// 与阅读正文一致的字体族；为空时退回主题默认字体。
  final String? fontFamily;
  final List<String> fontFamilyFallback;

  int? get _wordCount => switch (novel.wordCount) {
    final value? when value > 0 => value,
    _ => null,
  };

  String? get _updatedDate {
    final value = novel.lastUpdate?.trim() ?? '';
    if (value.isEmpty) return null;
    final match = RegExp(
      r'(\d{4})[-./年](\d{1,2})[-./月](\d{1,2})',
    ).firstMatch(value);
    if (match == null) return value;
    return '${match.group(1)}.'
        '${match.group(2)!.padLeft(2, '0')}.'
        '${match.group(3)!.padLeft(2, '0')}';
  }

  String _wordValue(int value) {
    if (value < 10000) return '$value';
    final text = (value / 10000)
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
    return text;
  }

  String _wordLabel(int value) {
    final unit = value >= 10000 ? '万字' : '字';
    return '$unit/${novel.isComplete ? '完本' : '连载'}';
  }

  /// 类型列：只显示第一个主标签（起点扉页类型列通常只放主分类）。
  String get _genreText {
    final tags = novel.tags;
    if (tags.isNotEmpty) return tags.first;
    return novel.genre.trim();
  }

  /// 卷首语：优先使用扉页寄语。
  ///
  /// 起点这类书源没有单独的「扉页寄语」字段，简介里常混着更新公告
  /// （如「动画特别篇已播出，欢迎观看」）。这里先按句切开，跳过明显是公告 /
  /// 推广 / 更新提示的句子，取第一句真正的正文简介；都像公告时才退回原首句。
  String? get _epigraph {
    final summary = novel.summary.trim();
    if (summary.isEmpty) return null;
    final sentences = summary
        .split(RegExp(r'[\r\n。！？!?]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (sentences.isEmpty) return null;
    final promo = RegExp(
      r'播出|欢迎|公告|更新|腾讯|优酷|爱奇艺|视频|动画|影视|敬请|请|活动|感谢|'
      r'PS|ps|通知|上线|开播|定档|连载|完本|新书|推荐|收藏|月票|打赏',
    );
    String? pick;
    for (final s in sentences) {
      if (!promo.hasMatch(s) && s.length >= 4) {
        pick = s;
        break;
      }
    }
    pick ??= sentences.first;
    return pick.length > 24 ? pick.substring(0, 24) : pick;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final author = novel.author.trim();
    final genre = isLocalBook(novel.id) ? novel.tags.join(' · ') : _genreText;
    final facts = [
      if (genre.isNotEmpty)
        _BookOpeningFact(
          value: genre,
          label: '类型',
          align: CrossAxisAlignment.start,
        ),
      if (_updatedDate case final date?)
        _BookOpeningFact(
          value: date,
          label: '上架',
          align: CrossAxisAlignment.center,
        ),
      if (_wordCount case final count?)
        _BookOpeningFact(
          value: _wordValue(count),
          label: _wordLabel(count),
          align: CrossAxisAlignment.end,
        ),
    ];
    double dragDistance = 0;
    // 扉页文字统一继承阅读正文的字体族，跟随用户在设置里选择的字体。
    return DefaultTextStyle.merge(
      style: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback.isEmpty
            ? null
            : fontFamilyFallback,
      ),
      child: SafeArea(
        key: const ValueKey('reader-book-opening'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // 点击任意处进正文（不再依赖滚动 overscroll）。
          onTap: onOpen,
          onHorizontalDragStart: (_) => dragDistance = 0,
          onHorizontalDragUpdate: (details) {
            dragDistance += details.primaryDelta ?? 0;
          },
          onHorizontalDragEnd: (_) {
            if ((mode == ReaderMode.vertical ? dragDistance : -dragDistance) >=
                42) {
              onOpen();
            }
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final height = constraints.maxHeight;
              // 对照起点 App 扉页逐项比例定位：封面顶部 10.3%、高约 17.5%、宽约
              // 29%（屏宽），整页内容按屏高比例排布、一屏内完整显示，不滚动。
              final coverHeight = (height * .155).clamp(140.0, 340.0);
              final coverWidth = coverHeight / 1.35;
              final epigraph = _epigraph;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: height * .103),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          border: Border.all(
                            color: scheme.outlineVariant.withValues(alpha: .55),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: .10),
                              blurRadius: 12,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: NovelCover(
                          novel,
                          width: coverWidth,
                          height: coverHeight,
                        ),
                      ),
                    ),
                    SizedBox(height: height * .030),
                    AppText(
                      novel.title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 26,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2,
                        color: scheme.onSurface,
                      ),
                    ),
                    if (author.isNotEmpty) ...[
                      SizedBox(height: height * .022),
                      AppText(
                        author,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.4,
                          letterSpacing: 1,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (facts.isNotEmpty) ...[
                      SizedBox(height: height * .030),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final fact in facts) Expanded(child: fact),
                        ],
                      ),
                    ],
                    SizedBox(height: height * .045),
                    if (epigraph != null) ...[
                      _openingDashedRule(scheme),
                      SizedBox(height: height * .030),
                      AppText(
                        epigraph,
                        textAlign: TextAlign.left,
                        style: TextStyle(
                          fontSize: 17,
                          height: 1.6,
                          letterSpacing: .5,
                          color: scheme.onSurface,
                        ),
                      ),
                      SizedBox(height: height * .020),
                      AppText(
                        '— ${author.isEmpty ? novel.author : author}',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.4,
                          letterSpacing: .5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      SizedBox(height: height * .030),
                      _openingDashedRule(scheme),
                    ],
                    // 弹性空白把版权页脚推到接近底部（对照图一页脚在 89% 处）。
                    const Spacer(),
                    AppText(
                      '— 本作品由起点中文网进行电子制作与发行 —',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.6,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    AppText(
                      '版权所有·侵权必究',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.6,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    SizedBox(height: height * .05),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// 扉页里的横向虚线分隔。
  Widget _openingDashedRule(ColorScheme scheme) => LayoutBuilder(
    builder: (context, constraints) {
      const dash = 6.0;
      const gap = 5.0;
      final count = (constraints.maxWidth / (dash + gap)).floor();
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var i = 0; i < count; i++)
            SizedBox(
              width: dash,
              height: 1,
              child: ColoredBox(
                color: scheme.onSurfaceVariant.withValues(alpha: .45),
              ),
            ),
        ],
      );
    },
  );
}

class _BookOpeningFact extends StatelessWidget {
  const _BookOpeningFact({
    required this.value,
    required this.label,
    this.align = CrossAxisAlignment.start,
  });

  final String value;
  final String label;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textAlign = switch (align) {
      CrossAxisAlignment.end => TextAlign.right,
      CrossAxisAlignment.center => TextAlign.center,
      _ => TextAlign.left,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        crossAxisAlignment: align,
        mainAxisSize: MainAxisSize.min,
        children: [
          // 三列字号统一、单行；过长的值（如多标签类型）用省略号截断，
          // 与起点原版一致，而不是把字缩到极小破坏字号协调。
          AppText(
            value,
            textAlign: textAlign,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              height: 1.25,
              fontWeight: FontWeight.w500,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 22),
          AppText(
            label,
            textAlign: textAlign,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              height: 1.3,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// One destination owns directory loading and reading, so Back never exposes
/// a transient loading route or a details page that the user chose to skip.
class ReaderLoaderPage extends StatefulWidget {
  const ReaderLoaderPage({
    super.key,
    required this.novel,
    required this.state,
    required this.repository,
    this.fromCache = false,
    this.promptAddToShelfOnExit = true,
  });
  final Novel novel;
  final LibraryState state;
  final NovelRepository repository;
  final bool fromCache;
  final bool promptAddToShelfOnExit;
  @override
  State<ReaderLoaderPage> createState() => _ReaderLoaderPageState();
}

class _ReaderLoaderPageState extends State<ReaderLoaderPage> {
  ReaderPreferences get _readerPreferences =>
      widget.state.readerPreferencesFor(widget.novel.id);
  late Future<Novel> _book = _load();
  Future<Novel> _load() async {
    final entered = waitForRouteEntry(context);
    Novel? book;
    if (widget.repository case final OfflineNovelRepository offline) {
      if (widget.fromCache || offline.offline) {
        if (!await entered) return widget.novel;
        if (!isLocalBook(widget.novel.id)) await offline.loadCache();
        book = await offline.cachedBook(widget.novel.id);
      }
    }
    if (book == null) {
      final detail = await widget.repository.detail(widget.novel);
      if (!await entered || !mounted) return detail;
      book = detail.withChapters(
        await widget.repository.chapters(widget.novel.id),
      );
    }
    if (!mounted) return book;
    if (book.tags.isEmpty && widget.novel.tags.isNotEmpty) {
      book = book.withGenre(widget.novel.genre);
    }
    if (book.chapters.isEmpty) throw const FormatException('本书暂无可阅读的章节');
    await widget.state.rememberNovel(book);
    return book;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Novel>(
    future: _book,
    builder: (context, snapshot) {
      if (snapshot.data case final book?) {
        var chapter = widget.state.chapterForNovel(book);
        if (widget.repository case final OfflineNovelRepository offline) {
          if (offline.offline &&
              !isLocalBook(book.id) &&
              offline.cache
                      .book(book.id)
                      ?.chapterBytes
                      .containsKey(book.chapters[chapter].id) !=
                  true) {
            final cached = book.chapters.indexWhere(
              (c) =>
                  offline.cache.book(book.id)?.chapterBytes.containsKey(c.id) ==
                  true,
            );
            if (cached >= 0) chapter = cached;
          }
        }
        return ReaderPage(
          novel: book,
          state: widget.state,
          repository: widget.repository,
          initialChapter: chapter,
          directEntry: true,
          promptAddToShelfOnExit: widget.promptAddToShelfOnExit,
        );
      }
      final preferences = _readerPreferences;
      return ReaderAppearance(
        state: widget.state,
        bookId: widget.novel.id,
        appTheme: Theme.of(context),
        child: Scaffold(
          body: Atmosphere(
            archiveBackdrop: false,
            child: GlassHeaderLayout(
              showHeader: snapshot.hasError,
              header: ArchiveHeaderBar(
                leading: GlassIconButton(
                  icon: CupertinoIcons.back,
                  label: '返回',
                  onPressed: () => Navigator.pop(context),
                ),
                title: ArchiveRouteTitle(
                  title: widget.novel.title,
                  code: 'READER / BOOK DETAIL',
                ),
              ),
              body: snapshot.hasError
                  ? ContentNotice(
                      icon: CupertinoIcons.exclamationmark_triangle,
                      title: '暂时无法打开本书',
                      message: snapshot.error is FormatException
                          ? (snapshot.error as FormatException).message
                          : '请检查网络或本机缓存后重试',
                      onRetry: () => setState(() => _book = _load()),
                    )
                  : SafeArea(
                      top:
                          !(preferences.hideSystemStatus &&
                              preferences.mode == ReaderMode.scroll),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          preferences.leftMargin,
                          preferences.marginTop + 16,
                          preferences.rightMargin,
                          preferences.marginBottom + 24,
                        ),
                        child: ReaderSkeleton(
                          vertical:
                              _readerPreferences.mode == ReaderMode.vertical,
                          expand: _readerPreferences.mode.paginated,
                        ),
                      ),
                    ),
            ),
          ),
        ),
      );
    },
  );
}

void openReadingHistory(
  BuildContext context,
  LibraryState state,
  NovelRepository repository,
) => unawaited(
  pushNovelPage<void>(
    context,
    ReadingHistoryPage(
      state: state,
      repository: repository,
      onOpen: (pageContext, id, book) => openDetail(
        pageContext,
        book ??
            Novel(
              id: id,
              title: '书籍 $id',
              author: '',
              genre: '',
              summary: '',
              colors: const [Color(0xFF202020), Color(0xFF333333)],
            ),
        state,
        repository,
      ),
    ),
    reduceMotion: state.reduceMotion,
  ),
);

class NovelRow extends StatelessWidget {
  const NovelRow({
    super.key,
    required this.novel,
    required this.onTap,
    this.trailing,
    this.coverHeroTag,
    this.sourceLabel,
    this.sourceText,
    this.supportingText,
    this.code,
    this.progress,
    this.progressLabel,
    this.progressBar = true,
    this.meta,
    this.showAuthor = true,
    this.reduceMotion = false,
  });
  final Novel novel;
  final VoidCallback onTap;
  final Widget? trailing;
  final Object? coverHeroTag;
  final String? sourceLabel;
  final String? sourceText;
  final String? supportingText;
  final String? code;

  /// 0–1；null 表示这一行不展示进度（未读、待匹配的书不画空槽）。
  final double? progress;
  final String? progressLabel;

  /// 关闭后只保留章位标签，仍受 [progress] 控制。
  final bool progressBar;

  /// 追加的一行信息（最新章节、字数、最近阅读等），用 ` · ` 拼接。
  final String? meta;
  final bool showAuthor;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: ContentPanel(
      onTap: onTap,
      child: Row(
        children: [
          Stack(
            children: [
              Semantics(
                label: novel.title,
                image: true,
                child: NovelCover(
                  novel,
                  width: 56,
                  height: 76,
                  heroTag: coverHeroTag,
                ),
              ),
              if (sourceLabel != null)
                Positioned(
                  top: 3,
                  right: 3,
                  child: BookSourceBadge(sourceLabel!),
                ),
            ],
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ArchiveCode(code ?? ArchiveDesign.fileCode(novel.id)),
                const SizedBox(height: 4),
                AppText(
                  novel.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                if (showAuthor || (sourceText?.trim().isNotEmpty ?? false)) ...[
                  const SizedBox(height: 7),
                  AppText(
                    // 作者与分类合并成一行副信息，确保副信息不超过规范要求的两行。
                    switch (sourceText) {
                      final text? when text.trim().isNotEmpty =>
                        !showAuthor || novel.author.trim().isEmpty
                            ? text
                            : '${novel.author} · $text',
                      _ => novel.author,
                    },
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (supportingText case final text?
                    when text.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  AppText(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (meta case final line? when line.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  AppText(
                    line,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (progress != null) ...[
                  const SizedBox(height: 8),
                  ThinReadingProgress(
                    value: progress,
                    label: progressLabel,
                    bar: progressBar,
                    reduceMotion: reduceMotion,
                  ),
                ],
              ],
            ),
          ),
          trailing ?? const ArchiveIcon(CupertinoIcons.chevron_right, size: 15),
        ],
      ),
    ),
  );
}

class ShelfPage extends StatefulWidget {
  const ShelfPage({
    super.key,
    required this.books,
    required this.state,
    required this.repository,
    this.showHeader = true,
    this.compactMainPageControls = false,
    this.onSearch,
    this.navigation,
  });
  final List<Novel> books;
  final LibraryState state;
  final NovelRepository repository;
  final bool showHeader;
  final bool compactMainPageControls;
  final VoidCallback? onSearch;
  final HomeNavigation? navigation;

  Widget buildHeader(
    BuildContext context, {
    VoidCallback? search,
    VoidCallback? onSelect,
    required VoidCallback onLayoutSettings,
  }) {
    final local = state.combinedShelf && repository is OfflineNovelRepository
        ? (repository as OfflineNovelRepository).local
        : null;
    final searchAction = onSearch ?? search;
    final offline = repository is OfflineNovelRepository
        ? repository as OfflineNovelRepository
        : null;
    Novel? bookOf(int id) =>
        offline?.local?.book(id) ??
        offline?.cache.book(id)?.novel ??
        state.cachedNovel(id);
    void openCategories() {
      final ids = bookshelfIds(
        state,
        offline,
        filterSource: false,
        filterCategory: false,
      );
      unawaited(
        openBookGroupManager(
          context,
          organization: state.organization,
          reduceMotion: state.reduceMotion,
          bookIds: ids,
          categoryCounts: () =>
              countShelfCategories(ids, state, bookOf: bookOf),
        ),
      );
    }

    return AnimatedBuilder(
      animation: state.navigationChanges,
      builder: (context, _) => Row(
        children: [
          const Expanded(
            child: ArchiveMasthead(title: '书架', code: 'LIBRARY / BOOKSHELF'),
          ),
          if (searchAction != null)
            GlassIconButton(
              key: const ValueKey('shelf-search'),
              icon: CupertinoIcons.search,
              label: '搜索图书',
              onPressed: searchAction,
            ),
          if (local != null)
            LocalBookImportButton(
              books: local,
              library: state,
              onImportBookList: () => pushNovelPage<void>(
                context,
                BookListImportPage(state: state, repository: repository),
                reduceMotion: state.reduceMotion,
              ),
              onManage: () => pushNovelPage<void>(
                context,
                LocalLibraryPage(
                  books: local,
                  state: state,
                  onOpen: (page, book) => openDetail(
                    page,
                    book,
                    state,
                    repository,
                    entry: ReadingEntry.local,
                  ),
                  onOpenWithCover: (page, book, tag) => openDetail(
                    page,
                    book,
                    state,
                    repository,
                    coverHeroTag: tag,
                    entry: ReadingEntry.local,
                  ),
                ),
                reduceMotion: state.reduceMotion,
              ),
              onCategorize: openCategories,
              onLayoutSettings: onLayoutSettings,
            ),
          if (local == null)
            GlassMenuAnchor(
              child: Builder(
                builder: (anchor) => GlassIconButton(
                  key: const ValueKey('shelf-more'),
                  icon: CupertinoIcons.ellipsis,
                  label: '更多',
                  onPressed: () async {
                    final action = await showGlassMenu<String>(
                      context: anchor,
                      reduceMotion: state.reduceMotion,
                      builder: (menu) => Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          GlassMenuItem(
                            label: '布局设置',
                            icon: CupertinoIcons.slider_horizontal_3,
                            onPressed: () => Navigator.pop(menu, 'layout'),
                          ),
                          GlassMenuItem(
                            label: '分类管理',
                            icon: CupertinoIcons.folder_open,
                            order: 1,
                            onPressed: () => Navigator.pop(menu, 'categories'),
                          ),
                          if (onSelect != null)
                            GlassMenuItem(
                              label: '批量整理书架',
                              icon: CupertinoIcons.checkmark_circle,
                              order: 2,
                              onPressed: () => Navigator.pop(menu, 'select'),
                            ),
                        ],
                      ),
                    );
                    if (!anchor.mounted) return;
                    if (action == 'layout') {
                      onLayoutSettings();
                    } else if (action == 'categories') {
                      openCategories();
                    } else if (action == 'select') {
                      onSelect?.call();
                    }
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  State<ShelfPage> createState() => _ShelfPageState();
}

enum _ShelfSort { recentRead, recentAdded, title }

/// 立体书架离开缓存区后仍保留在同一位置，避免滚回顶部时重建整排书脊、
/// 重新解码封面并重播入场动画。
class _KeepShelfPreviewAlive extends StatefulWidget {
  const _KeepShelfPreviewAlive({required this.child});

  final Widget child;

  @override
  State<_KeepShelfPreviewAlive> createState() => _KeepShelfPreviewAliveState();
}

class _KeepShelfPreviewAliveState extends State<_KeepShelfPreviewAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _ShelfPageState extends State<ShelfPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _modeTransition;
  final _gridViewport = ValueNotifier<BookGridViewport?>(null);
  late bool _lastCacheOnly;
  final _cacheAvailability = ValueNotifier(0);
  Set<int> _availableIds = const {};
  bool _cacheLoaded = false, _cacheFailed = false;
  OfflineNovelRepository? get _offline =>
      widget.repository is OfflineNovelRepository
      ? widget.repository as OfflineNovelRepository
      : null;
  bool get _cacheOnly =>
      widget.navigation?.readableShelfOnly ??
      (state.localReaderMode ||
          (state.adaptWhenOffline && _offline?.offline == true));
  bool _lastCombined = false;
  final Map<int, Future<Novel?>> _requests = {};
  late Map<int, Novel> _bookIndex;
  ({Set<int> all, List<int> saved, List<int> featured})? _projection;
  Map<String, String>? _shelfCategoryCache;
  String? _projectionQuery;
  String? _previewKey;
  Future<List<Novel>>? _previewRequest;
  final _query = TextEditingController();
  bool _standaloneSearch = false;

  _ShelfSort get _sort =>
      _ShelfSort.values.firstWhere((sort) => sort.name == state.shelfSort);
  LibraryState get state => widget.state;
  late final _changes = Listenable.merge([
    state,
    state.historyChanges,
    state.shelfViewChanges,
    if (widget.navigation != null) widget.navigation!,
    _cacheAvailability,
    state.organization,
    if (_offline?.local != null) _offline!.local!,
  ]);

  @override
  void initState() {
    super.initState();
    _bookIndex = {for (final book in widget.books) book.id: book};
    _changes.addListener(_invalidateProjection);
    _modeTransition = AnimationController(
      vsync: this,
      duration: NovelMotion.enter,
      value: 1,
    );
    _lastCacheOnly = _cacheOnly;
    _lastCombined = state.combinedShelf;
    _offline?.addListener(_offlineCacheChanged);
    widget.navigation?.addListener(_modeChanged);
    state.navigationChanges.addListener(_modeChanged);
    if (state.combinedShelf && _offline != null) {
      unawaited(_offline!.loadCache().catchError((Object _) {}));
    }
  }

  @override
  void didUpdateWidget(ShelfPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _bookIndex = {for (final book in widget.books) book.id: book};
    _invalidateProjection();
  }

  void _invalidateProjection() {
    _projection = null;
    _shelfCategoryCache = null;
  }

  /// 供 part 里的 extension 触发布局；extension 不能直接调用 protected 的 setState。
  void _rebuild([VoidCallback? change]) => setState(change ?? () {});

  void _modeChanged() {
    if (_lastCacheOnly == _cacheOnly && _lastCombined == state.combinedShelf) {
      return;
    }
    _lastCacheOnly = _cacheOnly;
    _lastCombined = state.combinedShelf;
    if (state.combinedShelf && _offline?.cache.loaded == false) {
      unawaited(_offline!.loadCache().catchError((Object _) {}));
    }
    if (state.effectiveReduceMotion ||
        MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      _modeTransition.value = 1;
    } else {
      _modeTransition.forward(from: 0);
    }
  }

  Widget _modeMotion(int index, Widget child) => AnimatedBuilder(
    animation: _modeTransition,
    child: child,
    builder: (context, child) {
      final delay = (index * .07).clamp(0.0, .24);
      final progress = Curves.easeOutCubic.transform(
        ((_modeTransition.value - delay) / (1 - delay)).clamp(0.0, 1.0),
      );
      return Transform.translate(
        offset: Offset(-8, 10) * (1 - progress),
        child: child,
      );
    },
  );

  void _offlineCacheChanged() {
    if (!_cacheOnly && !state.combinedShelf) return;
    final source = _offline!;
    final ids = {
      for (final book in source.cache.books)
        if (book.cachedCount > 0) book.novel.id,
    };
    final loaded = source.cache.loaded;
    final failed = source.cacheError != null;
    if (setEquals(ids, _availableIds) &&
        loaded == _cacheLoaded &&
        failed == _cacheFailed) {
      return;
    }
    _availableIds = ids;
    _cacheLoaded = loaded;
    _cacheFailed = failed;
    _cacheAvailability.value++;
  }

  @override
  void dispose() {
    _changes.removeListener(_invalidateProjection);
    widget.navigation?.removeListener(_modeChanged);
    state.navigationChanges.removeListener(_modeChanged);
    _modeTransition.dispose();
    _offline?.removeListener(_offlineCacheChanged);
    _cacheAvailability.dispose();
    _gridViewport.dispose();
    _query.dispose();
    super.dispose();
  }

  bool _matches(int id, String term) {
    if (_cacheOnly && _offline?.availableOffline(id) != true) return false;
    final book = _known(id);
    if (!bookshelfMatchesCategory(id, state, book: book)) return false;
    if (term.isNotEmpty &&
        !'$id ${book?.title ?? ''} ${book?.author ?? ''}'
            .toLowerCase()
            .contains(term)) {
      return false;
    }
    final read = state.hasRead(id);
    final finished = book != null && state.finishedReading(book);
    // 分类本身已是阅读状态时不再叠加「阅读状态」筛选，避免结果为空。
    if (LocalLibraryPreferences.isReadingFilter(
      state.organization.shelfSelected,
    )) {
      return true;
    }
    return switch (state.shelfFilter) {
      'unread' => !read,
      'reading' => read && !finished,
      'finished' => finished,
      _ => true,
    };
  }

  Novel? _known(int id) {
    final local = _offline?.local?.book(id);
    if (local != null) return local;
    if (_cacheOnly || state.combinedShelf) {
      final cached = _offline?.cache.book(id)?.novel;
      if (cached != null) return cached;
    }
    final cached = state.cachedNovel(id);
    if (cached != null) return cached;
    return _bookIndex[id];
  }

  Future<Novel?> _resolve(int id) async {
    final book = await widget.repository.find(id);
    if (book != null) await state.rememberNovel(book);
    return book;
  }

  Future<List<Novel>> _resolvePreview(List<int> ids) async {
    final resolved = <int, Novel>{};
    var cursor = 0;
    Future<void> next() async {
      while (cursor < ids.length) {
        final id = ids[cursor++];
        try {
          final book =
              _known(id) ?? await _requests.putIfAbsent(id, () => _resolve(id));
          if (book != null) resolved[id] = book;
        } catch (_) {
          // Failed books keep the existing retry/remove actions in the list.
        }
      }
    }

    await Future.wait(List.generate(ids.length.clamp(0, 4), (_) => next()));
    return [
      for (final id in ids)
        if (resolved[id] != null) resolved[id]!,
    ];
  }

  ({Set<int> all, List<int> saved, List<int> featured}) _projectBooks() {
    final query = _query.text.trim().toLowerCase();
    if (_projection != null && _projectionQuery == query) return _projection!;
    final all = bookshelfIds(
      state,
      _offline,
      readableOnly: _cacheOnly,
      filterCategory: false,
    );
    final saved = all.where((id) => _matches(id, query)).toList();
    final sort = _sort;
    // Resolve sort keys once. In a large shelf, comparators otherwise repeat
    // source lookups O(n log n) times and previously scanned widget.books too.
    final added = <int, int>{};
    int addedAt(int id) => added[id] ??= _addedAt(id);
    final read = sort == _ShelfSort.recentRead
        ? {for (final id in saved) id: state.lastReadAt(id)}
        : const <int, int>{};
    final titles = sort == _ShelfSort.title
        ? {for (final id in saved) id: _known(id)?.title ?? '$id'}
        : const <int, String>{};
    saved.sort((a, b) {
      // 置顶的书籍永远排在前面，其余按当前排序。
      final pinned = BookOverride.pinOrder(
        state.bookOverrides.isPinned(a),
        state.bookOverrides.isPinned(b),
      );
      if (pinned != 0) return pinned;
      final result = switch (sort) {
        _ShelfSort.recentRead => read[b]!.compareTo(read[a]!),
        _ShelfSort.recentAdded => addedAt(b).compareTo(addedAt(a)),
        _ShelfSort.title => titles[a]!.compareTo(titles[b]!),
      };
      if (result != 0) return result;
      final order = addedAt(b).compareTo(addedAt(a));
      return order != 0 ? order : a.compareTo(b);
    });
    final content = state.shelfContent;
    final contentCategory = content.followCollection
        ? '_all'
        : _shelfContentCategory;
    final featured = content.followCollection
        ? saved
        : bookshelfIds(
                state,
                _offline,
                readableOnly: _cacheOnly,
                filterSource: false,
                filterCategory: false,
              )
              .where(
                (id) =>
                    bookshelfMatchesSource(
                      id,
                      state,
                      _offline,
                      source: content.source,
                    ) &&
                    bookshelfMatchesCategory(
                      id,
                      state,
                      book: _known(id),
                      category: contentCategory,
                    ) &&
                    (LocalLibraryPreferences.isReadingFilter(contentCategory) ||
                        shelfContentMatchesReading(
                          id,
                          _known(id),
                          state,
                          content.readingFilter,
                        )),
              )
              .toList();
    if (!content.followCollection) {
      sortShelfContentIds(
        featured,
        content.sort,
        readAt: state.lastReadAt,
        addedAt: _addedAt,
        title: (id) => _known(id)?.title ?? '$id',
      );
    }
    _projectionQuery = query;
    return _projection = (all: all, saved: saved, featured: featured);
  }

  Map<String, String> get _shelfContentCategories =>
      _shelfCategoryCache ??= _buildShelfContentCategories();

  Map<String, String> _buildShelfContentCategories() {
    final organization = state.organization;
    return {
      ...organization.mergedShelfCategories,
      if (shelfContentDynamicCategoryLabel(state.shelfContent.category)
          case final label?)
        if (!organization.enabledCategories.containsKey(
          state.shelfContent.category,
        ))
          state.shelfContent.category: label,
    };
  }

  String get _shelfContentCategory =>
      _shelfContentCategories.containsKey(state.shelfContent.category)
      ? state.shelfContent.category
      : LocalLibraryPreferences.all;

  int _addedAt(int id) => isLocalBook(id)
      ? _offline?.local?.importedAt(id) ?? 0
      : state.addedAt(id);

  @override
  Widget build(BuildContext context) => ActiveListenableBuilder(
    listenable: _changes,
    builder: (context) {
      final (:all, :saved, :featured) = _projectBooks();
      final cacheLoading =
          (_cacheOnly || state.combinedShelf) &&
          _offline?.cache.loaded == false &&
          _offline?.cacheError == null;
      final grid = state.shelfViewMode.isGrid;
      final hasShelf = state.shelfViewMode.hasShelf;
      final showCollection = state.shelfViewMode.showsCollection;
      final collectionItems = showCollection
          ? (saved.isEmpty ? 1 : saved.length)
          : 0;
      final leadingCount = hasShelf ? 2 + (showCollection ? 1 : 0) : 1;
      return Stack(
        children: [
          GlassHeaderLayout(
            showHeader: widget.showHeader,
            header: widget.buildHeader(
              context,
              search: () =>
                  setState(() => _standaloneSearch = !_standaloneSearch),
              onSelect: openBatch,
              onLayoutSettings: _openShelfSettings,
            ),
            body: CompactMainPageControls(
              enabled: widget.compactMainPageControls,
              child: cacheLoading
                  ? LibrarySkeleton(
                      featured: hasShelf,
                      collection: showCollection,
                      grid: grid,
                      gridDensity: state.shelfGridDensity,
                    )
                  : _cacheOnly &&
                        _offline?.cache.loaded == false &&
                        _offline?.cacheError != null
                  ? ContentNotice(
                      icon: CupertinoIcons.exclamationmark_triangle,
                      title: '离线书库暂未载入',
                      message: '缓存目录读取失败，请重试',
                      onRetry: () =>
                          _offline!.loadCache().catchError((Object _) {}),
                    )
                  : BookCollectionView.builder(
                      key: const PageStorageKey('shelf'),
                      shareRowGlass: !grid,
                      grid: grid,
                      gridDensity: state.shelfGridDensity,
                      onGridViewport: (v) => _gridViewport.value = v,
                      leadingCount: leadingCount,
                      padding: EdgeInsets.fromLTRB(
                        24,
                        MediaQuery.paddingOf(context).top +
                            FrostedHeader.toolbarHeight +
                            20,
                        24,
                        DockLayout.scrollPaddingOf(context),
                      ),
                      itemCount: leadingCount + collectionItems,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 22),
                            child: hasShelf
                                ? BookCollectionRegionToolbar(
                                    title: '立体书架',
                                    category:
                                        state.shelfContent.followCollection
                                        ? state.organization.nameOf(
                                            state.organization.shelfSelected,
                                          )
                                        : _shelfContentCategories[_shelfContentCategory] ??
                                              '全部书籍',
                                    count: featured.length,
                                    categoryKey: const ValueKey(
                                      'shelf-upper-category',
                                    ),
                                    onCategory: _upperShelfCategories,
                                  )
                                : _lowerShelfToolbar(saved.length),
                          );
                        }
                        if (hasShelf && index == 1) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 24),
                            child: featured.isNotEmpty
                                ? _preview(featured)
                                : AppText(
                                    state.shelf.isEmpty
                                        ? '书架还空着，点右上角搜索图书加入'
                                        : '立体书架暂无符合条件的书籍',
                                    style: const TextStyle(fontSize: 13),
                                  ),
                          );
                        }
                        if (showCollection &&
                            hasShelf &&
                            index == leadingCount - 1) {
                          return Padding(
                            padding: EdgeInsets.only(bottom: 16),
                            child: _lowerShelfToolbar(saved.length),
                          );
                        }
                        if (showCollection &&
                            saved.isEmpty &&
                            index == leadingCount) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 40),
                            child: SizedBox(
                              height: 220,
                              child: ContentNotice(
                                icon: CupertinoIcons.book,
                                title:
                                    all.isNotEmpty ||
                                        state.combinedShelf &&
                                            state.shelfSourceFilter != 'all'
                                    ? '没有符合条件的书'
                                    : _cacheOnly
                                    ? '没有可离线阅读的书'
                                    : state.shelf.isEmpty
                                    ? '书架还空着'
                                    : '没有符合条件的书',
                                message: _cacheOnly
                                    ? state.combinedShelf
                                          ? '已缓存的收藏和本地导入书籍会显示在这里'
                                          : '已缓存正文的收藏会显示在这里，本地导入请到「本地」阅读'
                                    : state.combinedShelf && all.isEmpty
                                    ? '收藏喜欢的书，或点击右上角更多按钮导入书籍'
                                    : state.shelf.isEmpty
                                    ? '在发现页收藏喜欢的书'
                                    : '试试其他关键词或切回全部',
                                secondaryAction:
                                    state.shelf.isNotEmpty &&
                                        (state.shelfFilter != 'all' ||
                                            state.shelfSourceFilter != 'all')
                                    ? GlassTextButton(
                                        onPressed: () => unawaited(
                                          state.setShelfView(
                                            filter: 'all',
                                            source: 'all',
                                          ),
                                        ),
                                        child: const AppText('清除筛选'),
                                      )
                                    : null,
                              ),
                            ),
                          );
                        }
                        final rowIndex = index - leadingCount;
                        final id = saved[rowIndex];
                        final book = _known(id);
                        return FutureBuilder<Novel?>(
                          key: ValueKey('shelf-resolve-$id'),
                          initialData: book,
                          future: book == null
                              ? _requests.putIfAbsent(id, () => _resolve(id))
                              : _requests[id],
                          builder: (context, snapshot) {
                            final resolved = book ?? snapshot.data;
                            final pending =
                                snapshot.connectionState !=
                                ConnectionState.done;
                            return _modeMotion(
                              rowIndex,
                              LoadedContentSequence(
                                generation: resolved?.id,
                                child: resolved != null
                                    ? LoadedContentItem(
                                        index: rowIndex,
                                        placeholder: grid
                                            ? const BookGridSkeleton()
                                            : const BookRowSkeleton(),
                                        child: grid
                                            ? _gridRow(context, resolved)
                                            : _row(context, resolved),
                                      )
                                    : _unresolvedRow(
                                        id,
                                        pending: pending,
                                        grid: grid,
                                      ),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ),
        ],
      );
    },
  );

  /// 书架不在原地多选，也不接管长按：批量整理一律从页面入口进入独立页面。
  void openBatch() => openShelfBatch(
    context,
    state: state,
    repository: widget.repository,
    books: widget.books,
    readableOnly: _cacheOnly,
  );

  Widget _lowerShelfToolbar(int count) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      BookCollectionRegionToolbar(
        title: state.shelfViewMode.isGrid ? '图书宫格' : '图书列表',
        category: state.organization.nameOf(state.organization.shelfSelected),
        count: count,
        categoryKey: const ValueKey('shelf-category'),
        onCategory: _lowerShelfCategories,
      ),
      if (_standaloneSearch) ...[
        const SizedBox(height: 12),
        AppSearchField(
          inputKey: const ValueKey('shelf-search'),
          controller: _query,
          hint: '在下方书目中查找书名、作者或 ID',
          onChanged: (_) => setState(() {}),
        ),
      ],
    ],
  );

  Future<void> _lowerShelfCategories() {
    final ids = bookshelfIds(
      state,
      _offline,
      readableOnly: _cacheOnly,
      filterSource: false,
      filterCategory: false,
    );
    return showBookCategories(
      context,
      state.organization,
      shelf: true,
      counts: countShelfCategories(ids, state, bookOf: _known),
      reduceMotion: state.reduceMotion,
    );
  }

  Future<void> _upperShelfCategories() async {
    final chosen = await chooseBookCollectionRegionCategory(
      context,
      options: _shelfContentCategories,
      selected: state.shelfContent.followCollection
          ? state.organization.shelfSelected
          : _shelfContentCategory,
      reduceMotion: state.reduceMotion,
    );
    if (chosen != null && mounted) {
      await _saveShelfContent(
        state.shelfContent.copyWith(followCollection: false, category: chosen),
      );
    }
  }

  /// 按自定义标签筛选书架；标签来自「编辑书籍信息」里填写的标签。
  Future<void> _pickTagFilter() async {
    final counts = <String, int>{};
    for (final id in state.shelf) {
      for (final tag in state.bookOverrides.tagsOf(id)) {
        counts[tag] = (counts[tag] ?? 0) + 1;
      }
    }
    if (!mounted) return;
    if (counts.isEmpty) {
      showNovelFeedback(context, '还没有自定义标签：在书籍详情里编辑标签后再筛选');
      return;
    }
    final current = LocalLibraryPreferences.categoryTag(
      state.organization.shelfSelected,
    );
    final names = counts.keys.toList()..sort();
    final chosen = await showJellySheet<String>(
      context: context,
      reduceMotion: state.reduceMotion,
      maxHeight: MediaQuery.sizeOf(context).height * .7,
      builder: (sheet) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const ArchiveSection(title: '按标签筛选', code: 'LIBRARY / TAGS'),
            const SizedBox(height: 12),
            GlassTextButton(
              key: const ValueKey('shelf-tag-clear'),
              selected: current == null,
              onPressed: () => Navigator.pop(sheet, ''),
              child: const AppText('全部标签'),
            ),
            for (final name in names)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: GlassTextButton(
                  selected: current == name,
                  onPressed: () => Navigator.pop(
                    sheet,
                    LocalLibraryPreferences.tagCategory(name),
                  ),
                  child: AppText('$name · ${counts[name]} 本'),
                ),
              ),
          ],
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    try {
      await state.organization.select(
        chosen.isEmpty ? LocalLibraryPreferences.all : chosen,
        shelf: true,
      );
    } on FormatException catch (error) {
      if (mounted) showNovelFeedback(context, error.message);
    }
  }

  /// 布局、筛选、排序和立体书架偏好统一收进一个弹层，页面只保留一个入口。
  Future<void> _openShelfSettings() => showJellySheet<void>(
    context: context,
    reduceMotion: state.reduceMotion,
    heightFactor: .88,
    builder: (_) => AnimatedBuilder(
      animation: Listenable.merge([
        state.shelfViewChanges,
        state.organization,
        _gridViewport,
      ]),
      builder: (context, _) {
        void save({
          String? layout,
          String? filter,
          String? source,
          String? sort,
        }) {
          unawaited(
            state
                .setShelfView(
                  layout: layout,
                  filter: filter,
                  source: source,
                  sort: sort,
                )
                .catchError((Object _) {
                  if (mounted) showNovelFeedback(this.context, '书架偏好保存失败，请重试');
                }),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassTextButton(
                key: const ValueKey('shelf-tag-filter'),
                onPressed: _pickTagFilter,
                child: AppText(switch (LocalLibraryPreferences.categoryTag(
                  state.organization.shelfSelected,
                )) {
                  final tag? => '标签筛选 · $tag',
                  null => '按标签筛选',
                }),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const AppText(
                          '隐藏空分类',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        AppText(
                          '分类选择器不再列出没有书籍的分类，管理页仍可查看',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.3,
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
                    key: const ValueKey('shelf-hide-empty-categories'),
                    value: state.organization.hideEmptyCategories,
                    onChanged: (value) => unawaited(
                      state.organization
                          .setHideEmptyCategories(value)
                          .catchError((Object _) {
                            if (mounted) {
                              showNovelFeedback(this.context, '分类偏好保存失败，请重试');
                            }
                          }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              BookCollectionViewOptions(
                target: BookCollectionViewTarget.all,
                allowShelfOnly: true,
                mode: state.shelfViewMode,
                gridDensity: state.shelfGridDensity,
                gridViewport: _gridViewport.value,
                shelfPreferences: state.shelfPreferences,
                shelfContent: state.shelfContent,
                shelfCategoryOptions: _shelfContentCategories,
                shelfSourceOptions: state.combinedShelf
                    ? const {
                        'all': '全部来源',
                        'local': '本地导入',
                        'cached': '已缓存',
                        'online': '在线收藏',
                      }
                    : const {},
                shelfContentHint: state.shelfViewMode.showsCollection
                    ? '仅调整上方立体书架；下方列表保留自己的分类、筛选和排序。'
                    : '筛选和排序仅应用于立体书架。',
                reduceMotion: state.reduceMotion,
                onModeChanged: (mode) => _saveShelfView(mode: mode),
                onGridDensityChanged: (density) =>
                    _saveShelfView(density: density),
                onShelfPreferencesChanged: (preferences) =>
                    _saveShelfView(shelfPreferences: preferences),
                onShelfContentChanged: _saveShelfContent,
              ),
              if (state.shelfViewMode.showsCollection) ...[
                const SizedBox(height: 28),
                LibraryViewOptionsContent(
                  showView: false,
                  shelf: state.shelfLayout == 'shelf',
                  reading: state.shelfFilter,
                  sort: state.shelfSort,
                  source: state.combinedShelf ? state.shelfSourceFilter : null,
                  gridDensity: state.shelfGridDensity,
                  gridViewport: _gridViewport.value,
                  headerTitle: '下方列表',
                  headerCode: 'LIBRARY / LIST',
                  onView: (v) => save(layout: v ? 'shelf' : 'list'),
                  onReading: (v) => save(filter: v),
                  onSource: (v) => save(source: v),
                  onSort: (v) => save(sort: v),
                  footer:
                      state.combinedShelf &&
                          _offline?.local?.books.isNotEmpty == true
                      ? GlassTextButton(
                          key: const ValueKey('shelf-manage-local'),
                          onPressed: () => openLocalBookBatch(
                            context,
                            books: _offline!.local!,
                            library: state,
                          ),
                          child: const AppText('批量整理本地书'),
                        )
                      : null,
                ),
                const SizedBox(height: 28),
                const ArchiveSection(title: '列表显示', code: 'LIBRARY / ROW'),
                _rowDisplaySection(context),
              ],
              const SizedBox(height: 20),
              GlassTextButton(
                key: const ValueKey('shelf-manage-categories'),
                onPressed: () {
                  Navigator.pop(context);
                  final ids = bookshelfIds(
                    state,
                    _offline,
                    filterSource: false,
                    filterCategory: false,
                  );
                  unawaited(
                    openBookGroupManager(
                      this.context,
                      organization: state.organization,
                      reduceMotion: state.reduceMotion,
                      bookIds: ids,
                      categoryCounts: () =>
                          countShelfCategories(ids, state, bookOf: _known),
                    ),
                  );
                },
                child: const AppText('管理分类'),
              ),
            ],
          ),
        );
      },
    ),
  );

  Future<void> _saveShelfContent(BookShelfContentPreferences value) async {
    try {
      await state.setShelfContent(value);
    } catch (_) {
      if (mounted) showNovelFeedback(context, '立体书架偏好保存失败，请重试');
    }
  }

  Future<void> _saveShelfView({
    BookCollectionMode? mode,
    BookGridDensity? density,
    BookShelfPreferences? shelfPreferences,
  }) async {
    try {
      await state.setShelfView(
        mode: mode,
        gridDensity: density,
        shelfPreferences: shelfPreferences,
      );
    } catch (_) {
      if (mounted) showNovelFeedback(context, '视图偏好保存失败，请重试');
    }
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.state,
    this.repository,
    this.showHeader = true,
  });
  final LibraryState state;
  final NovelRepository? repository;
  final bool showHeader;

  Widget buildHeader(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: const ArchiveMasthead(title: '设置', code: 'SYSTEM / PREFERENCES'),
  );

  @override
  Widget build(BuildContext context) => ActiveListenableBuilder(
    listenable: state.settingsChanges,
    builder: (context) => GlassHeaderLayout(
      showHeader: showHeader,
      header: buildHeader(context),
      body: ListView(
        key: const PageStorageKey('settings'),
        padding: EdgeInsets.fromLTRB(
          24,
          MediaQuery.paddingOf(context).top + FrostedHeader.toolbarHeight + 20,
          24,
          MediaQuery.paddingOf(context).bottom + 120,
        ),
        children: [
          _sectionEntry(
            context,
            id: 'usage',
            title: '使用方式',
            subtitle: '启动与续读、书架及离线适配',
            code: 'SYSTEM / USAGE',
            icon: CupertinoIcons.square_grid_2x2,
            options: _usageOptions,
          ),
          const SizedBox(height: 14),
          _sectionEntry(
            context,
            id: 'reading',
            title: '阅读与外观',
            subtitle: '外观模式、主题配色、字体与听书',
            code: 'SYSTEM / READING',
            icon: CupertinoIcons.textformat,
            options: _readingOptions,
          ),
          const SizedBox(height: 14),
          FeatureEntry(
            key: const ValueKey('settings-replace-rules'),
            title: '替换净化',
            subtitle: '按书名或书源批量替换章节标题与正文',
            icon: CupertinoIcons.wand_stars,
            onTap: () => pushNovelPage<void>(
              context,
              ReplaceRulesPage(
                store: ReplaceRuleStore.shared,
                reduceMotion: state.reduceMotion,
              ),
              reduceMotion: state.reduceMotion,
              slot: ('settings', 'replace-rules'),
            ),
          ),
          const SizedBox(height: 14),
          FeatureEntry(
            key: const ValueKey('settings-dict-rules'),
            title: '字典规则',
            subtitle: '管理在线查词规则，并与离线词典合并显示',
            icon: CupertinoIcons.globe,
            onTap: () => pushNovelPage<void>(
              context,
              DictRulesPage(
                store: DictRuleStore.shared,
                reduceMotion: state.reduceMotion,
              ),
              reduceMotion: state.reduceMotion,
              slot: ('settings', 'dict-rules'),
            ),
          ),
          const SizedBox(height: 14),
          FeatureEntry(
            key: const ValueKey('settings-txt-toc-rules'),
            title: 'TXT 目录规则',
            subtitle: '管理分章、分卷正则并选择用于本地 TXT 导入',
            icon: CupertinoIcons.list_bullet,
            onTap: () => pushNovelPage<void>(
              context,
              TxtTocRulesPage(
                store: TxtTocRuleStore.shared,
                reduceMotion: state.reduceMotion,
              ),
              reduceMotion: state.reduceMotion,
              slot: ('settings', 'txt-toc-rules'),
            ),
          ),
          const SizedBox(height: 14),
          _sectionEntry(
            context,
            id: 'effects',
            title: '性能与动效',
            subtitle: '振动反馈、帧率偏好与动态效果',
            code: 'SYSTEM / EFFECTS',
            icon: CupertinoIcons.speedometer,
            options: _effectsOptions,
          ),
          const SizedBox(height: 14),
          if (LanSyncScope.maybeOf(context) case final sync?) ...[
            FeatureEntry(
              key: const ValueKey('settings-lan-sync'),
              title: '局域网续读',
              subtitle: '连接自己的设备，接着上次的位置阅读',
              icon: CupertinoIcons.wifi,
              onTap: () => pushNovelPage<void>(
                context,
                LanReadingPage(sync: sync, reduceMotion: state.reduceMotion),
                reduceMotion: state.reduceMotion,
                slot: ('settings', 'lan-reading'),
              ),
            ),
            const SizedBox(height: 14),
          ],
          FeatureEntry(
            key: const ValueKey('settings-reading-widgets'),
            title: '小组件',
            subtitle: '配置桌面上的阅读主题与隐私',
            icon: CupertinoIcons.square_grid_2x2,
            onTap: () => pushNovelPage<void>(
              context,
              ReadingWidgetSettingsPage(state: state),
              reduceMotion: state.reduceMotion,
              slot: ('settings', 'reading-widgets'),
            ),
          ),
          const SizedBox(height: 14),
          _sectionEntry(
            context,
            id: 'data',
            title: '数据与存储',
            subtitle: '阅读历史、缓存管理与备份恢复',
            code: 'SYSTEM / STORAGE',
            icon: CupertinoIcons.folder,
            options: _dataOptions,
          ),
        ],
      ),
    ),
  );
}

class InlineSearchResults extends StatelessWidget {
  const InlineSearchResults({
    super.key,
    required this.state,
    required this.repository,
    required this.feed,
    required this.onOpenBook,
    this.onRecall,
    this.emptyQueryTitle = '你可能会喜欢',
    this.showSources = false,
    this.fromCache = false,
    this.allowBlockedTags = false,
    this.allowShelfQuickAdd = false,
    this.sourceScopeLabel,
    this.onOpenSourceScope,
    this.topInset,
  });
  final LibraryState state;
  final NovelRepository repository;
  final NovelFeedController feed;
  final VoidCallback onOpenBook;
  final ValueChanged<String>? onRecall;
  final String emptyQueryTitle;
  final bool showSources, fromCache, allowBlockedTags, allowShelfQuickAdd;
  final String? sourceScopeLabel;
  final VoidCallback? onOpenSourceScope;
  final double? topInset;

  double _topInset(BuildContext context) =>
      topInset ??
      MediaQuery.paddingOf(context).top + FrostedHeader.toolbarHeight + 20;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: feed,
    builder: (context, _) => feed.searchGroups.isNotEmpty
        ? _buildGroupedResults(context)
        : LoadedContentSequence(
            generation: feed.resultReplacesRetained
                ? null
                : feed.resultRevision,
            firstIndex: feed.resultStartIndex == 0
                ? 0
                : feed.resultStartIndex + 1,
            child: _buildResults(context),
          ),
  );

  Widget _buildGroupedResults(BuildContext context) => FeedRefresh(
    feed: feed,
    child: CustomScrollView(
      key: PageStorageKey(('grouped-search-results', feed.query)),
      clipBehavior: LibraryReflowScope.clipOf(context),
      physics: const AlwaysScrollableScrollPhysics(),
      cacheExtent: BookCollectionLayout.cacheExtentFor(
        MediaQuery.sizeOf(context).width - 48,
        base: 250,
      ),
      slivers: [
        SliverPadding(
          padding: featurePadding(context),
          sliver: SliverMainAxisGroup(
            slivers: [
              if (allowBlockedTags)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        BlockedTagsButton(
                          key: const ValueKey('search-blocked-tags-manage'),
                          state: state,
                          feed: feed,
                          compact: true,
                        ),
                        if (feed.blockedItemCount > 0) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: AppText(
                              '当前已隐藏 ${feed.blockedItemCount} 条结果',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              for (final group in feed.searchGroups)
                LoadedContentSequence(
                  key: ValueKey('search-group-${group.searchField.name}'),
                  generation: group.resultReplacesRetained
                      ? null
                      : group.resultRevision,
                  firstIndex: group.resultStartIndex + 1,
                  child: SliverMainAxisGroup(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.only(
                            top: group.searchField == BookSearchField.title
                                ? 0
                                : 20,
                            bottom: 10,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: AppText(
                                  group.searchField.label,
                                  key: ValueKey(
                                    'search-group-heading-${group.searchField.name}',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (group.hasLoaded || group.items.isNotEmpty)
                                AppText(
                                  group.hasBlockedTags
                                      ? '已显示 ${group.items.length}'
                                      : group.totalItems == null ||
                                            group.error != null ||
                                            group.searchNotice != null
                                      ? '已找到 ${group.items.length}'
                                      : '${group.totalItems} 个结果',
                                  style: TextStyle(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                    fontSize: 13,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      BookCollectionSliver(
                        itemCount: group.items.length,
                        itemBuilder: (context, index) {
                          final book = group.items[index];
                          final hero = CoverHeroTag(group, book.id);
                          return LoadedContentItem(
                            index: index + 1,
                            placeholder: const BookRowSkeleton(),
                            child: NovelRow(
                              key: ValueKey((
                                'search-group-book',
                                group.searchField,
                                book.id,
                              )),
                              novel: book,
                              sourceText: _searchSourceText(book),
                              sourceLabel: showSources
                                  ? bookshelfSource(
                                      book.id,
                                      repository is OfflineNovelRepository
                                          ? repository as OfflineNovelRepository
                                          : null,
                                    )
                                  : null,
                              trailing: _rowTrailing(context, book),
                              coverHeroTag: hero,
                              onTap: () {
                                onOpenBook();
                                openDetail(
                                  context,
                                  book,
                                  state,
                                  repository,
                                  coverHeroTag: hero,
                                  fromCache: fromCache,
                                );
                              },
                            ),
                          );
                        },
                      ),
                      SliverToBoxAdapter(
                        child: _SearchGroupFooter(
                          feed: group,
                          reduceMotion: state.reduceMotion,
                          onManageBlockedTags: allowBlockedTags
                              ? () => showBlockedTagsSettings(
                                  context,
                                  state: state,
                                  feed: feed,
                                )
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _rowTrailing(BuildContext context, Novel book) {
    if (!allowShelfQuickAdd || isLocalBook(book.id)) {
      return const ArchiveIcon(CupertinoIcons.chevron_right, size: 15);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SearchShelfAction(state: state, book: book),
        const SizedBox(width: 4),
        const ArchiveIcon(CupertinoIcons.chevron_right, size: 15),
      ],
    );
  }

  Widget _buildResults(BuildContext context) {
    final books = feed.items;
    final searchProgress = feed.searchProgressLabel;
    if (books.isEmpty &&
        feed.query.isEmpty &&
        onRecall != null &&
        state.recentSearches.isNotEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(24, _topInset(context), 24, 24),
        children: [
          RecentSearches(state: state, onRecall: onRecall!),
          if (feed.loading && !feed.hasLoaded)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: BookCollectionSkeleton(rows: 2),
            )
          else if (feed.error != null)
            Column(
              children: [
                const AppText('推荐载入失败，仍可搜索书名或作者'),
                GlassTextButton(
                  onPressed: feed.retry,
                  child: const AppText('重试'),
                ),
              ],
            )
          else
            const AppText('搜索书名或作者，开始寻找故事。'),
        ],
      );
    }
    if (books.isEmpty && feed.loading && !feed.hasLoaded) {
      return SearchSkeleton(
        status: feed.searchProgressLabel ?? feed.tagProgressLabel,
      );
    }
    if (books.isEmpty && feed.error != null) {
      return ContentNotice(
        icon: CupertinoIcons.wifi_exclamationmark,
        title: feed.query.isEmpty ? '推荐载入失败' : '搜索失败，请稍后重试',
        message: feed.failureMessage,
        onRetry: feed.retry,
      );
    }
    if (books.isEmpty) {
      if (feed.blockedItemCount > 0) {
        return ContentNotice(
          icon: CupertinoIcons.eye_slash,
          title: '当前结果已被标签屏蔽',
          message: '可管理屏蔽标签，或继续加载后续结果。',
          secondaryAction: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (allowBlockedTags)
                BlockedTagsButton(
                  key: const ValueKey('search-blocked-tags-manage'),
                  state: state,
                  feed: feed,
                  label: '管理屏蔽标签',
                ),
              if (feed.loading)
                const AppText('正在加载…')
              else if (feed.hasMore)
                GlassTextButton(
                  key: const ValueKey('search-blocked-tags-more'),
                  onPressed: feed.loadMore,
                  child: const AppText('继续加载'),
                ),
            ],
          ),
        );
      }
      final scopeHint = sourceScopeLabel == null
          ? ''
          : '\n当前范围：$sourceScopeLabel';
      if (feed.query.isEmpty) {
        final failureScope = feed.failureScopeLabel;
        return ContentNotice(
          icon: failureScope == null
              ? CupertinoIcons.search
              : CupertinoIcons.wifi_exclamationmark,
          title: failureScope == null ? '暂无推荐内容' : '推荐载入失败',
          message: failureScope == null
              ? '试试搜索书名或作者。'
              : '$failureScope暂时无法载入，仍可搜索书名或作者。',
          onRetry: failureScope == null ? null : feed.refresh,
        );
      }
      return ContentNotice(
        icon: CupertinoIcons.search,
        title: feed.searchNotice == null ? '没有找到相关故事' : '部分书源搜索失败',
        message: (feed.searchNotice ?? '试试更短的书名或作者名') + scopeHint,
        onRetry: feed.searchNotice == null ? null : feed.refresh,
        secondaryAction: sourceScopeLabel == null || onOpenSourceScope == null
            ? null
            : GlassTextButton(
                compact: true,
                onPressed: onOpenSourceScope,
                child: const AppText('调整搜索范围'),
              ),
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth == 0 &&
            !feed.loading &&
            feed.hasMore &&
            feed.error == null &&
            notification.metrics.extentAfter < 400) {
          WidgetsBinding.instance.addPostFrameCallback((_) => feed.loadMore());
        }
        return false;
      },
      child: FeedRefresh(
        feed: feed,
        child: BookCollectionView.builder(
          key: PageStorageKey(
            'inline-search-results-${feed.searchField.name}-${feed.query}',
          ),
          leadingCount: 1,
          trailingCount: 1,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            22,
            _topInset(context),
            22,
            MediaQuery.paddingOf(context).bottom + 32,
          ),
          itemCount: books.length + 2,
          itemBuilder: (context, index) {
            if (index == 0) {
              return LoadedContentItem(
                index: 0,
                placeholder: const LoadingSkeleton(
                  layout: SkeletonLayout.actions,
                ),
                child: Padding(
                  padding: const EdgeInsets.only(left: 6, bottom: 7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (feed.query.isEmpty && onRecall != null)
                        RecentSearches(state: state, onRecall: onRecall!),
                      Row(
                        children: [
                          Expanded(
                            child: AppText(
                              feed.query.isEmpty
                                  ? emptyQueryTitle
                                  : feed.hasBlockedTags
                                  ? '已显示 ${books.length} 个结果'
                                  : '找到 ${feed.totalItems ?? books.length} 个结果',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 18,
                              ),
                            ),
                          ),
                          if (allowBlockedTags)
                            BlockedTagsButton(
                              key: const ValueKey('search-blocked-tags-manage'),
                              state: state,
                              feed: feed,
                              compact: true,
                            ),
                        ],
                      ),
                      if (feed.loading && searchProgress != null) ...[
                        const SizedBox(height: 8),
                        AppText(
                          searchProgress,
                          key: const ValueKey('source-search-progress'),
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (feed.searchNotice case final notice?) ...[
                        const SizedBox(height: 8),
                        AppText(
                          notice,
                          key: const ValueKey('search-partial-notice'),
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.6,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: GlassTextButton(
                            onPressed: feed.loading ? null : feed.refresh,
                            child: const AppText('重试搜索'),
                          ),
                        ),
                      ],
                      if (sourceScopeLabel case final label?) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: AppText(
                                '搜索范围：$label',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (onOpenSourceScope != null)
                              GlassTextButton(
                                compact: true,
                                onPressed: onOpenSourceScope,
                                child: const AppText('调整'),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }
            if (index == books.length + 1) {
              return FeedFooter(feed: feed, horizontalPadding: 0);
            }
            final book = books[index - 1];
            return LoadedContentItem(
              key: ValueKey(book.id),
              index: index,
              placeholder: const BookRowSkeleton(),
              child: NovelRow(
                novel: book,
                sourceText: _searchSourceText(book),
                sourceLabel: showSources
                    ? bookshelfSource(
                        book.id,
                        repository is OfflineNovelRepository
                            ? repository as OfflineNovelRepository
                            : null,
                      )
                    : null,
                trailing: _rowTrailing(context, book),
                coverHeroTag: CoverHeroTag(context, book.id),
                onTap: () {
                  onOpenBook();
                  openDetail(
                    context,
                    book,
                    state,
                    repository,
                    coverHeroTag: CoverHeroTag(context, book.id),
                    fromCache: fromCache,
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

String _searchSourceText(Novel book) {
  final name = book.source?.sourceName.trim() ?? '';
  if (name.isNotEmpty) return name;
  return isLocalBook(book.id) ? '本地' : '';
}

class _SearchShelfAction extends StatefulWidget {
  const _SearchShelfAction({required this.state, required this.book});

  final LibraryState state;
  final Novel book;

  @override
  State<_SearchShelfAction> createState() => _SearchShelfActionState();
}

class _SearchShelfActionState extends State<_SearchShelfAction> {
  bool _busy = false;

  Future<void> _add() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.state.setShelfMembership(
        widget.book.id,
        true,
        novel: widget.book,
      );
      if (mounted) {
        showNovelFeedback(context, '已加入书架', haptic: HapticCue.selection);
      }
    } catch (_) {
      if (mounted) showNovelFeedback(context, '加入书架失败，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.state,
    builder: (context, _) {
      final added = widget.state.contains(widget.book.id);
      return GlassIconButton(
        key: ValueKey('search-add-${widget.book.id}'),
        icon: added ? CupertinoIcons.checkmark : CupertinoIcons.bookmark,
        color: added ? Theme.of(context).colorScheme.primary : null,
        label: added ? '已在书架' : '加入书架',
        liveGlass: false,
        transparent: true,
        onPressed: added || _busy ? null : _add,
      );
    },
  );
}

class _SearchGroupFooter extends StatelessWidget {
  const _SearchGroupFooter({
    required this.feed,
    required this.reduceMotion,
    this.onManageBlockedTags,
  });
  final NovelFeedController feed;
  final bool reduceMotion;
  final VoidCallback? onManageBlockedTags;

  @override
  Widget build(BuildContext context) {
    final progress = feed.searchProgressLabel ?? feed.tagProgressLabel;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (feed.loading && !feed.refreshing) ...[
            if (progress != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppText(
                  progress,
                  key: const ValueKey('tag-search-progress'),
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            BookCollectionSkeleton(
              rows: 1,
              label: '正在搜索${feed.searchField.label}',
            ),
          ] else if (feed.error != null) ...[
            AppText(
              feed.refreshFailed
                  ? '刷新失败，已保留原结果'
                  : feed.hasLoaded
                  ? '加载下一页失败'
                  : '${feed.searchField.label}搜索未完成',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 6),
            AppText(
              feed.failureMessage,
              style: TextStyle(
                fontSize: 13,
                height: 1.6,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            GlassTextButton(onPressed: feed.retry, child: const AppText('重试')),
          ] else if (feed.searchNotice case final notice?) ...[
            AppText(
              notice,
              style: TextStyle(
                fontSize: 13,
                height: 1.6,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            GlassTextButton(
              onPressed: feed.refresh,
              child: const AppText('重试'),
            ),
          ] else if (feed.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    feed.blockedItemCount > 0
                        ? '当前页结果已被标签屏蔽'
                        : '没有匹配的${feed.searchField.label}',
                    key: ValueKey(
                      'search-group-empty-${feed.searchField.name}',
                    ),
                    style: TextStyle(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (feed.blockedItemCount > 0) ...[
                    if (onManageBlockedTags != null)
                      GlassTextButton(
                        onPressed: onManageBlockedTags,
                        child: const AppText('管理屏蔽标签'),
                      ),
                    if (feed.hasMore)
                      GlassTextButton(
                        onPressed: feed.loadMore,
                        child: AppText('更多${feed.searchField.label}结果'),
                      ),
                  ],
                ],
              ),
            )
          else if (feed.hasMore)
            GlassTextButton(
              onPressed: feed.loadMore,
              child: AppText('更多${feed.searchField.label}结果'),
            ),
        ],
      ),
    );
  }
}

class DetailLoaderPage extends StatefulWidget {
  const DetailLoaderPage({
    super.key,
    required this.novel,
    required this.state,
    required this.repository,
    this.coverHeroTag,
    this.promptAddToShelfOnExit = true,
  });
  final Novel novel;
  final LibraryState state;
  final NovelRepository repository;
  final Object? coverHeroTag;
  final bool promptAddToShelfOnExit;

  @override
  State<DetailLoaderPage> createState() => _DetailLoaderPageState();
}

class _DetailLoaderPageState extends State<DetailLoaderPage> {
  late Future<Novel> _loaded = _load();
  Novel? _cached;

  @override
  void initState() {
    super.initState();
    if (widget.repository case final OfflineNovelRepository offline) {
      final saved = offline.cache.book(widget.novel.id)?.novel;
      if (saved != null && saved.chapters.isNotEmpty) _cached = saved;
    }
    unawaited(_seedFromCache());
  }

  Future<void> _seedFromCache() async {
    if (widget.repository case final OfflineNovelRepository offline) {
      try {
        if (!await waitForRouteEntry(context)) return;
        final cached = await offline.cachedBook(widget.novel.id);
        if (mounted && cached != null && cached.chapters.isNotEmpty) {
          setState(() => _cached = cached);
        }
      } catch (_) {
        // Online loading remains available when a local snapshot is damaged.
      }
    }
  }

  Future<Novel> _load() async {
    final entered = waitForRouteEntry(context);
    final detail = await widget.repository.detail(widget.novel);
    if (!await entered || !mounted) return detail;
    final chapters = await widget.repository.chapters(widget.novel.id);
    final loaded = detail.withChapters(chapters);
    if (!mounted) return loaded;
    await widget.state.rememberNovel(loaded);
    return loaded;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Novel>(
    future: _loaded,
    // Keep the destination cover's element and layout alive from the first
    // route frame through loading, errors and completion of its Hero flight.
    builder: (context, snapshot) => DetailPage(
      novel: snapshot.data ?? _cached ?? widget.novel,
      transitionNovel: widget.novel,
      coverHeroTag: widget.coverHeroTag,
      state: widget.state,
      repository: widget.repository,
      isLoading:
          !snapshot.hasData &&
          _cached == null &&
          snapshot.connectionState != ConnectionState.done,
      loadError: _cached == null ? snapshot.error : null,
      promptAddToShelfOnExit: widget.promptAddToShelfOnExit,
      fromCache:
          (_cached != null && !snapshot.hasData) ||
          (widget.repository is OfflineNovelRepository &&
              (widget.repository as OfflineNovelRepository).isDirectoryOffline(
                widget.novel.id,
              )),
      onRetry: () => setState(() {
        _loaded = _load();
      }),
    ),
  );
}

class DetailPage extends StatefulWidget {
  const DetailPage({
    super.key,
    required this.novel,
    required this.state,
    required this.repository,
    this.coverHeroTag,
    this.transitionNovel,
    this.isLoading = false,
    this.loadError,
    this.onRetry,
    this.fromCache = false,
    this.promptAddToShelfOnExit = true,
    this.onRead,
    this.onReadTarget,
    this.onSourceSwitched,
  });
  final Novel novel;
  final LibraryState state;
  final NovelRepository repository;
  final Object? coverHeroTag;
  final Novel? transitionNovel;
  final bool isLoading;
  final Object? loadError;
  final VoidCallback? onRetry;
  final bool fromCache;
  final bool promptAddToShelfOnExit;
  final ValueChanged<int>? onRead;
  final ValueChanged<BookReadingTarget>? onReadTarget;
  final ValueChanged<Novel>? onSourceSwitched;

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> with TickerProviderStateMixin {
  final _directoryReflow = LibraryReflowController();
  late final AnimationController _catalogueOrder = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    value: 1,
  );
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: NovelMotion.reveal,
  );
  late final AnimationController _contentIntro = AnimationController(
    vsync: this,
    duration: NovelMotion.reveal,
  );
  Animation<double>? _routeAnimation;
  bool _introStarted = false;
  bool _contentStarted = false;
  bool _readerOpening = false;
  bool _shelfChanging = false;
  bool _cacheOpen = false;
  bool _refreshing = false;
  bool _catalogueOrderSaving = false;
  bool _summaryExpanded = false;
  bool _catalogueExpanded = false;
  late bool _catalogueReversed = state
      .readerPreferencesFor(novel.id)
      .catalogueReversed;
  int? _resumeChapter;
  int? _resumeDirectory;
  final Set<String> _expandedVolumes = {};
  final Set<String> _directoryVolumeKeys = {};
  int? _directoryBook;
  Novel? _switchedNovel;
  // 保留入口封面的图像和占位样式，避免异步资料到达后重启封面过渡。
  late Novel _coverNovel;
  bool _sourceSwitching = false;
  bool _sourcePickerOpen = false;
  final _detailScroll = ScrollController();
  Timer? _shelfHintTimer;
  bool _shelfHintRemove = false;
  bool _shelfHintGroup = false;
  int _shelfCopySignature = -1;
  List<int> _shelfCopyCache = const [];
  // 目录展开后每次 build 都会取目录行；缓存构建结果，避免整本目录反复重建。
  Object? _directoryCacheKey;
  List<({NovelVolume? volume, int? chapter})> _directoryCache = const [];

  List<({NovelVolume? volume, int? chapter})> _directory() {
    // Provisional cached chapters can predate volume metadata. Wait for the
    // displayed directory before choosing its initially expanded volume.
    if (!_catalogueExpanded || isLoading || loadError != null) return const [];
    final volumes = novel.directoryVolumes;
    if (_directoryBook != novel.id) {
      _expandedVolumes.clear();
      _directoryVolumeKeys.clear();
    }
    final position = state.positionFor(novel.id);
    final current =
        _resumeDirectory ??
        novel.directoryIndexFor(
          _resumeChapter ?? 0,
          paragraph: position?.paragraphIndex ?? 0,
          offset: position?.textOffset ?? 0,
        );
    for (final volume in volumes) {
      if (current >= volume.start &&
          current < volume.end &&
          !_directoryVolumeKeys.contains(volume.key)) {
        _expandedVolumes.add(volume.key);
      }
    }
    _directoryVolumeKeys
      ..clear()
      ..addAll(volumes.map((volume) => volume.key));
    _expandedVolumes.retainAll(_directoryVolumeKeys);
    if (volumes.isNotEmpty) _directoryBook = novel.id;
    final key = (
      volumes,
      _catalogueReversed,
      _resumeChapter,
      _resumeDirectory,
      position?.paragraphIndex,
      position?.textOffset,
    );
    if (_directoryCacheKey == key) return _directoryCache;
    final rows = [
      for (final volume in _catalogueReversed ? volumes.reversed : volumes) ...[
        if (volume.title.isNotEmpty) (volume: volume, chapter: null),
        if (volume.title.isEmpty || _expandedVolumes.contains(volume.key))
          for (final i in Iterable.generate(
            volume.length,
            (i) => _catalogueReversed ? volume.end - i - 1 : volume.start + i,
          ))
            (volume: null, chapter: i),
      ],
    ];
    _directoryCacheKey = key;
    _directoryCache = rows;
    return rows;
  }

  Novel get novel {
    final switched = _switchedNovel;
    if (switched != null && switched.id == widget.novel.id) return switched;
    return isLocalBook(widget.novel.id) && repository is OfflineNovelRepository
        ? (repository as OfflineNovelRepository).local?.book(widget.novel.id) ??
              widget.novel
        : widget.novel;
  }

  LibraryState get state => widget.state;
  NovelRepository get repository => widget.repository;
  BookSourceLibrary? get _bookSources {
    final source = repository;
    if (source is OfflineNovelRepository) return source.bookSources;
    if (source is LibrarySourcesRepository) return source.bookSources;
    if (source is BookSourceLibrary) return source as BookSourceLibrary;
    return null;
  }

  Object? get coverHeroTag => widget.coverHeroTag;
  Novel? get transitionNovel => widget.transitionNovel;
  Novel? get _entryIdentity =>
      _switchedNovel == null && transitionNovel?.id == novel.id
      ? transitionNovel
      : null;
  String get _displayTitle {
    final entryTitle = _entryIdentity?.title;
    return entryTitle?.trim().isNotEmpty == true ? entryTitle! : novel.title;
  }

  String get _displayAuthor {
    final entryAuthor = _entryIdentity?.author;
    return entryAuthor?.trim().isNotEmpty == true ? entryAuthor! : novel.author;
  }

  bool get isLoading => widget.isLoading;
  Object? get loadError => widget.loadError;
  VoidCallback? get onRetry => widget.onRetry;
  bool get _reduceMotion =>
      state.reduceMotion || MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _coverNovel = widget.transitionNovel ?? widget.novel;
    state.readerSettingsChanges.addListener(_catalogueSettingsChanged);
    _catalogueOrder.addStatusListener((status) {
      if (status == AnimationStatus.completed &&
          _directoryReflow.active &&
          mounted) {
        setState(_directoryReflow.finish);
      }
    });
  }

  void _changeDirectory(VoidCallback change) {
    if (!_reduceMotion) _directoryReflow.begin(_catalogueOrder);
    _directoryCacheKey = null;
    setState(change);
    if (!_reduceMotion) _catalogueOrder.forward(from: 0);
  }

  /// 供 part 里的 extension 触发布局；extension 不能直接调用 protected 的 setState。
  void _rebuild([VoidCallback? change]) => setState(change ?? () {});

  void _catalogueSettingsChanged() {
    final reversed = state.readerPreferencesFor(novel.id).catalogueReversed;
    if (mounted && reversed != _catalogueReversed) {
      _changeDirectory(() => _catalogueReversed = reversed);
    }
  }

  Future<void> _toggleCatalogueOrder() async {
    if (_catalogueOrderSaving) return;
    setState(() => _catalogueOrderSaving = true);
    try {
      // Order is shared interaction behaviour, not this book's typography.
      await state.setReaderPreferences(
        state.readerPreferences.copyWith(
          catalogueReversed: !_catalogueReversed,
        ),
      );
    } catch (_) {
      if (mounted) showNovelFeedback(context, '目录顺序保存失败，请重试');
    } finally {
      if (mounted) setState(() => _catalogueOrderSaving = false);
    }
  }

  void _viewCover() {
    AppHaptics.play(context, HapticCue.action);
    openNovelCoverImage(context, _coverNovel, reduceMotion: state.reduceMotion);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animation = ModalRoute.of(context)?.animation;
    if (_routeAnimation != animation) {
      _routeAnimation?.removeStatusListener(_routeChanged);
      _routeAnimation = animation;
      animation?.addStatusListener(_routeChanged);
    }
    if (_reduceMotion) {
      _intro.stop();
      _contentIntro.stop();
      _intro.value = 1;
      _contentIntro.value = 1;
      _introStarted = true;
      _contentStarted = true;
    } else if (animation == null ||
        animation.status == AnimationStatus.completed) {
      // A newly installed route's proxy can briefly report completed before
      // Navigator attaches the push animation at the end of its first frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startIntro();
      });
    }
  }

  void _routeChanged(AnimationStatus status) {
    if (mounted && status == AnimationStatus.completed) _startIntro();
  }

  void _startIntro() {
    if (_routeAnimation != null &&
        _routeAnimation!.status != AnimationStatus.completed) {
      return;
    }
    if (!_introStarted) {
      setState(() => _introStarted = true);
      _intro.forward();
    }
    if (!isLoading && loadError == null && !_contentStarted) {
      _contentStarted = true;
      if (_reduceMotion) {
        _contentIntro.value = 1;
      } else {
        _contentIntro.forward();
      }
    }
  }

  @override
  void didUpdateWidget(DetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.novel.id != widget.novel.id) {
      _coverNovel = widget.transitionNovel ?? widget.novel;
    }
    if ((_coverNovel.coverUrl?.isNotEmpty != true) &&
        novelCoverUrl(widget.novel)?.isNotEmpty == true) {
      _coverNovel = widget.novel;
    }
    final previousSource = oldWidget.novel.source;
    final nextSource = widget.novel.source;
    if (oldWidget.novel.id != widget.novel.id ||
        previousSource?.sourceKey != nextSource?.sourceKey ||
        previousSource?.bookUrl != nextSource?.bookUrl) {
      _summaryExpanded = false;
      _switchedNovel = null;
      _catalogueExpanded = false;
    }
    if (oldWidget.state != widget.state) {
      oldWidget.state.readerSettingsChanges.removeListener(
        _catalogueSettingsChanged,
      );
      state.readerSettingsChanges.addListener(_catalogueSettingsChanged);
    }
    _catalogueReversed = state.readerPreferencesFor(novel.id).catalogueReversed;
    if (!isLoading &&
        (oldWidget.isLoading || oldWidget.loadError != null) &&
        _introStarted) {
      _startIntro();
    }
  }

  @override
  void dispose() {
    state.readerSettingsChanges.removeListener(_catalogueSettingsChanged);
    _routeAnimation?.removeStatusListener(_routeChanged);
    _shelfHintTimer?.cancel();
    _detailScroll.dispose();
    _intro.dispose();
    _contentIntro.dispose();
    _directoryReflow.dispose();
    _catalogueOrder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final contentPending = isLoading || (!_introStarted && !_reduceMotion);
    _resumeChapter = _recordedChapter;
    final resumePosition = state.positionFor(novel.id);
    _resumeDirectory = !_catalogueExpanded || _resumeChapter == null
        ? null
        : novel.directoryIndexFor(
            _resumeChapter!,
            paragraph: resumePosition?.paragraphIndex ?? 0,
            offset: resumePosition?.textOffset ?? 0,
          );
    final directory = _directory();
    final safe = MediaQuery.viewPaddingOf(context);
    final edge = MediaQuery.sizeOf(context).width >= 700 ? 40.0 : 24.0;
    return PopScope(
      canPop: !_sourceSwitching,
      child: Scaffold(
        // This page has no inline field: every editor is a glass overlay route
        // that tracks the keyboard itself. Resizing the page would relayout the
        // whole sliver tree on each frame of the IME's inset animation.
        resizeToAvoidBottomInset: false,
        body: Atmosphere(
          child: GlassHeaderLayout(
            header: _header(context),
            body: AbsorbPointer(
              absorbing: _sourceSwitching,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _directoryMotion(
                      CustomScrollView(
                        key: PageStorageKey('detail-scroll-${novel.id}'),
                        controller: _detailScroll,
                        clipBehavior: _directoryReflow.active
                            ? Clip.none
                            : Clip.hardEdge,
                        slivers: [
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              edge + safe.left,
                              safe.top + FrostedHeader.toolbarHeight + 24,
                              edge + safe.right,
                              0,
                            ),
                            sliver: SliverToBoxAdapter(
                              child: RepaintBoundary(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _identity(context),
                                    if (contentPending) ...[
                                      const SizedBox(height: 28),
                                      const DetailSkeleton(),
                                    ] else if (loadError != null) ...[
                                      const SizedBox(height: 28),
                                      _detailFailure(context),
                                    ] else ...[
                                      if (novel.tags.isNotEmpty) ...[
                                        const SizedBox(height: 20),
                                        _tags(context),
                                      ],
                                      if (_resumeChapter != null) ...[
                                        const SizedBox(height: 24),
                                        _resumeInformation(context),
                                      ],
                                      RevealFromTop(
                                        key: const ValueKey(
                                          'detail-summary-reveal',
                                        ),
                                        animation: _contentIntro,
                                        start: .27,
                                        end: .76,
                                        placeholder: const LoadingSkeleton(
                                          layout: SkeletonLayout.detail,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            top: 28,
                                          ),
                                          child: _synopsis(context),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.only(top: 24),
                                        child: _bookFacts(context),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.only(top: 14),
                                        child: _quickActions(context),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.only(top: 24),
                                        child: RevealFromTop(
                                          key: const ValueKey(
                                            'detail-catalogue-toggle-reveal',
                                          ),
                                          animation: _contentIntro,
                                          start: .34,
                                          placeholder: const LoadingSkeleton(
                                            layout: SkeletonLayout.actions,
                                          ),
                                          child: _catalogueToggle(context),
                                        ),
                                      ),
                                      if (_catalogueExpanded)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 24,
                                          ),
                                          child: RevealFromTop(
                                            key: const ValueKey(
                                              'detail-directory-reveal',
                                            ),
                                            animation: _contentIntro,
                                            start: .43,
                                            placeholder: const LoadingSkeleton(
                                              layout: SkeletonLayout.actions,
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                _directoryHeading(context),
                                                if (novel.chapters.isEmpty) ...[
                                                  const SizedBox(height: 14),
                                                  const SizedBox(
                                                    height: 180,
                                                    child: ContentNotice(
                                                      icon: CupertinoIcons
                                                          .list_bullet,
                                                      title: '暂无章节',
                                                      message: '目录加载后会显示在这里。',
                                                    ),
                                                  ),
                                                ],
                                                const SizedBox(height: 8),
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (_catalogueExpanded &&
                              !contentPending &&
                              loadError == null)
                            SliverPadding(
                              padding: EdgeInsets.symmetric(horizontal: edge)
                                  .copyWith(
                                    left: edge + safe.left,
                                    right: edge + safe.right,
                                  ),
                              sliver: SliverList.builder(
                                itemCount: directory.length,
                                itemBuilder: (context, index) => RevealFromTop(
                                  key: ValueKey('detail-chapter-$index'),
                                  animation: _contentIntro,
                                  start: .48 + index.clamp(0, 8) * .025,
                                  placeholder: const LoadingSkeleton(
                                    layout: SkeletonLayout.inline,
                                  ),
                                  end: .78 + index.clamp(0, 8) * .025,
                                  child: LibraryReflowPart(
                                    id: directory[index].volume != null
                                        ? (
                                            'volume',
                                            directory[index].volume!.key,
                                          )
                                        : (
                                            'chapter',
                                            directory[index].chapter!,
                                          ),
                                    child: directory[index].volume != null
                                        ? _volumeRow(
                                            context,
                                            directory[index].volume!,
                                          )
                                        : _chapterRow(
                                            context,
                                            directory[index].chapter!,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height: _footerGeometry(context).extent + 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: DockUnderlay(
                      contentHeight: _footerGeometry(context).height,
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        DockLayout.actionSideInset + safe.left,
                        0,
                        DockLayout.actionSideInset + safe.right,
                        DockLayout.bottomPaddingOf(context, viewPadding: true),
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: DockLayout.actionMaxWidth,
                        ),
                        child: RevealFromTop(
                          key: const ValueKey('detail-footer-reveal'),
                          animation: _intro,
                          start: .52,
                          child: AnimatedBuilder(
                            animation: state,
                            builder: (context, _) => _footerActions(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

ReadingPosition _bookTargetPosition(Novel novel, BookReadingTarget target) {
  // A chapter-start link includes its heading. Aligning its first body
  // paragraph instead would scroll that heading behind the fixed location bar.
  // Inner links retain source anchors; saved resume positions bypass this path.
  final chapterStart = target.paragraph == 0 && target.offset == 0;
  return ReadingPosition(
    chapter: novel.chapters.indexWhere((c) => c.id == target.chapterId),
    chapterId: target.chapterId,
    offset: 0,
    fraction: 0,
    fontSize: 19,
    width: 0,
    updatedAt: DateTime.now().millisecondsSinceEpoch,
    paragraphIndex: chapterStart ? null : target.paragraph,
    textOffset: chapterStart ? null : target.offset,
  );
}

class SourceSwitchSheet extends StatefulWidget {
  const SourceSwitchSheet({
    super.key,
    required this.novel,
    required this.repository,
    this.library,
  });
  final Novel novel;
  final NovelRepository repository;
  final BookSourceLibrary? library;

  @override
  State<SourceSwitchSheet> createState() => _SourceSwitchSheetState();
}

class _SourceSwitchSheetState extends State<SourceSwitchSheet> {
  var _items = const <Novel>[];
  bool _loading = true;
  bool _stopped = false;
  late bool _checkAuthor = widget.library?.changeSourceCheckAuthor ?? false;
  Object? _error;
  int _completed = 0;
  int _total = 0;
  int _failed = 0;
  int _generation = 0;
  final _filter = TextEditingController();
  String _filterQuery = '';
  final _coverQueue = <Novel>[];
  final _coverRequested = <int>{};
  int _coverLoads = 0;
  static const _coverConcurrency = 3;
  late BookSourceSearchScope _scope =
      widget.library?.changeSourceScope ?? const BookSourceSearchScope.all();

  String get _searchTerm {
    final sourceTitle = widget.novel.source?.title.trim() ?? '';
    return sourceSearchKeyword(
      sourceTitle.isEmpty ? widget.novel.title : sourceTitle,
    );
  }

  @override
  void initState() {
    super.initState();
    unawaited(_search(reset: false));
  }

  @override
  void dispose() {
    _generation++;
    final library = widget.library;
    if (library != null) {
      unawaited(library.cancelSourceCandidateSearch());
    }
    _filter.dispose();
    _coverQueue.clear();
    _coverRequested.clear();
    super.dispose();
  }

  void _stopSearch() {
    _generation++;
    final library = widget.library;
    if (library != null) {
      unawaited(library.cancelSourceCandidateSearch());
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _stopped = true;
      _error = null;
    });
  }

  Future<void> _chooseScope() async {
    final library = widget.library;
    if (library == null) return;
    final applied = await showBookSourceScopeSheet(
      context: context,
      library: library,
      reduceMotion: MediaQuery.disableAnimationsOf(context),
      initialScope: _scope,
      persist: false,
    );
    if (!mounted || applied == null) return;
    setState(() => _scope = applied);
    try {
      await library.setChangeSourceScope(applied);
    } on Object {
      // 偏好写入失败时本次仍按所选范围搜索。
    }
    await _search();
  }

  Future<void> _search({bool reset = true}) async {
    final generation = ++_generation;
    if (reset) {
      _coverQueue.clear();
      _coverRequested.clear();
      setState(() {
        _items = const [];
        _loading = true;
        _stopped = false;
        _error = null;
        _completed = 0;
        _total = 0;
        _failed = 0;
      });
    } else {
      _loading = true;
      _stopped = false;
      _error = null;
      _failed = 0;
    }
    try {
      final library = widget.library;
      if (library != null) {
        final result = await library.searchSourceCandidates(
          widget.novel,
          checkAuthor: _checkAuthor,
          scope: _scope,
          current: () => mounted && generation == _generation,
          onProgress: (progress) {
            if (!mounted || generation != _generation) return;
            setState(() {
              _items = List<Novel>.unmodifiable(progress.items);
              _completed = progress.completedSources;
              _total = progress.totalSources;
            });
          },
        );
        if (!mounted || generation != _generation) return;
        setState(() {
          _items = result.items;
          _completed = result.totalSources;
          _total = result.totalSources;
          _failed = result.failedSources;
          _loading = false;
        });
        return;
      }
      final repository = widget.repository;
      if (repository is ProgressiveNovelSearch) {
        final page = await (repository as ProgressiveNovelSearch)
            .searchFilteredPageProgressively(
              _searchTerm,
              field: BookSearchField.title,
              refresh: true,
              current: () => mounted && generation == _generation,
              onProgress: (progress) {
                if (!mounted || generation != _generation) return;
                setState(() {
                  _items = _candidates(progress.items);
                  _completed = progress.completedSources;
                  _total = progress.totalSources;
                });
              },
            );
        if (!mounted || generation != _generation) return;
        setState(() {
          _items = _candidates(page.items);
          _loading = false;
          if (_total > 0) _completed = _total;
        });
      } else {
        final page = await repository.searchFilteredPage(
          _searchTerm,
          field: BookSearchField.title,
          refresh: true,
        );
        if (!mounted || generation != _generation) return;
        setState(() {
          _items = _candidates(page.items);
          _loading = false;
        });
      }
    } on Object catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  List<Novel> _candidates(Iterable<Novel> books) {
    final current = widget.novel.source;
    final author = widget.novel.author.trim();
    final title = sourceSearchTitleKey(_searchTerm);
    final seen = <String>{};
    final result = <Novel>[];
    for (final book in books) {
      final ref = book.source;
      if (ref == null) continue;
      if (_checkAuthor &&
          author.isNotEmpty &&
          !sameSourceAuthor(book.author, author)) {
        continue;
      }
      if (title.isNotEmpty && sourceSearchTitleKey(book.title) != title) {
        continue;
      }
      if (current != null &&
          ref.sourceKey == current.sourceKey &&
          ref.bookUrl == current.bookUrl) {
        continue;
      }
      final key = '${ref.sourceKey}\u0000${ref.bookUrl}';
      if (!seen.add(key)) continue;
      result.add(book);
    }
    final library = widget.library;
    if (library != null) {
      sortSourceCandidates(result, library.sources);
    } else {
      result.sort(
        (a, b) =>
            (a.source?.sourceName ?? '').compareTo(b.source?.sourceName ?? ''),
      );
    }
    return result;
  }

  void _requestCover(Novel book) {
    if (book.coverUrl?.trim().isNotEmpty ?? false) return;
    if (!_coverRequested.add(book.id)) return;
    _coverQueue.add(book);
    _drainCovers();
  }

  void _drainCovers() {
    while (_coverLoads < _coverConcurrency && _coverQueue.isNotEmpty) {
      final book = _coverQueue.removeAt(0);
      _coverLoads++;
      unawaited(_loadCover(book));
    }
  }

  Future<void> _loadCover(Novel book) async {
    final generation = _generation;
    try {
      final detail = await widget.repository.detail(book);
      if (!mounted || generation != _generation) return;
      final cover = detail.coverUrl?.trim() ?? '';
      if (cover.isEmpty) return;
      setState(() {
        _items = [
          for (final item in _items)
            if (item.id == book.id) item.withCoverUrl(cover) else item,
        ];
      });
    } on Object {
      // 详情暂时读不到时保留文字封面，不影响候选切换。
    } finally {
      _coverLoads = math.max(0, _coverLoads - 1);
      if (mounted && generation == _generation) _drainCovers();
    }
  }

  List<Novel> get _visibleItems {
    final query = _filterQuery.trim().toLowerCase();
    if (query.isEmpty) return _items;
    return [
      for (final book in _items)
        if (book.title.toLowerCase().contains(query) ||
            book.author.toLowerCase().contains(query) ||
            (book.source?.sourceName.toLowerCase().contains(query) ?? false))
          book,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final currentName = widget.novel.source?.sourceName ?? '当前书源';
    final library = widget.library;
    final visible = _visibleItems;
    final scopeLabel = library == null ? '' : _scope.describe(library.sources);
    final status = _loading
        ? _total > 0
              ? '正在搜索书源 · $_completed / $_total'
              : '正在搜索书源'
        : _items.isEmpty
        ? _stopped
              ? '搜索已停止 · 当前：$currentName'
              : '当前：$currentName · 只显示同名书籍'
        : visible.isEmpty
        ? '没有匹配筛选条件的候选 · 当前：$currentName'
        : '${_stopped ? '搜索已停止 · ' : ''}找到 ${visible.length} 个候选'
              '${visible.length == _items.length ? '' : ' / 共 ${_items.length} 个'}'
              ' · 当前：$currentName';
    return SizedBox(
      height: math.min(650, MediaQuery.sizeOf(context).height * .76),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
            child: Row(
              children: [
                const Expanded(
                  child: ArchiveSection(
                    title: '换源',
                    code: 'LIBRARY / SOURCE SWITCH',
                  ),
                ),
                if (library != null)
                  GlassIconButton(
                    icon: CupertinoIcons.line_horizontal_3_decrease,
                    label: '设置换源搜索范围',
                    onPressed: _chooseScope,
                  ),
                GlassIconButton(
                  icon: _loading
                      ? CupertinoIcons.pause
                      : CupertinoIcons.refresh,
                  label: _loading ? '停止换源搜索' : '重新搜索换源候选',
                  onPressed: _loading ? _stopSearch : _search,
                ),
                GlassIconButton(
                  icon: CupertinoIcons.xmark,
                  label: '关闭换源列表',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: AppText(
              scopeLabel.isEmpty ? status : '$status · 范围：$scopeLabel',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
            child: AppSearchField(
              inputKey: const ValueKey('source-candidate-filter'),
              controller: _filter,
              hint: '筛选书名、作者或书源',
              onChanged: (value) => setState(() => _filterQuery = value),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const AppText(
                        '校验作者',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      AppText(
                        widget.novel.author.trim().isEmpty
                            ? '当前书籍没有作者信息'
                            : '只保留作者与「${widget.novel.author}」一致的候选',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: muted),
                      ),
                    ],
                  ),
                ),
                AppControls.toggle(
                  context,
                  value: _checkAuthor,
                  onChanged: (value) async {
                    if (_checkAuthor == value) return;
                    setState(() => _checkAuthor = value);
                    final library = widget.library;
                    if (library != null) {
                      try {
                        await library.setChangeSourceCheckAuthor(value);
                      } on Object {
                        // 偏好写入失败时仍按本次选择过滤。
                      }
                    }
                    await _search();
                  },
                ),
              ],
            ),
          ),
          Expanded(child: _body(context)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    final visible = _visibleItems;
    if (_items.isEmpty && _loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CupertinoActivityIndicator(),
            const SizedBox(height: 12),
            AppText(
              _total > 0 ? '正在搜索同名书籍 · $_completed / $_total' : '正在搜索同名书籍',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }
    if (_items.isEmpty && _error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppText('换源搜索失败'),
            const SizedBox(height: 6),
            GlassTextButton(onPressed: _search, child: const AppText('重试')),
          ],
        ),
      );
    }
    if (_items.isEmpty) {
      final muted = Theme.of(context).colorScheme.onSurfaceVariant;
      final noSources = _total == 0;
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText(noSources ? '没有可用书源' : '没有找到同名书籍'),
              if (_failed > 0) ...[
                const SizedBox(height: 8),
                AppText(
                  '$_failed 个书源搜索失败，可稍后重试',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
              if (!noSources &&
                  _checkAuthor &&
                  widget.novel.author.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                GlassTextButton(
                  onPressed: () async {
                    setState(() => _checkAuthor = false);
                    await _search();
                  },
                  child: const AppText('关闭作者校验后重试'),
                ),
              ],
              if (!_scope.isAll) ...[
                const SizedBox(height: 8),
                GlassTextButton(
                  onPressed: () async {
                    const all = BookSourceSearchScope.all();
                    setState(() => _scope = all);
                    final library = widget.library;
                    if (library != null) {
                      try {
                        await library.setChangeSourceScope(all);
                      } on Object {
                        // 偏好写入失败时本次仍按全部书源搜索。
                      }
                    }
                    await _search();
                  },
                  child: const AppText('改用全部书源搜索'),
                ),
              ],
            ],
          ),
        ),
      );
    }
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    if (visible.isEmpty) {
      return ContentNotice(
        icon: CupertinoIcons.search,
        title: '没有匹配筛选条件的候选',
        message: '调整书名、作者或来源筛选后再试。',
        secondaryAction: GlassTextButton(
          onPressed: () {
            _filter.clear();
            setState(() => _filterQuery = '');
          },
          child: const AppText('清空筛选'),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: visible.length,
      itemBuilder: (context, index) {
        final book = visible[index];
        final author = book.author.trim();
        final sourceName = book.source?.sourceName ?? '';
        final sameAuthor =
            _checkAuthor &&
            author.isNotEmpty &&
            author == widget.novel.author.trim();
        final parts = <String>[
          if (author.isNotEmpty) author,
          if (sourceName.isNotEmpty) sourceName,
          if (sameAuthor) '作者一致',
        ];
        _requestCover(book);
        return NovelRow(
          key: ValueKey(
            'source-candidate-${book.source?.sourceKey}-${book.source?.bookUrl}',
          ),
          novel: book,
          supportingText: parts.isEmpty ? null : parts.join(' · '),
          trailing: AppText(
            book.chapterCount > 0 ? '${book.chapterCount} 章' : '',
            style: TextStyle(fontSize: 12, color: muted),
          ),
          onTap: () => Navigator.pop(context, book),
        );
      },
    );
  }
}

class _PendingBookMatchSheet extends StatefulWidget {
  const _PendingBookMatchSheet({
    required this.pending,
    required this.repository,
    required this.library,
  });

  final Novel pending;
  final NovelRepository repository;
  final BookSourceLibrary? library;

  @override
  State<_PendingBookMatchSheet> createState() => _PendingBookMatchSheetState();
}

class _PendingBookMatchSheetState extends State<_PendingBookMatchSheet> {
  var _items = const <Novel>[];
  bool _loading = true;
  bool _autoSelected = false;
  late bool _checkAuthor = widget.pending.author.trim().isNotEmpty;
  Object? _error;
  int _completed = 0;
  int _total = 0;
  int _generation = 0;

  String get _term => sourceSearchKeyword(widget.pending.title);

  @override
  void initState() {
    super.initState();
    unawaited(_search());
  }

  @override
  void dispose() {
    _generation++;
    unawaited(widget.library?.cancelSourceCandidateSearch());
    unawaited(
      (libraryRepositoryOf(widget.repository) ?? widget.repository)
          .cancelSearch(),
    );
    super.dispose();
  }

  Future<Novel?> _direct(BookSourceLibrary library) async {
    final source = widget.pending.source;
    if (source == null || source.bookUrl.trim().isEmpty) return null;
    try {
      return await library.importBookReference(
        sourceKey: source.sourceKey,
        sourceName: source.sourceName,
        bookUrl: source.bookUrl,
        title: widget.pending.title,
        author: widget.pending.author,
        coverUrl: source.coverUrl,
        customCoverUrl: source.customCoverUrl,
      );
    } on Object {
      return null;
    }
  }

  Future<void> _search() async {
    final generation = ++_generation;
    setState(() {
      _items = const [];
      _loading = true;
      _autoSelected = false;
      _error = null;
      _completed = 0;
      _total = 0;
    });
    if (_term.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    Object? sourceError;
    final library = widget.library;
    if (library != null) {
      try {
        await library.prepare();
        if (!mounted || generation != _generation) return;
        if (library.engineAvailable) {
          final direct = await _direct(library);
          if (!mounted || generation != _generation) return;
          if (direct != null) {
            _select(direct);
            return;
          }
          final result = await library.searchSourceCandidates(
            widget.pending,
            checkAuthor: _checkAuthor,
            current: () => mounted && generation == _generation,
            onProgress: (progress) {
              if (!mounted || generation != _generation) return;
              setState(() {
                _items = _candidates(progress.items);
                _completed = progress.completedSources;
                _total = progress.totalSources;
              });
            },
          );
          if (!mounted || generation != _generation) return;
          final items = _candidates(result.items);
          if (items.isNotEmpty) {
            setState(() {
              _items = items;
              _loading = false;
              _completed = result.totalSources;
              _total = result.totalSources;
            });
            _autoSelect(items);
            return;
          }
        }
      } on Object catch (error) {
        sourceError = error;
      }
    }
    try {
      final repository =
          libraryRepositoryOf(widget.repository) ?? widget.repository;
      final page = await repository.searchFilteredPage(
        _term,
        field: BookSearchField.title,
        refresh: true,
      );
      if (!mounted || generation != _generation) return;
      final items = _candidates(page.items);
      setState(() {
        _items = items;
        _loading = false;
        _error = items.isEmpty ? sourceError : null;
      });
      _autoSelect(items);
    } on Object catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _error = sourceError ?? error;
      });
    }
  }

  List<Novel> _candidates(Iterable<Novel> books) {
    final titleKey = sourceSearchTitleKey(widget.pending.title);
    final author = widget.pending.author.trim();
    final seen = <int>{};
    final result = <Novel>[];
    for (final book in books) {
      if (!seen.add(book.id)) continue;
      if (titleKey.isNotEmpty && sourceSearchTitleKey(book.title) != titleKey) {
        continue;
      }
      if (_checkAuthor &&
          author.isNotEmpty &&
          !sameSourceAuthor(book.author, author)) {
        continue;
      }
      result.add(book);
    }
    final library = widget.library;
    if (library != null) {
      sortSourceCandidates(result, library.sources);
    } else {
      result.sort(
        (a, b) =>
            (a.source?.sourceName ?? '').compareTo(b.source?.sourceName ?? ''),
      );
    }
    return result;
  }

  void _autoSelect(List<Novel> items) {
    if (_autoSelected || items.length != 1) return;
    _autoSelected = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _select(items.single);
    });
  }

  void _select(Novel book) {
    if (!mounted) return;
    Navigator.of(context).pop(book);
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final status = _loading
        ? _total > 0
              ? '正在搜索书源 · $_completed / $_total'
              : '正在搜索书源'
        : _items.isEmpty
        ? '没有找到匹配书籍'
        : '找到 ${_items.length} 个候选';
    return SizedBox(
      height: math.min(650, MediaQuery.sizeOf(context).height * .8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
            child: Row(
              children: [
                const Expanded(
                  child: ArchiveSection(
                    title: '匹配书源',
                    code: 'LIBRARY / SOURCE MATCH',
                  ),
                ),
                GlassIconButton(
                  icon: _loading
                      ? CupertinoIcons.pause
                      : CupertinoIcons.refresh,
                  label: _loading ? '停止匹配搜索' : '重新搜索',
                  onPressed: _loading
                      ? () {
                          _generation++;
                          unawaited(
                            widget.library?.cancelSourceCandidateSearch(),
                          );
                          unawaited(
                            (libraryRepositoryOf(widget.repository) ??
                                    widget.repository)
                                .cancelSearch(),
                          );
                          setState(() => _loading = false);
                        }
                      : _search,
                ),
                GlassIconButton(
                  icon: CupertinoIcons.xmark,
                  label: '关闭匹配',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: AppText(
              '《${widget.pending.title}》'
              '${widget.pending.author.isEmpty ? '' : ' / ${widget.pending.author}'}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const AppText(
                        '校验作者',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      AppText(
                        widget.pending.author.trim().isEmpty
                            ? '当前书籍没有作者信息'
                            : '只保留作者与「${widget.pending.author}」一致的候选',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: muted),
                      ),
                    ],
                  ),
                ),
                AppControls.toggle(
                  context,
                  value: _checkAuthor,
                  onChanged: (value) async {
                    if (_checkAuthor == value) return;
                    setState(() => _checkAuthor = value);
                    await _search();
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Semantics(
              liveRegion: true,
              child: AppText(
                status,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: muted),
              ),
            ),
          ),
          Expanded(child: _body(context)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_items.isEmpty && _loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CupertinoActivityIndicator(),
            const SizedBox(height: 12),
            AppText(
              _total > 0 ? '正在搜索同名书籍 · $_completed / $_total' : '正在搜索同名书籍',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }
    if (_items.isEmpty) {
      final muted = Theme.of(context).colorScheme.onSurfaceVariant;
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText(_error == null ? '没有找到匹配书籍' : '搜索失败，请稍后重试'),
              if (_checkAuthor && widget.pending.author.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                GlassTextButton(
                  onPressed: () async {
                    setState(() => _checkAuthor = false);
                    await _search();
                  },
                  child: const AppText('关闭作者校验后重试'),
                ),
              ],
              const SizedBox(height: 8),
              GlassTextButton(onPressed: _search, child: const AppText('重新搜索')),
              if (_error != null) ...[
                const SizedBox(height: 8),
                AppText(
                  '可以关闭作者校验或稍后重试',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
            ],
          ),
        ),
      );
    }
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: _items.length,
      itemBuilder: (context, index) {
        final book = _items[index];
        return NovelRow(
          key: ValueKey('pending-match-${book.id}'),
          novel: book,
          supportingText: book.source?.sourceName ?? '未知来源',
          trailing: AppText(
            book.chapterCount > 0 ? '${book.chapterCount} 章' : '',
            style: TextStyle(fontSize: 12, color: muted),
          ),
          onTap: () => _select(book),
        );
      },
    );
  }
}

typedef _PreparedReaderChapter = ({
  ReaderContent content,
  ReaderContent unfiltered,
});

class ReaderPage extends StatefulWidget {
  const ReaderPage({
    super.key,
    required this.novel,
    required this.state,
    required this.repository,
    required this.initialChapter,
    this.directEntry = false,
    this.promptAddToShelfOnExit = true,
    this.initialBookmark,
    this.initialPosition,
    this.dictionaryLauncher,
    this.verifiedReadingElapsed,
    this.onSourceSwitched,
  });
  final Novel novel;
  final LibraryState state;
  final NovelRepository repository;
  final int initialChapter;
  final bool directEntry;
  final bool promptAddToShelfOnExit;
  final ReaderBookmark? initialBookmark;
  final ReadingPosition? initialPosition;
  final Future<bool> Function(String selectedText)? dictionaryLauncher;
  final ValueChanged<Novel>? onSourceSwitched;

  /// Deterministic monotonic clock for causal reader integration fixtures.
  @visibleForTesting
  final Duration Function()? verifiedReadingElapsed;

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late bool _opening;

  ReaderPreferences get _readerPreferences =>
      widget.state.readerPreferencesFor(widget.novel.id);
  double get _fontSize => widget.state.readerFontSizeFor(widget.novel.id);
  late VoidCallback _releaseReadingPosition;
  ReaderHandoffNavigation? _handoffNavigation;
  VoidCallback? _releaseHandoffTarget;
  double get _lineHeight => widget.state.readerLineHeightFor(widget.novel.id);
  String get _readerFontId => widget.state.readerFontIdFor(widget.novel.id);
  String? get _readerFontFamily =>
      widget.state.readerFontFamilyFor(widget.novel.id);
  late final _bookFontReady = _prepareBookFont();
  ReplaceRuleStore get _replaceRules => ReplaceRuleStore.shared;
  final _pausedReplaceIds = ValueNotifier<Set<String>>(const {});
  int _replaceSessionRevision = 0;

  void _sessionReplacesChanged() {
    _replaceSessionRevision++;
    _replaceRulesChanged();
  }

  bool get _replaceRulesActive => widget.state.replaceRulesEnabledFor(
    widget.novel.id,
    fallback: _replaceRules.enabled,
  );
  String get _replaceRuleSignature => _replaceRulesActive
      ? '${_replaceRules.signature}:$_replaceSessionRevision'
      : 'off';
  Novel? _titleProjectionBase;
  Novel? _titleProjectionCache;
  String? _titleProjectionSignature;
  String? _titleProjectionPendingSignature;
  late String _replaceSignature;

  Novel get _displayBook {
    final base = _sourceBook;
    final conversion = _readerPreferences.chineseConversion;
    final converted = conversion.explicit;
    if (!_replaceRulesActive && !converted) return base;
    final signature = '$_replaceRuleSignature:${conversion.name}';
    if (identical(_titleProjectionBase, base) &&
        _titleProjectionSignature == signature) {
      return _titleProjectionCache ?? base;
    }
    _titleProjectionBase = base;
    _titleProjectionSignature = signature;
    _titleProjectionPendingSignature = null;
    final origin = ReplaceRuleStore.originFor(base);
    final List<ReplaceRule> rules = _replaceRulesActive
        ? _replaceRules.rulesFor(
            titles: true,
            bookTitle: base.title,
            origin: origin,
            excludedIds: _pausedReplaceIds.value,
          )
        : const [];
    if (rules.isEmpty) {
      if (!converted) {
        _titleProjectionCache = base;
        return base;
      }
      String title(String value) => ChineseConversion.apply(value, conversion);
      _titleProjectionCache = _projectTitles(base, title);
      return _titleProjectionCache!;
    }
    // 含 `@js:` 或 Java 专有正则的标题规则只能在原生执行。先返回同步
    // 结果保证目录立刻可见，再异步把整批标题替换成与 Legado 一致的结果。
    if (rules.any(ReplaceRuleEngine.needsNative)) {
      unawaited(
        _refreshTitleProjectionAsync(
          base,
          signature,
          origin,
          rules,
          conversion,
        ),
      );
    }
    // Legado 的 getDisplayTitle 先简繁转换，再套标题替换规则。
    String title(String value) => _replaceRules.applyTitle(
      ChineseConversion.apply(value, conversion),
      bookTitle: base.title,
      origin: origin,
      excludedIds: _pausedReplaceIds.value,
    );
    _titleProjectionCache = _projectTitles(base, title);
    return _titleProjectionCache!;
  }

  Future<void> _refreshTitleProjectionAsync(
    Novel base,
    String signature,
    String origin,
    List<ReplaceRule> rules,
    ReaderChineseConversion conversion,
  ) async {
    if (_titleProjectionPendingSignature == signature) return;
    _titleProjectionPendingSignature = signature;
    final entries = base.navigation?.entries ?? const <BookNavigationEntry>[];
    final titles = [
      for (final chapter in base.chapters)
        ChineseConversion.apply(chapter.title, conversion),
      for (final chapter in base.chapters)
        ChineseConversion.apply(chapter.volumeTitle, conversion),
      for (final entry in entries)
        ChineseConversion.apply(entry.title, conversion),
    ];
    final result = await _replaceRules.applyTitlesAsync(
      titles,
      bookTitle: base.title,
      origin: origin,
      excludedIds: _pausedReplaceIds.value,
    );
    if (!mounted ||
        !identical(_sourceBook, base) ||
        _titleProjectionSignature != signature ||
        _titleProjectionPendingSignature != signature ||
        result.length != titles.length) {
      return;
    }
    final projected = projectNovelTitles(base, result);
    setState(() {
      _titleProjectionBase = base;
      _titleProjectionCache = projected;
    });
  }

  Novel _projectTitles(Novel base, String Function(String) title) {
    final navigation = base.navigation;
    return Novel(
      id: base.id,
      title: base.title,
      author: base.author,
      genre: base.genre,
      summary: base.summary,
      colors: base.colors,
      chapters: [
        for (final chapter in base.chapters)
          NovelChapter(
            title(chapter.title),
            chapter.content,
            id: chapter.id,
            volumeId: chapter.volumeId,
            volumeTitle: title(chapter.volumeTitle),
            isLocked: chapter.isLocked,
            sourceUrl: chapter.sourceUrl,
            sourceNextUrl: chapter.sourceNextUrl,
          ),
      ],
      isComplete: base.isComplete,
      coverUrl: base.coverUrl,
      lastUpdate: base.lastUpdate,
      chapterCount: base.chapterCount,
      navigation: navigation == null
          ? null
          : BookNavigation([
              for (final entry in navigation.entries)
                BookNavigationEntry(
                  title(entry.title),
                  entry.target,
                  depth: entry.depth,
                ),
            ], targets: navigation.targets),
      source: base.source,
    );
  }

  Future<void> _prepareBookFont() async {
    try {
      await widget.state.fonts.ensureLoaded(_readerFontId);
      await widget.state.fonts.ensureLoaded(_readerPreferences.fallbackFont);
    } catch (_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showNovelFeedback(context, '本书字体未能加载，请在阅读字体中重新选择');
        }
      });
    }
  }

  VoidCallback? _releaseFeedbackHeader, _dismissChromeHint;
  // Content, navigation and saved coordinates consume one adopted directory.
  // Local EPUB recovery may insert chapters before an existing stable ID.
  late Novel _readerBook = widget.novel;
  Novel? _detailSwitchedBook;
  late int _chapter = _sourceBook.chapters.isEmpty
      ? 0
      : widget.initialChapter.clamp(0, _sourceBook.chapters.length - 1);
  late Future<({ReaderContent? content, Object? error})> _content;
  ReaderContent? _currentContent;
  ReaderContent? _unfilteredContent;
  bool _illustrationsRefreshing = false;
  final _findMatch = ValueNotifier<ReaderMatch?>(null);
  final _bookmarkLanding = ValueNotifier<int?>(null);
  Timer? _bookmarkLandingTimer;
  bool _bookmarkLandingPending = false;
  Timer? _highlightTimer;
  // Stable chapter IDs/paragraph anchors own restoration; do not also walk
  // PageStorage and persist the viewport on every interrupted fling.
  final _scroll = ScrollController(keepScrollOffset: false);
  late final _followScroll = ReaderFollowScroll(_scroll);
  final _scrollStream = ReaderScrollStreamController<_PreparedReaderChapter>();
  final _emptyParagraphRegistry = ReaderParagraphRegistry();
  ReaderParagraphRegistry get _paragraphRegistry =>
      _scrollStream.registryFor(_chapter) ?? _emptyParagraphRegistry;
  final _paragraphWidgets =
      <(int, int, ReaderContent, ReaderParagraphRegistry, int), Widget>{};
  Object? _paragraphWidgetSpec;
  final _paged = ReaderPagedController();

  /// 已经排过版的章页数，用于估算整书页码；只保留本次阅读见过的章。
  final _chapterPageCounts = <int, int>{};

  /// 正在预下载的章节 ID，避免重复请求。
  final _preDownloadInFlight = <int>{};
  final _verticalGlyphs = ReaderGlyphCache();
  final _selection = ReaderSelectionController();
  final _contentTapSurface = ReaderTapSurfaceController();
  late ReaderMode _readerMode;
  late bool _chapterEntrance;
  bool get _paginated => _readerMode.paginated;
  ReadingPosition? _restorePending;
  bool _restoreQueued = false;
  bool _restoreAlignStart = false;
  bool _activityRestoring = false;
  bool get _restoring => _activityRestoring;
  set _restoring(bool value) {
    if (_activityRestoring == value) return;
    _activityRestoring = value;
    _syncReadingActivity();
  }

  bool _activityReady = false;
  bool get _ready => _activityReady;
  set _ready(bool value) {
    if (_activityReady == value) return;
    _activityReady = value;
    _syncReadingActivity();
  }

  int _paragraphCount = 0;
  bool _saveQueued = false;
  Timer? _idleSave;
  final _activityOverlays = <String>{};
  // 书源段评网页弹层：只要它盖在阅读页上，阅读器就算“在前台”，
  // 系统栏按阅读设置保持隐藏，避免弹出瞬间闪一下状态栏。
  bool _reviewOpen = false;
  bool get _catalogueOpen => _activityOverlays.contains('catalogue');
  set _catalogueOpen(bool value) => _activityOverlay('catalogue', value);
  bool get _toolsOpen => _activityOverlays.contains('tools');
  set _toolsOpen(bool value) => _activityOverlay('tools', value);
  bool get _findOpen => _activityOverlays.contains('find');
  set _findOpen(bool value) => _activityOverlay('find', value);
  bool get _noteOpen => _activityOverlays.contains('note');
  set _noteOpen(bool value) => _activityOverlay('note', value);
  bool get _detailsOpen => _activityOverlays.contains('details');
  set _detailsOpen(bool value) => _activityOverlay('details', value);
  bool _sourceChanged = false;
  late ReadingActivitySession _readingActivity;
  late VerifiedReadingSession _verifiedReading;
  (int, int)? _pageAdvanceOrigin;
  double? _scrollAdvanceOrigin;
  bool _showingMoment = false;
  bool _exitInProgress = false;
  bool _completionPending = false;
  bool _activityAttached = false;
  bool _activityRouteCurrent = false;
  bool _activityForeground = true;
  bool _activityStartQueued = false;

  void _activityOverlay(String overlay, bool open) {
    if (_activityOverlays.contains(overlay) == open) return;
    if (open) {
      _activityOverlays.add(overlay);
    } else {
      _activityOverlays.remove(overlay);
    }
    _syncReadingActivity();
  }

  bool get _activityEligible =>
      _activityAttached &&
      _activityForeground &&
      _activityRouteCurrent &&
      !_opening &&
      _ready &&
      _currentContent?.paragraphs.isNotEmpty == true &&
      !_restoring &&
      !_sourceChanged &&
      _activityOverlays.isEmpty;

  bool get _verifiedEligible => _activityEligible && !_selection.value;

  void _syncReadingActivity() {
    if (!_activityAttached) return;
    if (!_verifiedEligible) {
      _verifiedReading.setActive(false);
      _pageAdvanceOrigin = null;
      _scrollAdvanceOrigin = null;
    }
    if (!_activityEligible) {
      _readingActivity.setActive(false);
    } else if ((!_readingActivity.active ||
            (_verifiedEligible && !_verifiedReading.active)) &&
        !_activityStartQueued) {
      // Begin only after the ready text has actually reached a painted frame.
      _activityStartQueued = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _activityStartQueued = false;
        if (mounted && _activityAttached) {
          _readingActivity.setActive(_activityEligible);
          _verifiedReading.setActive(_verifiedEligible);
        }
      });
    }
  }

  void _armPageAdvance() {
    if (_verifiedEligible && _paged.ready) {
      _pageAdvanceOrigin = (_chapter, _paged.page);
    }
  }

  void _pagedReadingChanged() {
    final origin = _pageAdvanceOrigin;
    if (origin != null &&
        _verifiedEligible &&
        (_chapter != origin.$1 || _paged.page != origin.$2)) {
      _pageAdvanceOrigin = null;
      _verifiedReading.advance();
    }
    _saveWhenIdle();
  }

  Future<void> _completeReadingAtEnd() async {
    if (_completionPending ||
        !_verifiedEligible ||
        _chapter != _sourceBook.chapters.length - 1 ||
        !_verifiedReading.advance()) {
      return;
    }
    _completionPending = true;
    final book = _sourceBook;
    final completedAt = DateTime.now();
    try {
      await _verifiedReading.settled;
      final moments = widget.state.readingMoments;
      final alreadyCompleted = moments.moments.any(
        (event) => event.id == 'completion:${book.id}',
      );
      final coverPath = alreadyCompleted
          ? null
          : await captureReadingMomentCover(
              book: book,
              completedAt: completedAt,
            );
      try {
        await moments.completeBook(
          bookId: book.id,
          title: book.title,
          author: book.author,
          finished: isLocalBook(book.id) || book.isComplete,
          at: completedAt,
          coverPath: coverPath,
        );
      } catch (_) {
        await discardReadingMomentCover(
          bookId: book.id,
          completedAt: completedAt,
          coverPath: coverPath,
        );
        rethrow;
      }
      await _presentReadingMoment();
    } catch (_) {
      if (mounted) showNovelFeedback(context, '阅读纪念暂未保存，请稍后重试');
    } finally {
      _completionPending = false;
    }
  }

  Future<void> _presentReadingMoment() async {
    if (_showingMoment ||
        !mounted ||
        !_activityForeground ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    _showingMoment = true;
    _activityOverlay('reading-moment', true);
    try {
      await _verifiedReading.settled;
      final moment = await widget.state.readingMoments.takePending(
        canPresent: () =>
            mounted &&
            _activityForeground &&
            ModalRoute.of(context)?.isCurrent != false,
      );
      if (moment == null ||
          !mounted ||
          !_activityForeground ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      await showReadingMoment(
        context,
        moment: moment,
        reduceMotion: widget.state.reduceMotion,
        confetti: widget.state.readingMoments.preferences.confetti,
        theme: ReadingVisualTheme.fromId(
          widget.state.readingMoments.preferences.themeId,
        ),
      );
    } catch (_) {
      if (mounted) showNovelFeedback(context, '阅读纪念暂未保存，请稍后重试');
    } finally {
      _showingMoment = false;
      if (mounted) _activityOverlay('reading-moment', false);
    }
  }

  Future<Novel>? _navigationPreparation;
  bool get _authoredDirectory =>
      _sourceBook.navigation?.entries.isNotEmpty == true;
  int? _lastDirectoryOrdinal;
  int get _directoryOrdinal {
    final position = _currentPosition(bookmark: true);
    return _sourceBook.directoryIndexFor(
      _chapter,
      paragraph: position?.paragraphIndex ?? 0,
      offset: position?.textOffset ?? 0,
    );
  }

  Novel get _sourceBook => _readerBook;

  int? _readerChapterFor(Novel source, int chapter) {
    if (source.id != _sourceBook.id ||
        chapter < 0 ||
        chapter >= source.chapters.length) {
      return null;
    }
    final id = source.chapters[chapter].id;
    // Legacy/demo directories without IDs retain their original index contract.
    if (id <= 0) return chapter < _sourceBook.chapters.length ? chapter : null;
    final index = _sourceBook.chapters.indexWhere((entry) => entry.id == id);
    return index < 0 ? null : index;
  }

  ReadingPosition? _readerPosition(ReadingPosition? position) {
    if (position == null) return null;
    final index = widget.state.chapterForPosition(_sourceBook, position);
    if (index == null) return null;
    return ReadingPosition(
      chapter: index,
      chapterId: _sourceBook.chapters[index].id,
      offset: position.offset,
      fraction: position.fraction,
      fontSize: position.fontSize,
      width: position.width,
      updatedAt: position.updatedAt,
      lineHeight: position.lineHeight,
      paragraphIndex: position.paragraphIndex,
      paragraphFraction: position.paragraphFraction,
      textOffset: position.textOffset,
      textScale: position.textScale,
      typeface: position.typeface,
      layout: position.layout,
      contentRevision: position.contentRevision,
    );
  }

  Future<Novel> _prepareReaderDirectory() =>
      _navigationPreparation ??= () async {
        if (isLocalBook(widget.novel.id) &&
            widget.repository is OfflineNovelRepository) {
          try {
            return await (widget.repository as OfflineNovelRepository).local
                    ?.ensureNavigation(widget.novel.id) ??
                _sourceBook;
          } catch (error) {
            // Keep existing local content usable if navigation repair fails.
          }
        }
        return _sourceBook;
      }();
  DateTime? _exitRequestedAt;
  bool _allowExit = false;
  final _preparedContent = <int, ReaderContent>{};
  final _automaticContent = <int, (ReaderContent, ReaderContent)>{};
  final _contentLoads = <int, Future<ReaderContent>>{};
  final _preparedDisplay =
      <int, ({Object spec, _PreparedReaderChapter chapter})>{};
  final _displayLoads =
      <int, ({Object spec, Future<_PreparedReaderChapter> request})>{};
  int _illustrationGeneration = 0;
  Object get _displaySpec => (
    _readerTextRegion,
    _readerPreferences.chineseConversion.name,
    (widget.state.hiddenReaderLanguagesFor(widget.novel.id).toList()..sort())
        .join(','),
    widget.state.onlyReaderLanguageFor(widget.novel.id),
    _illustrationGeneration,
    _replaceRuleSignature,
  );
  _PreparedReaderChapter? _cachedDisplay(int index) {
    final value = _preparedDisplay[index];
    return value?.spec == _displaySpec ? value?.chapter : null;
  }

  int _chapterSwitchTicket = 0;
  int _chapterTurnDirection = 0;
  int? _pendingChapter;
  bool _boundaryQueued = false;
  ListeningController? _listening;
  (int, int, int, int)? _listeningTarget;
  String? _listeningError;
  int _followTicket = 0;
  bool _followLocallyPaused = false;
  bool _followAutomatic = false;
  final _followPrompt = ValueNotifier(false);
  bool _enablingFollow = false;
  int _restoreTicket = 0;
  double _layoutWidth = 0;
  String _layoutTypeface = 'system';
  bool _typographyPreviewing = false;
  double _layoutTextScale = 1;
  double _readingInset = 0;
  ({Size size, double ratio, bool hideStatus, EdgeInsets padding})?
  _contentWindowInsets;
  bool _contentInsetsLocked = false;

  MediaQueryData _contentMedia(BuildContext context) {
    final media = MediaQuery.of(context);
    // 菜单会切换系统导航栏；展开前锁定正文安全区，避免位移和重新分页。
    final hideStatus = _readerPreferences.hideSystemStatus;
    final windowChanged =
        _contentWindowInsets?.size != media.size ||
        _contentWindowInsets?.ratio != media.devicePixelRatio ||
        _contentWindowInsets?.hideStatus != hideStatus;
    if (windowChanged) {
      _contentInsetsLocked = false;
    }
    var safe = _contentInsetsLocked
        ? _contentWindowInsets!.padding
        : media.viewPadding;
    if (LocalPlatform.android && !windowChanged) {
      // Android 阅读时会隐藏导航栏，只保留同一窗口观察到的最小底部安全区。
      // 临时唤出导航栏不抬高页脚，收起菜单后的较小值也不能被旧锁定值挡住。
      safe = safe.copyWith(
        bottom: math.min(
          _contentWindowInsets!.padding.bottom,
          media.viewPadding.bottom,
        ),
      );
    }
    _contentWindowInsets = (
      size: media.size,
      ratio: media.devicePixelRatio,
      hideStatus: hideStatus,
      padding: safe,
    );
    return media.copyWith(
      viewPadding: safe,
      padding: EdgeInsets.fromLTRB(
        math.max(0, safe.left - media.viewInsets.left),
        math.max(0, safe.top - media.viewInsets.top),
        math.max(0, safe.right - media.viewInsets.right),
        math.max(0, safe.bottom - media.viewInsets.bottom),
      ),
    );
  }

  int _contentGeneration = 0;
  final Set<int> _reviewsRequested = <int>{};
  int _reviewRevision = 0;

  void _bumpReviewRevision() {
    if (mounted) setState(() => _reviewRevision++);
  }
  late final AnimationController _chapterReveal;
  bool _chapterRevealPending = false;
  int _chapterRevealFirst = 0;
  late final AnimationController _chrome;
  final _readerDockKey = GlobalKey();
  bool _chromeTarget = false;
  bool _chromeHintQueued = false;
  String? _readerRegion;

  /// 显式简繁设置生效时，阅读页只走一层转换：界面区域按简体处理，
  /// 正文与目录的简繁交给文本管线，避免与界面语言二次转换叠加。
  String get _readerTextRegion => _readerPreferences.chineseConversion.explicit
      ? 'CN'
      : (_readerRegion ?? 'CN');
  late final Ticker _autoScroll;
  Timer? _autoPageTimer;
  Duration? _autoLast;
  bool _autoRunning = false;
  bool _autoPaused = false;
  int _nightIconActivation = 0;
  int? _chromeProgressFrame;
  double? _chromeProgressPending;
  bool _chromeProgressActive = false;
  final _chromeSourceProgress =
      ValueNotifier<
        ({int chapter, int generation, ReaderContent content, double fraction})?
      >(null);
  double _chapterOverscroll = 0;
  String _layoutKey = '';
  late ReaderPaper _paper;
  late bool _hideSystemStatus;
  late bool _showStatusInfo;
  Widget _readerSurface(Widget child) => ReaderAppearance(
    state: widget.state,
    bookId: widget.novel.id,
    appTheme: Theme.of(context),
    child: child,
  );

  void _paperChanged() {
    final replaceSignature = _replaceRuleSignature;
    if (replaceSignature != _replaceSignature) {
      _replaceSignature = replaceSignature;
      _rebuildForTextPipeline();
    }
    if (!_readerPreferences.chapterEntrance) {
      _chapterRevealPending = false;
      if (!_chapterReveal.isCompleted) _chapterReveal.value = 1;
    }
    final paper = _readerPreferences.paper;
    // Typography previews rebuild the article, not the glass controls. Only a
    // different paper palette needs to update the chrome's contrast.
    final mode = _readerPreferences.mode;
    final hideSystemStatus = _readerPreferences.hideSystemStatus;
    final showStatusInfo = _readerPreferences.showStatusInfo;
    final chapterEntrance = _readerPreferences.chapterEntrance;
    if (mode != _readerMode ||
        hideSystemStatus != _hideSystemStatus ||
        showStatusInfo != _showStatusInfo ||
        chapterEntrance != _chapterEntrance) {
      final position = _currentPosition();
      if (position != null) _prepareRestore(position);
      _selection.clear();
      _stopAutoScroll();
    }
    if (paper != _paper ||
        mode != _readerMode ||
        hideSystemStatus != _hideSystemStatus ||
        showStatusInfo != _showStatusInfo ||
        chapterEntrance != _chapterEntrance) {
      setState(() {
        _paper = paper;
        _readerMode = mode;
        _hideSystemStatus = hideSystemStatus;
        _showStatusInfo = showStatusInfo;
        _chapterEntrance = chapterEntrance;
      });
    }
  }

  Future<void> _loadReplaceRules() async {
    try {
      await _replaceRules.load();
    } catch (_) {
      return;
    }
    if (!mounted) return;
    final signature = _replaceRuleSignature;
    if (signature == _replaceSignature) return;
    _replaceSignature = signature;
    _rebuildForTextPipeline();
  }

  void _replaceRulesChanged() {
    if (!mounted) return;
    final signature = _replaceRuleSignature;
    if (signature == _replaceSignature) return;
    _replaceSignature = signature;
    _rebuildForTextPipeline();
  }

  /// 文本管线（净化替换、简繁转换）变化后重建解析缓存。
  ///
  /// 两者都只改显示文本，不改目录与坐标，因此复用同一套缓存失效逻辑；
  /// 阅读位置按源字符锚点恢复。
  void _rebuildForTextPipeline() {
    _preparedContent.clear();
    _automaticContent.clear();
    _contentLoads.clear();
    _preparedDisplay.clear();
    _displayLoads.clear();
    _titleProjectionBase = null;
    _titleProjectionCache = null;
    _titleProjectionSignature = null;
    if (!mounted || _readerRegion == null) return;
    final position = _currentPosition();
    if (position != null) _prepareRestore(position);
    setState(() {
      _content = _loadContent();
    });
    _prefetchAdjacent();
  }

  /// 内容加载失败后重试：重建当前章节的加载 future。
  void _reloadContent() {
    setState(() {
      _content = _loadContent();
    });
  }

  /// part 文件中的扩展方法不能直接调用受保护的 setState，统一从这里触发重建。
  void _rebuildReader([VoidCallback? change]) {
    setState(() {
      change?.call();
    });
  }

  void _autoTick(Duration elapsed) {
    final previous = _autoLast;
    _autoLast = elapsed;
    if (previous == null ||
        !_ready ||
        _restoring ||
        !_listeningScrollSceneActive) {
      return;
    }
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    if (position.pixels >= position.maxScrollExtent - .5) {
      if (_chapter + 1 < _sourceBook.chapters.length) {
        _scrollStream.prepareAdjacent();
      } else {
        _stopAutoScroll(showControls: true);
      }
      return;
    }
    final dt = ((elapsed - previous).inMicroseconds / 1000000).clamp(0.0, .05);
    _scroll.jumpTo(
      (position.pixels + dt * _readerPreferences.autoScrollSpeed).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
    );
  }

  void _scheduleAutoPage() {
    _autoPageTimer?.cancel();
    _autoPageTimer = null;
    if (!_autoRunning ||
        !_paginated ||
        !_ready ||
        _restoring ||
        !_paged.ready) {
      return;
    }
    // A stationary page needs no vsync callbacks. Wake once at the requested
    // interval; only the existing page-turn animation drives display frames.
    _autoPageTimer = Timer(
      Duration(
        microseconds: (600000000 / _readerPreferences.autoScrollSpeed).round(),
      ),
      () {
        _autoPageTimer = null;
        if (!_autoRunning || !mounted) return;
        if (!_listeningScrollSceneActive) {
          _stopAutoScroll();
          return;
        }
        if (!_ready || _restoring || !_paged.ready) return;
        if (_paged.pageBy(1)) {
          _scheduleAutoPage();
        } else if (_chapter + 1 < _sourceBook.chapters.length) {
          // The new chapter schedules its own interval after layout/restoration.
          _go(_chapter + 1);
        } else {
          _stopAutoScroll(showControls: true);
        }
      },
    );
  }

  void _startAutoScroll() {
    if (!_ready) return;
    _suspendListeningFollow();
    unawaited(_listening?.pause().catchError((Object _) {}));
    _autoRunning = true;
    if (_autoPaused) setState(() => _autoPaused = false);
    _autoLast = null;
    _showChrome(false);
    if (_paginated) {
      _scheduleAutoPage();
    } else if (!_autoScroll.isActive) {
      _autoScroll.start();
    }
  }

  void _stopAutoScroll({bool showControls = false}) {
    if (!_autoRunning) return;
    _autoRunning = false;
    _autoLast = null;
    _autoPageTimer?.cancel();
    _autoPageTimer = null;
    _autoScroll.stop();
    if (mounted && _autoPaused != showControls) {
      setState(() => _autoPaused = showControls);
    }
    _saveWhenIdle();
    if (showControls && mounted) _showChrome(true);
  }

  ReaderTapAction _contentTapAction(TapUpDetails details) {
    final prefs = _readerPreferences;
    // 控件已展开时，正文只响应收起控件，避免误触翻页。
    if (_chromeTarget) return ReaderTapAction.controls;
    final x = details.localPosition.dx / MediaQuery.sizeOf(context).width;
    final isSide = x < .28 || x > .72;
    if (!prefs.tapPaging) {
      return isSide ? ReaderTapAction.none : ReaderTapAction.controls;
    }
    final y = details.localPosition.dy / MediaQuery.sizeOf(context).height;
    if (!prefs.tapBothSidesNext && prefs.tapLayout == ReaderTapLayout.custom) {
      return prefs.tapGrid[ReaderTapAction.cell(x, y)];
    }
    final direction = prefs.tapBothSidesNext
        ? (isSide ? 1 : 0)
        : switch (prefs.tapLayout) {
            ReaderTapLayout.standard =>
              x < .28
                  ? -1
                  : x > .72
                  ? 1
                  : 0,
            ReaderTapLayout.rightHand => x > .4 ? (y < .3 ? -1 : 1) : 0,
            ReaderTapLayout.leftHand => x < .6 ? (y < .3 ? -1 : 1) : 0,
            ReaderTapLayout.custom => 0,
          };
    final page =
        !prefs.tapBothSidesNext &&
            prefs.mode == ReaderMode.vertical &&
            prefs.tapLayout == ReaderTapLayout.standard
        ? -direction
        : direction;
    if (page < 0) return ReaderTapAction.previous;
    if (page > 0) return ReaderTapAction.next;
    return ReaderTapAction.controls;
  }

  VoidCallback? _previewContentTap(TapUpDetails details) {
    final listening = _listening?.snapshot.value;
    if (!_ready ||
        _toolsOpen ||
        _catalogueOpen ||
        _findOpen ||
        _selection.value ||
        _autoRunning ||
        listening?.active != true ||
        listening?.novel?.id != widget.novel.id ||
        _contentTapAction(details) != ReaderTapAction.controls) {
      return null;
    }
    final original = _chromeTarget;
    // A listening double tap holds the normal single-tap arena. Give only the
    // reversible centre chrome immediate feedback; commit/haptics remain with
    // the original winner. No source position or page is changed here.
    _animateChrome(!original);
    return () {
      if (mounted && _chromeTarget == original) _animateChrome(original);
    };
  }

  Future<void> _contentTap(TapUpDetails details) async {
    _cancelExitRequest();
    if (_selection.value) {
      AppHaptics.play(context, HapticCue.selection);
      _selection.clear();
      return;
    }
    final action = _contentTapAction(details);
    if (_autoRunning) {
      AppHaptics.play(context, HapticCue.action);
      _stopAutoScroll(showControls: action == ReaderTapAction.controls);
      return;
    }
    switch (action) {
      case ReaderTapAction.previous:
        _pageBy(-1);
      case ReaderTapAction.next:
        _pageBy(1);
      case ReaderTapAction.controls:
        _toggleChrome();
      case ReaderTapAction.none:
        return;
      case ReaderTapAction.previousChapter:
        if (_ready) _go(_chapter - 1);
      case ReaderTapAction.nextChapter:
        if (_ready) _go(_chapter + 1);
      case ReaderTapAction.catalogue:
        if (_sourceBook.chapters.isNotEmpty) _catalogue();
      case ReaderTapAction.find:
        if (_ready) _findInChapter();
      case ReaderTapAction.bookmark:
        if (!_ready) return;
        try {
          final saved = await _addBookmark();
          if (mounted) {
            showNovelFeedback(context, saved == null ? '当前位置暂不能添加书签' : '已添加书签');
          }
        } catch (_) {
          if (mounted) showNovelFeedback(context, '书签保存失败，请重试');
        }
      case ReaderTapAction.playback:
        final listening = _listening;
        final snapshot = listening?.snapshot.value;
        if (listening == null ||
            snapshot == null ||
            !snapshot.active ||
            snapshot.novel?.id != widget.novel.id) {
          showNovelFeedback(context, '请先开始朗读本书');
          return;
        }
        try {
          await (snapshot.playing ? listening.pause() : listening.resume());
        } catch (_) {
          if (mounted) showNovelFeedback(context, '听书操作失败，请重试');
        }
    }
  }

  @override
  void initState() {
    super.initState();
    _opening =
        _sourceBook.chapters.isNotEmpty &&
        widget.initialChapter == 0 &&
        widget.initialBookmark == null &&
        widget.initialPosition == null &&
        !widget.state.hasRead(widget.novel.id);
    _paper = _readerPreferences.paper;
    _readingActivity = ReadingActivitySession(
      store: widget.state.readingActivity,
      bookId: widget.novel.id,
    );
    _verifiedReading = VerifiedReadingSession(
      store: widget.state.readingMoments,
      bookId: widget.novel.id,
      elapsed: widget.verifiedReadingElapsed,
    );
    _selection.addListener(_syncReadingActivity);
    _activityAttached = true;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _activityForeground =
        lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _releaseReadingPosition = widget.state.holdReadingPosition(widget.novel.id);
    _hideSystemStatus = _readerPreferences.hideSystemStatus;
    _showStatusInfo = _readerPreferences.showStatusInfo;
    _readerMode = _readerPreferences.mode;
    _chapterEntrance = _readerPreferences.chapterEntrance;
    // 控件可见性是当前阅读会话的临时状态，重新进入始终从正文阅读开始。
    _chromeTarget = false;
    LocalPlatform.setChromeVisible(false);
    widget.state.readerSettingsChanges.addListener(_paperChanged);
    widget.state.illustrationChanges.addListener(_illustrationLayoutChanged);
    _replaceRules.addListener(_replaceRulesChanged);
    _pausedReplaceIds.addListener(_sessionReplacesChanged);
    _replaceSignature = _replaceRuleSignature;
    unawaited(_loadReplaceRules());
    _autoScroll = createTicker(_autoTick);
    _chapterReveal = AnimationController(
      vsync: this,
      duration: NovelMotion.enter,
      value: 1,
    );
    _chrome = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      reverseDuration: NovelMotion.exit,
      value: _chromeTarget ? 1 : 0,
    );
    WidgetsBinding.instance.addObserver(this);
    final saved =
        widget.initialBookmark?.position ??
        widget.initialPosition ??
        widget.state.positionFor(widget.novel.id);
    _bookmarkLandingPending = widget.initialBookmark != null;
    if (widget.initialBookmark != null || widget.initialPosition != null) {
      final target = saved == null
          ? null
          : widget.state.chapterForPosition(_sourceBook, saved);
      if (target != null) _chapter = target;
    }
    if (saved != null &&
        _sourceBook.chapters.isNotEmpty &&
        (saved.chapterId > 0
            ? saved.chapterId == _sourceBook.chapters[_chapter].id
            : saved.chapter == _chapter)) {
      _restorePending = _readerPosition(saved);
      _restoreAlignStart = _alignIosResumeStart(saved);
    }
  }

  @override
  void didUpdateWidget(covariant ReaderPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      _readingActivity.dispose();
      _verifiedReading.dispose();
      _readingActivity = ReadingActivitySession(
        store: widget.state.readingActivity,
        bookId: widget.novel.id,
      );
      _verifiedReading = VerifiedReadingSession(
        store: widget.state.readingMoments,
        bookId: widget.novel.id,
        elapsed: widget.verifiedReadingElapsed,
      );
      _syncReadingActivity();
      _releaseReadingPosition();
      _releaseReadingPosition = widget.state.holdReadingPosition(
        widget.novel.id,
      );
      oldWidget.state.readerSettingsChanges.removeListener(_paperChanged);
      oldWidget.state.illustrationChanges.removeListener(
        _illustrationLayoutChanged,
      );
      widget.state.readerSettingsChanges.addListener(_paperChanged);
      widget.state.illustrationChanges.addListener(_illustrationLayoutChanged);
      _paper = _readerPreferences.paper;
      _hideSystemStatus = _readerPreferences.hideSystemStatus;
      _showStatusInfo = _readerPreferences.showStatusInfo;
    }
  }

  @override
  void deactivate() {
    _readingActivity.setActive(false);
    _verifiedReading.setActive(false);
    _activityAttached = false;
    _pageAdvanceOrigin = null;
    _scrollAdvanceOrigin = null;
    // The Scrollable child detaches its controller before this State's dispose.
    // Capture while it is still attached, also when idle-save is pending.
    _idleSave?.cancel();
    _followTicket++;
    _followScroll.cancel();
    _savePosition(notify: false, finalSave: true);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _activityAttached = true;
    _syncReadingActivity();
  }

  @override
  void dispose() {
    widget.state.illustrationChanges.removeListener(_illustrationLayoutChanged);
    _selection.removeListener(_syncReadingActivity);
    _readingActivity.dispose();
    _verifiedReading.dispose();
    _cancelChromeProgress();
    _chromeSourceProgress.dispose();
    _releaseHandoffTarget?.call();
    _releaseReadingPosition();
    _dismissChromeHint?.call();
    _releaseFeedbackHeader?.call();
    widget.state.readerSettingsChanges.removeListener(_paperChanged);
    _replaceRules.removeListener(_replaceRulesChanged);
    _pausedReplaceIds.dispose();
    _idleSave?.cancel();
    _savePosition(notify: false, finalSave: true);
    _highlightTimer?.cancel();
    _findMatch.dispose();
    _bookmarkLandingTimer?.cancel();
    _bookmarkLanding.dispose();
    _selection.dispose();
    _verticalGlyphs.dispose();
    _listening?.snapshot.removeListener(_listeningChanged);
    _listening?.progress.removeListener(_listeningProgressChanged);
    _followPrompt.dispose();
    _followTicket++;
    _followScroll.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    _chapterReveal.dispose();
    _chrome.dispose();
    _autoScroll.dispose();
    _autoPageTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final routeCurrent = ModalRoute.isCurrentOf(context) != false;
    _activityRouteCurrent = routeCurrent;
    // 阅读页被详情、设置等页面盖住时收起控件；返回正文时保持直接阅读。
    if (!routeCurrent && _chromeTarget) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            ModalRoute.isCurrentOf(context) == false &&
            _chromeTarget) {
          _showChrome(false);
        }
      });
    }
    _syncReadingActivity();
    _releaseFeedbackHeader ??= bindNovelFeedbackHeader(context, _chrome);
    final handoff = ReaderHandoffScope.maybeOf(context);
    if (handoff != _handoffNavigation) {
      _releaseHandoffTarget?.call();
      _handoffNavigation = handoff;
      _releaseHandoffTarget = handoff?.register(context, widget.novel.id, (
        position,
      ) {
        if (!mounted) return;
        _stopAutoScroll();
        _cancelExitRequest();
        _go(position.chapter, position: position);
      });
    }
    _scheduleChromeHint();
    final region = chineseLocale(
      Localizations.maybeLocaleOf(context),
    ).countryCode;
    if (_readerRegion == null) {
      // Resolve inherited locale before creating the first display/cache spec.
      _readerRegion = region;
      _content = _loadContent();
    } else if (_readerRegion != region) {
      final position = _currentPosition();
      if (position != null) _prepareRestore(position);
      _readerRegion = region;
      _content = _loadContent();
    }
    _readerRegion = region;
    final listening = ListeningScope.maybeOf(context);
    if (listening != _listening) {
      _listening?.snapshot.removeListener(_listeningChanged);
      _listening?.progress.removeListener(_listeningProgressChanged);
      _listening = listening;
      listening?.snapshot.addListener(_listeningChanged);
      listening?.progress.addListener(_listeningProgressChanged);
      _listeningTarget = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _listeningChanged();
      });
    } else if (listening != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _listeningChanged();
      });
    }
    if (!_ready || _restoring || _layoutWidth <= 0) return;
    final media = MediaQuery.of(context);
    final scale = media.textScaler.scale(_fontSize) / _fontSize;
    if ((media.size.width - _layoutWidth).abs() >= 1 ||
        (scale - _layoutTextScale).abs() >= .01 ||
        _layoutTypeface != _readerFontId) {
      final position = _currentPosition();
      if (position != null) _prepareRestore(position);
    }
  }
  void _go(
    int index, {
    ReadingPosition? position,
    bool highlightBookmark = false,
    ReaderMatch? findMatch,
    bool listeningFollow = false,
    _PreparedReaderChapter? prepared,
    int turnDirection = 0,
  }) {
    if (index < 0 || index >= _sourceBook.chapters.length) {
      return;
    }
    if (_opening) {
      setState(() => _opening = false);
    }
    if (index != _chapter &&
        prepared == null &&
        (!_readerPreferences.chapterEntrance || turnDirection != 0) &&
        _currentContent != null) {
      if (_pendingChapter == index) return;
      unawaited(
        _stageChapter(
          index,
          position: position,
          highlightBookmark: highlightBookmark,
          findMatch: findMatch,
          listeningFollow: listeningFollow,
          turnDirection: turnDirection,
        ),
      );
      return;
    }
    _chapterSwitchTicket++;
    _pendingChapter = null;
    _selection.clear();
    if (!listeningFollow) _suspendListeningFollow();
    _clearBookmarkLanding();
    _bookmarkLandingPending = highlightBookmark;
    if (highlightBookmark) {
      _highlightTimer?.cancel();
      _findMatch.value = null;
    }
    if (index == _chapter) {
      if (position == null) return;
      _prepareRestore(position);
      setState(() {});
      return;
    }
    if (_chromeProgressActive) {
      _chromeProgressActive = false;
      _typographyPreviewing = false;
      _cancelChromeProgress();
    }
    _idleSave?.cancel();
    _savePosition(notify: false);
    _cancelExitRequest();
    _highlightTimer?.cancel();
    _findMatch.value = null;
    _currentContent = null;
    _unfilteredContent = null;
    _illustrationsRefreshing = false;
    _autoPageTimer?.cancel();
    _autoPageTimer = null;
    _autoScroll.stop();
    _autoLast = null;
    _ready = false;
    _restorePending = position;
    _restoreAlignStart = _alignIosResumeStart(position);
    _restoreQueued = false;
    _restoring = false;
    _restoreTicket++;
    setState(() {
      _chapterTurnDirection = turnDirection;
      _chapter = index;
      _content = _loadContent(prepared: prepared, findMatch: findMatch);
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _stageChapter(
    int index, {
    ReadingPosition? position,
    bool highlightBookmark = false,
    ReaderMatch? findMatch,
    bool listeningFollow = false,
    int turnDirection = 0,
  }) async {
    final ticket = ++_chapterSwitchTicket, generation = _contentGeneration;
    _pendingChapter = index;
    final hint = Timer(const Duration(milliseconds: 500), () {
      if (mounted && ticket == _chapterSwitchTicket) {
        showNovelFeedback(context, '正在准备章节，当前正文仍可阅读');
      }
    });
    try {
      final prepared = await _prepareDisplayContent(index);
      if (!mounted ||
          ticket != _chapterSwitchTicket ||
          generation != _contentGeneration) {
        return;
      }
      _go(
        index,
        prepared: prepared,
        position: position,
        highlightBookmark: highlightBookmark,
        findMatch: findMatch,
        listeningFollow: listeningFollow,
        turnDirection: turnDirection,
      );
    } catch (error) {
      if (!mounted || ticket != _chapterSwitchTicket) return;
      _showChrome(true);
      final hint = error is FormatException && error.message.isNotEmpty
          ? error.message
          : '章节未能载入，当前正文已保留，请重试';
      showNovelFeedback(context, hint);
    } finally {
      hint.cancel();
      if (ticket == _chapterSwitchTicket) _pendingChapter = null;
    }
  }

  Future<_PreparedReaderChapter> _prepareDisplayContent(
    int index, {
    bool refresh = false,
  }) {
    final spec = _displaySpec;
    if (!refresh) {
      if (_cachedDisplay(index) case final cached?) return Future.value(cached);
      if (_displayLoads[index] case (
        spec: final key,
        request: final request,
      ) when key == spec) {
        return request;
      }
    }
    final region = _readerTextRegion;
    final hidden = widget.state.hiddenReaderLanguagesFor(widget.novel.id);
    final only = widget.state.onlyReaderLanguageFor(widget.novel.id);
    late final Future<_PreparedReaderChapter> request;
    request = () async {
      try {
        final source = await _prepareContent(index, refresh: refresh);
        await _bookFontReady;
        final placed = placeIllustrations(
          await _automaticIllustrations(source, index),
          widget.state.illustrationsFor(
            widget.novel.id,
            chapterId: _sourceBook.chapters[index].id,
          ),
        );
        final localized = await placed.localizedAsync(Locale('zh', region));
        final result = (
          unfiltered: localized,
          content: localized.withHiddenLanguages(hidden, onlyLanguage: only),
        );
        if (mounted &&
            spec == _displaySpec &&
            (index - _chapter).abs() <= 1 &&
            identical(_displayLoads[index]?.request, request)) {
          _preparedDisplay[index] = (spec: spec, chapter: result);
        }
        return result;
      } finally {
        if (identical(_displayLoads[index]?.request, request)) {
          _displayLoads.remove(index);
        }
      }
    }();
    _displayLoads[index] = (spec: spec, request: request);
    return request;
  }

  Future<void> _catalogue() async {
    _cancelExitRequest();
    _selection.clear();
    if (_catalogueOpen ||
        _toolsOpen ||
        _findOpen ||
        _sourceBook.chapters.isEmpty) {
      return;
    }
    _stopAutoScroll();
    _catalogueOpen = true;
    _followTicket++;
    _followScroll.cancel();
    try {
      final action = await showJellySheet<Object>(
        context: context,
        anchor: _readerDockAnchor,
        sourceContext: _chrome.value == 0
            ? null
            : _readerDockKey.currentContext,
        reduceMotion: widget.state.reduceMotion,
        surfaceWrapper: _readerSurface,
        builder: (context) => ReaderTextRegion(
          region: _readerTextRegion,
          child: ReaderCatalogue(
            novel: _displayBook,
            reduceMotion: widget.state.reduceMotion,
            currentChapter: _chapter,
            position: _currentPosition(),
            initialReversed: widget.state.readerPreferences.catalogueReversed,
            onOrderChanged: (reversed) => widget.state.setReaderPreferences(
              widget.state.readerPreferences.copyWith(
                catalogueReversed: reversed,
              ),
            ),
            cache: widget.repository is OfflineNovelRepository
                ? (widget.repository as OfflineNovelRepository).cache
                : null,
          ),
        ),
      );
      if (!mounted) return;
      if (action is int && (action != _chapter || _opening)) {
        _go(action);
      } else if (action is BookReadingTarget) {
        _openBookTarget(action);
      }
    } finally {
      _catalogueOpen = false;
      _listeningTarget = null;
      _savePosition(notify: false);
      if (mounted) _listeningChanged();
    }
  }

  Future<({ReaderContent? content, Object? error})> _loadContent({
    bool refresh = false,
    _PreparedReaderChapter? prepared,
    ReaderMatch? findMatch,
  }) async {
    var index = _chapter;
    final source = _sourceBook;
    final sourceId = index >= 0 && index < source.chapters.length
        ? source.chapters[index].id
        : null;
    final generation = ++_contentGeneration;
    // 简繁表按需加载，加载失败时按原文渲染。
    final conversion = _readerPreferences.chineseConversion;
    final conversionReady = ChineseConversion.isReady(conversion);
    await ChineseConversion.ensure(conversion);
    if (!mounted || generation != _contentGeneration) {
      return (content: null, error: null);
    }
    if (!conversionReady && ChineseConversion.isReady(conversion)) {
      // 启动时首帧可能先按原文渲染过标题和正文，表就绪后丢弃这批缓存。
      _preparedContent.clear();
      _automaticContent.clear();
      _contentLoads.clear();
      _preparedDisplay.clear();
      _displayLoads.clear();
      _titleProjectionBase = null;
      _titleProjectionCache = null;
      _titleProjectionSignature = null;
    }
    _illustrationsRefreshing = false;
    _chapterRevealPending = false;
    _chapterReveal.value = 1;
    // Picker results can arrive between frames. Carry expected request failure
    // as data, rather than an exceptional future awaiting the next UI listener.
    try {
      final directory = await _prepareReaderDirectory();
      if (!mounted || generation != _contentGeneration) {
        return (content: null, error: null);
      }
      if (!identical(directory, _sourceBook)) {
        final mapped = sourceId == null
            ? 0
            : directory.chapters.indexWhere(
                (chapter) => chapter.id == sourceId,
              );
        if (mapped < 0) throw const FormatException('当前章节已不在目录中');
        _readerBook = directory;
        index = _chapter = mapped;
        _restorePending = _readerPosition(_restorePending);
        // These caches are indexed by the adopted directory, never by an
        // obsolete position in the pre-recovery chapter table.
        _preparedContent.clear();
        _automaticContent.clear();
        _contentLoads.clear();
        _preparedDisplay.clear();
        _displayLoads.clear();
        prepared = null;
        // The scaffold captures its chapter title outside FutureBuilder.
        // Publish the new table and index together before any new body paints.
        setState(() {});
      }
      final display =
          prepared ?? await _prepareDisplayContent(index, refresh: refresh);
      final content = display.content, localized = display.unfiltered;
      if (mounted && index == _chapter && generation == _contentGeneration) {
        _currentContent = content;
        _unfilteredContent = localized;
        if (findMatch != null) _showFindMatch(findMatch);
        if (_restorePending case final saved?) {
          _restorePending = _resolveContentPosition(saved);
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && generation == _contentGeneration) {
            _listeningTarget = null;
            _listeningChanged();
            if (!_paginated && _scroll.hasClients) {
              final fraction = _scrollSourceFraction(_scroll.offset);
              if (fraction != null) _reportChromeSourceProgress(fraction);
            }
            _deferContentWarmup(generation, content);
            unawaited(_autoFetchReviews(index));
          }
        });
        final reduce =
            !_readerPreferences.chapterEntrance ||
            widget.state.reduceMotion ||
            MediaQuery.disableAnimationsOf(context);
        if (reduce) {
          _chapterReveal.value = 1;
        } else {
          _chapterRevealPending = true;
          _chapterReveal.value = 0;
        }
      }
      return (content: content, error: null);
    } catch (error, stack) {
      debugPrint('[reader] content load failed: $error');
      debugPrintStack(stackTrace: stack);
      if (mounted && generation == _contentGeneration) _showChrome(true);
      return (content: null, error: error);
    }
  }

  @override
  void didChangeMetrics() {
    if (!mounted || !_ready || _restoring) return;
    final view = View.of(context);
    final width = view.physicalSize.width / view.devicePixelRatio;
    if ((width - _layoutWidth).abs() < 1) return;
    final position = _currentPosition();
    if (position != null) _prepareRestore(position);
  }

  @override
  void didChangeTextScaleFactor() {
    if (!mounted) return;
    final position = _currentPosition();
    if (position != null) _prepareRestore(position);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _activityForeground = state == AppLifecycleState.resumed;
    _syncReadingActivity();
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _stopAutoScroll();
      _idleSave?.cancel();
      _savePosition(notify: false);
    }
    _followTicket++;
    _followScroll.cancel();
    _listeningTarget = null;
    if (state == AppLifecycleState.resumed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _listeningChanged();
      });
    }
  }

  double _scrollReadingInset(ReaderPreferences preferences) =>
      ((preferences.hideSystemStatus
                  ? 12.0
                  : FrostedHeader.toolbarHeight + 12) -
              preferences.marginTop)
          .clamp(0.0, double.infinity);

  double _systemStatusExtent(BuildContext context) => !_hideSystemStatus
      ? 0
      : _showStatusInfo
      ? ReaderStatusFooter.heightFor(
              context,
              fontSize: _readerPreferences.statusFontSize,
            ) +
            math.max(0, _readerPreferences.statusTopOffset)
      : math.max(
          MediaQuery.viewPaddingOf(context).top,
          AppWindowInsets.viewPaddingOf(context).top,
        );

  double _chromeStatusInset(BuildContext context) => _hideSystemStatus
      ? (_systemStatusExtent(context) - MediaQuery.viewPaddingOf(context).top)
            .clamp(0.0, double.infinity)
      : 0;

  double _readerHeaderTop(BuildContext context) {
    final safe = MediaQuery.viewPaddingOf(context).top;
    return math.max(
      LocalPlatform.ios ? safe : 0,
      safe + _chromeStatusInset(context) - 6,
    );
  }

  void _landBookmark(ReadingPosition? saved, {int? paragraphIndex}) {
    if (!_bookmarkLandingPending ||
        (_paginated ? !_paged.ready : !_scroll.hasClients)) {
      return;
    }
    _bookmarkLandingPending = false;
    final savedIndex = paragraphIndex ?? saved?.paragraphIndex;
    final index =
        savedIndex != null && savedIndex >= 0 && savedIndex < _paragraphCount
        ? savedIndex
        : (_paginated
                  ? _paged.anchor?.paragraph
                  : _paragraphRegistry
                        .capture(_scroll.offset + _readingInset)
                        ?.index) ??
              0;
    if (index >= _paragraphCount) return;
    _bookmarkLanding.value = index;
    _bookmarkLandingTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) _bookmarkLanding.value = null;
    });
  }

  LocalBookStore? get _readerLocalStore =>
      widget.repository is OfflineNovelRepository
      ? (widget.repository as OfflineNovelRepository).local
      : null;

  @override
  Widget build(BuildContext context) {
    _lastDirectoryOrdinal = _directoryOrdinal;
    var chapter = _sourceBook.chapters.isEmpty
        ? const NovelChapter('目录为空', '')
        : _sourceBook.chapters[_chapter];
    if (_authoredDirectory) {
      chapter = NovelChapter(
        _sourceBook.readingTitleFor(_chapter),
        chapter.content,
        id: chapter.id,
        volumeId: chapter.volumeId,
        volumeTitle: chapter.volumeTitle,
      );
    }
    _layoutWidth = MediaQuery.sizeOf(context).width;
    _layoutTypeface = _readerFontId;
    final appTheme = Theme.of(context);
    final appDark = appTheme.brightness == Brightness.dark;
    // 阅读页内部的界面文字跟随有效区域：显式简繁时用简体区域，避免 AppText
    // 再按香港/台湾区域转换一次，正文与目录只保留文本管线这一层转换。
    return ReaderTextRegion(
      region: _readerTextRegion,
      child: PopScope<void>(
        canPop: _allowExit,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _requestExit();
        },
        child: ReaderAppearance(
          state: widget.state,
          bookId: widget.novel.id,
          appTheme: appTheme,
          child: Builder(
            builder: (context) => _readerScaffold(context, chapter, appDark),
          ),
        ),
      ),
    );
  }

  void _openReader() {
    if (!_opening) return;
    _cancelExitRequest();
    AppHaptics.play(context, HapticCue.pageTurn);
    setState(() => _opening = false);
  }

  void _returnToOpening() {
    if (_opening || _boundaryQueued) return;
    _boundaryQueued = true;
    final generation = _contentGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _boundaryQueued = false;
      if (!mounted || generation != _contentGeneration || _chapter != 0) {
        return;
      }
      _savePosition(notify: false);
      _stopAutoScroll();
      _suspendListeningFollow();
      AppHaptics.play(context, HapticCue.pageTurn);
      setState(() {
        _ready = false;
        _opening = true;
      });
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool _canHandoff(BuildContext context) {
    final sync = LanSyncScope.maybeOf(context);
    return isLocalBook(widget.novel.id)
        ? sync?.books != null
        : widget.novel.id > 0 && sync?.repository != null;
  }

  double _readerHeaderExtent(BuildContext context) =>
      math.max(46, MediaQuery.textScalerOf(context).scale(16) * 1.25);

  /// 页眉区高度：正文顶部需让出的空间（内边距 + 一行）。
  double _headerZoneExtent(BuildContext context, ReaderPreferences prefs) {
    final line =
        MediaQuery.textScalerOf(context).scale(prefs.statusFontSize) * 1.4;
    return prefs.headerPadding.top + line + prefs.headerPadding.bottom;
  }

  Widget _readerHeader(BuildContext context) => Listener(
    onPointerDown: (_) => _contentTapSurface.commitPreview(),
    child: ReaderChromeLayer(
      key: const ValueKey('reader-chrome-header'),
      animation: _chrome,
      interactionThreshold: 0,
      slide: const Offset(0, -1),
      child: ControlMaterialScope.chrome(
        child: ActiveListenableBuilder(
          listenable: Listenable.merge([
            widget.state.settingsChanges,
            widget.state.historyChanges,
          ]),
          builder: (context) {
            final safe = MediaQuery.viewPaddingOf(context);
            final canOpenDetails =
                widget.directEntry && widget.state.directReading;
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16 + safe.left,
                _readerHeaderTop(context),
                16 + safe.right,
                16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 46,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: GlassIconButton(
                            key: const ValueKey('reader-back-entry'),
                            icon: CupertinoIcons.back,
                            label: widget.directEntry ? '返回' : '返回详情',
                            onPressed: () {
                              dismissNovelFeedback(context);
                              unawaited(_exitReader());
                            },
                          ),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Semantics(
                            button: canOpenDetails,
                            child: JellyTapSurface(
                              key: const ValueKey('reader-title-details'),
                              onTap: canOpenDetails ? _bookDetails : null,
                              haptic: canOpenDetails ? HapticCue.action : null,
                              child: AppText(
                                _sourceBook.title,
                                key: const ValueKey('reader-header-book-title'),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  height: 1.25,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 46,
                        child: GlassIconButton(
                          key: const ValueKey('reader-more-entry'),
                          icon: CupertinoIcons.ellipsis,
                          label: '更多',
                          onPressed: _openReaderMore,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );

  static const List<ReaderMoreEntry> _readerDockCatalog = [
    ReaderMoreEntry(
      id: 'catalogue',
      label: '目录',
      icon: CupertinoIcons.list_bullet,
    ),
    ReaderMoreEntry(
      id: 'bookmarks',
      label: '书签',
      icon: CupertinoIcons.bookmark,
    ),
    ReaderMoreEntry(
      id: 'listening',
      label: '听书',
      icon: CupertinoIcons.headphones,
    ),
    ReaderMoreEntry(id: 'source', label: '换源', icon: CupertinoIcons.arrow_swap),
    ReaderMoreEntry(
      id: 'refresh',
      label: '重载本章',
      icon: CupertinoIcons.arrow_clockwise,
    ),
    ReaderMoreEntry(id: 'find', label: '查找', icon: CupertinoIcons.search),
    ReaderMoreEntry(
      id: 'cacheChapter',
      label: '缓存本章',
      icon: CupertinoIcons.arrow_down_doc,
      pinnable: false,
    ),
    ReaderMoreEntry(
      id: 'editContent',
      label: '编辑正文',
      icon: CupertinoIcons.pencil,
      pinnable: false,
    ),
    ReaderMoreEntry(id: 'night', label: '深浅色', icon: CupertinoIcons.moon),
    ReaderMoreEntry(id: 'settings', label: '设置', icon: CupertinoIcons.gear),
  ];

  List<String> get _dockActionIds {
    // 只有可固定的条目能进底部栏；一次性动作（缓存本章、编辑正文）即便
    // 出现在旧记录里也会被丢掉。
    final known = {
      for (final entry in _readerDockCatalog)
        if (entry.pinnable) entry.id,
    };
    final picked = [
      for (final id in _readerPreferences.dockActions)
        if (known.contains(id)) id,
    ];
    if (picked.isEmpty) return ReaderPreferences.defaultDockActions;
    return picked.take(ReaderPreferences.maxDockActions).toList();
  }
}

/// 长章节重新分段的 isolate 入口。
String _resegmentChapterJob(List<Object> args) => ChapterResegmenter.resegment(
  args[0] as String,
  args[1] as String,
  seed: args[2] as int,
);
