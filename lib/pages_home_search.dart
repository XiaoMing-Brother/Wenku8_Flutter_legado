part of 'pages.dart';

/// 首页搜索区：展开动画、搜索框与搜索范围切换。
extension _HomeSearch on HomeShellState {

  Widget _expandedSearchHeader(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => AnimatedBuilder(
      animation: _searchExpansion,
      child: _searchField(context),
      builder: (context, child) {
        final t = _searchExpansion.value;
        final expansion = NovelMotion.ease.transform(t);
        final wobble = _reduceMotion ? 0.0 : NovelMotion.jelly(t);
        final width = 46 + (constraints.maxWidth - 46) * expansion;
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            ExcludeSemantics(
              child: Opacity(
                opacity: 1 - expansion,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ArchiveMasthead(
                    title: switch (_searchScope) {
                      1 => '书架',
                      2 => '本地',
                      _ => '发现',
                    },
                    code: switch (_searchScope) {
                      1 => 'LIBRARY / BOOKSHELF',
                      2 => 'LOCAL / LIBRARY',
                      _ => 'DISCOVERY / BOOKS',
                    },
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Transform(
                key: const ValueKey('search-jelly-transform'),
                alignment: Alignment.centerRight,
                transform: Matrix4.diagonal3Values(
                  1 + .026 * wobble,
                  1 - .042 * wobble,
                  1,
                ),
                child: IgnorePointer(
                  ignoring: !_searchOpen || t < .4,
                  child: LiquidGlass(
                    key: const ValueKey('expanded-search-bar'),
                    radius: 24 - expansion,
                    elevated: false,
                    activation: wobble.abs() * .35,
                    touchPosition: .94,
                    child: SizedBox(
                      width: width,
                      height: 46,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24 - expansion),
                        child: OverflowBox(
                          alignment: Alignment.centerLeft,
                          minWidth: constraints.maxWidth,
                          maxWidth: constraints.maxWidth,
                          minHeight: 46,
                          maxHeight: 46,
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _searchField(BuildContext context) => Row(
    children: [
      const SizedBox(
        width: 44,
        child: ArchiveIcon(CupertinoIcons.search, size: 19),
      ),
      Expanded(
        child: AppSearchField(
          inputKey: const ValueKey('expanded-search-input'),
          embedded: true,
          showLeading: false,
          hint: _searchScope == 1
              ? '搜索书名或作者，加入书架'
              : _activeSearch.searchField.hint,
          controller: _searchText,
          focusNode: _searchFocus,
          onSubmitted: (query) {
            _activeSearch.searchFor(query);
            _dismissSearchKeyboard();
          },
        ),
      ),
      if (_searchScope != 2)
        if (_bookSourceLibrary case final library?)
          SizedBox(
            width: 44,
            height: 46,
            child: ArchiveIconButton(
              key: const ValueKey('search-source-scope'),
              tooltip: '搜索范围：${library.searchScopeLabel}',
              onPressed: () => _openSearchScope(library),
              icon: ArchiveIcon(
                CupertinoIcons.line_horizontal_3_decrease,
                size: 18,
                color: library.searchScope.isAll
                    ? null
                    : Theme.of(context).extension<AppTonalColors>()?.action,
              ),
            ),
          ),
      SizedBox(
        width: 46,
        height: 46,
        child: ArchiveIconButton(
          key: const ValueKey('inline-search-close'),
          tooltip: '收起搜索',
          onPressed: _closeSearch,
          icon: const ArchiveIcon(CupertinoIcons.xmark, size: 17),
        ),
      ),
    ],
  );

  double _searchTabsHeight(BuildContext context) =>
      math.max(48, MediaQuery.textScalerOf(context).scale(14) * 1.4 + 12) + 16;

  Widget _searchTabs(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 4),
    child: AppControls.segments<BookSearchField>(
      context,
      key: const ValueKey('home-search-tabs'),
      groupValue: _activeSearch.searchField,
      children: {
        BookSearchField.title: Text(appText(context, '书名')),
        BookSearchField.author: Text(appText(context, '作者')),
      },
      onValueChanged: (field) {
        if (field != null) _selectSearchField(field);
      },
    ),
  );
}
