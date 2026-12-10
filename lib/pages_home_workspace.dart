part of 'pages.dart';

/// 首页工作区：标签页、搜索覆盖层与页面骨架。
extension _HomeWorkspace on HomeShellState {

  Widget _buildWorkspace(BuildContext context) => LibraryWorkspace(
    reduceMotion: widget.state.reduceMotion,
    child: PopScope<void>(
      canPop: !_searchMounted,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _searchMounted) _closeSearch();
      },
      child: Scaffold(
        body: Atmosphere(
          // Each tab/search paints its own archive diagram; the shell only
          // supplies the fallback canvas during a transition.
          archiveBackdrop: false,
          child: Stack(
            children: [
              Positioned.fill(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          for (var i = 0; i < _pageWidgets.length; i++)
                            if (i != _tab && i != _outgoingTab) _tabPlane(i),
                          if (_outgoingTab case final outgoing?)
                            _tabPlane(outgoing),
                          _tabPlane(_tab),
                        ],
                      ),
                    ),
                    if (_searchMounted)
                      Positioned.fill(
                        child: IgnorePointer(
                          ignoring: !_searchOpen,
                          child: ArchivePlaneTransition(
                            key: const ValueKey('search-archive-plane'),
                            animation: _searchExpansion,
                            child: Atmosphere(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  top: _searchTabsHeight(context),
                                ),
                                child: InlineSearchResults(
                                  feed: _activeSearch,
                                  state: widget.state,
                                  repository: widget.repository,
                                  onOpenBook: _dismissSearchKeyboard,
                                  allowBlockedTags: _searchScope != 2,
                                  showSources:
                                      _searchScope == 1 &&
                                      widget.state.combinedShelf,
                                  allowShelfQuickAdd: _searchScope == 1,
                                  onRecall: _searchScope != 2
                                      ? _recallSearch
                                      : null,
                                  sourceScopeLabel: _searchScope != 2
                                      ? _searchScopeLabel
                                      : null,
                                  onOpenSourceScope: _searchScope != 2
                                      ? _openSearchScopeAction
                                      : null,
                                  emptyQueryTitle: switch (_searchScope) {
                                    1 => '搜索并加入书架',
                                    2 => '本地书籍',
                                    _ => '你可能会喜欢',
                                  },
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      key: const ValueKey('home-pinned-header'),
                      top: 0,
                      left: 0,
                      right: 0,
                      child: FrostedHeader(
                        extraHeight: _searchMounted
                            ? _searchTabsHeight(context)
                            : 0,
                        child: _searchMounted
                            ? Column(
                                children: [
                                  SizedBox(
                                    height: FrostedHeader.toolbarHeight,
                                    child: _expandedSearchHeader(context),
                                  ),
                                  SizedBox(
                                    height: _searchTabsHeight(context),
                                    child: _searchTabs(context),
                                  ),
                                ],
                              )
                            : ArchiveMotionScope(
                                animation: _pageTransition,
                                enabled: !_reduceMotion,
                                child: Row(
                                  children: [
                                    Expanded(child: _headers[_tab](context)),
                                    if (ListeningScope.maybeOf(context)
                                        case final listening?)
                                      SelectedValueBuilder<
                                        ListeningSnapshot,
                                        Novel?
                                      >(
                                        listenable: listening.snapshot,
                                        select: (session) => session.active
                                            ? session.novel
                                            : null,
                                        builder: (context, novel, _) =>
                                            novel == null
                                            ? const SizedBox.shrink()
                                            : Padding(
                                                padding: const EdgeInsets.only(
                                                  left: 4,
                                                ),
                                                child: GlassIconButton(
                                                  key: const ValueKey(
                                                    'home-listening-entry',
                                                  ),
                                                  icon:
                                                      CupertinoIcons.headphones,
                                                  label:
                                                      '正在听书 · ${novel.title}',
                                                  onPressed: () {
                                                    // This button does not rebuild at clip boundaries;
                                                    // opening the panel still uses the live cursor.
                                                    final session = listening
                                                        .snapshot
                                                        .value;
                                                    if (session.novel == null ||
                                                        !session.active) {
                                                      return;
                                                    }
                                                    showListeningPanel(
                                                      context,
                                                      controller: listening,
                                                      novel: session.novel!,
                                                      chapter: session.chapter,
                                                      paragraph:
                                                          session
                                                              .current
                                                              ?.paragraph ??
                                                          0,
                                                      reduceMotion: widget
                                                          .state
                                                          .reduceMotion,
                                                      onOpenReader: (target) =>
                                                          pushNovelPage<void>(
                                                            context,
                                                            ReaderPage(
                                                              novel:
                                                                  target.novel,
                                                              state:
                                                                  widget.state,
                                                              repository: widget
                                                                  .repository,
                                                              initialChapter:
                                                                  target
                                                                      .position
                                                                      .chapter,
                                                              initialPosition:
                                                                  target
                                                                      .position,
                                                            ),
                                                            reduceMotion: widget
                                                                .state
                                                                .reduceMotion,
                                                          ),
                                                    );
                                                  },
                                                ),
                                              ),
                                      ),
                                  ],
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              const Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: DockUnderlay(),
              ),
              AnimatedBuilder(
                animation: _searchExpansion,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      22 + MediaQuery.paddingOf(context).left,
                      0,
                      22 + MediaQuery.paddingOf(context).right,
                      DockLayout.bottomPaddingOf(context),
                    ),
                    child: LibraryReflowPart(
                      child: GlassDock(
                        key: const ValueKey('liquid-dock'),
                        selectedIndex: _visibleTabs.indexOf(_tab),
                        reduceMotion: widget.state.reduceMotion,
                        onSelected: (slot) => _selectTab(_visibleTabs[slot]),
                        onReselected: (slot) =>
                            _scrollTabToTop(_visibleTabs[slot]),
                        items: [
                          for (final page in _visibleTabs)
                            HomeShellState._dockItems[page],
                        ],
                      ),
                    ),
                  ),
                ),
                builder: (context, child) => IgnorePointer(
                  ignoring: _searchMounted,
                  child: ExcludeSemantics(
                    excluding: _searchMounted,
                    child: Opacity(
                      opacity: 1 - _searchExpansion.value,
                      child: child,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
