import 'package:flutter/widgets.dart';

import 'app_ui.dart';
import 'library_toolbar.dart';

/// A region's controls stay beside the books they affect, using the same
/// category, filter and view hit areas as the existing collection toolbar.
class BookCollectionRegionToolbar extends StatelessWidget {
  const BookCollectionRegionToolbar({
    super.key,
    required this.title,
    required this.category,
    required this.count,
    required this.onCategory,
    this.onFilter,
    this.onView,
    this.onSettings,
    this.settingsKey,
    this.categoryKey,
    this.filterKey,
    this.viewKey,
    this.subtitle,
    this.loading = false,
    this.activeFilters = 0,
    this.onLayout,
    this.layoutKey,
    this.showTitle = true,
  });
  final String title, category;
  final String? subtitle;
  final int count, activeFilters;
  final bool loading;
  final bool showTitle;
  final VoidCallback? onCategory, onFilter, onView, onSettings, onLayout;
  final Key? categoryKey, filterKey, viewKey, settingsKey, layoutKey;

  @override
  Widget build(BuildContext context) {
    final toolbar = LibraryToolbar(
      category: category,
      count: count,
      onCategory: onCategory,
      onOptions: onFilter,
      onView: onView,
      onSettings: onSettings,
      categoryKey: categoryKey,
      optionsKey: filterKey,
      viewKey: viewKey,
      settingsKey: settingsKey,
      loading: loading,
      activeFilters: activeFilters,
    );
    if (!showTitle) return toolbar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: ArchiveSection(
                title: title,
                code: 'LIBRARY / SHELF',
                subtitle: subtitle ?? '',
              ),
            ),
            if (onLayout != null) ...[
              const SizedBox(width: 12),
              GlassTextButton(
                key: layoutKey,
                compact: true,
                onPressed: onLayout,
                child: const AppText('整体布局'),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        toolbar,
      ],
    );
  }
}
