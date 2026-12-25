part of 'pages.dart';

/// 书架页立体书架预览：加载、失败与兜底提示。
extension _ShelfPreview on _ShelfPageState {
  Widget _preview(List<int> ids) {
    Widget carousel(List<Novel> books) => ArchiveFileCarousel(
      key: ValueKey((
        'bookshelf-preview',
        books.map((book) => book.id).join(','),
        state.shelfContent.followCollection
            ? (
                state.shelfSort,
                state.shelfFilter,
                state.organization.shelfSelected,
                _query.text,
              )
            : state.shelfContent.record,
      )),
      books: books,
      library: state,
      entry: ReadingEntry.shelf,
      reduceMotion: state.reduceMotion,
      animateEntrance: true,
      repeatFill: state.shelfPreferences.repeatFill,
      sourceLabel: (book) => isPendingBook(book.id)
          ? state.pendingBook(book.id)?.shelfLabel ?? '待匹配'
          : state.combinedShelf
          ? bookshelfSource(book.id, _offline)
          : null,
      onOpen: (book, tag) => openDetail(
        context,
        book,
        state,
        widget.repository,
        coverHeroTag: tag,
        entry: ReadingEntry.shelf,
      ),
    );
    final known = [for (final id in ids) ?_known(id)];
    final ready = known.length == ids.length;
    final key = ids.join(',');
    if (!ready && _previewKey != key) {
      _previewKey = key;
      _previewRequest = _resolvePreview(ids);
    }
    return FutureBuilder<List<Novel>>(
      // Keep the same parent for resolved and asynchronously resolved books.
      // Reparenting the carousel on a later rebuild loses its Hero identity.
      key: const ValueKey('shelf-preview-state'),
      future: ready ? null : _previewRequest,
      initialData: ready ? known : null,
      builder: (context, snapshot) {
        if (!ready && snapshot.connectionState != ConnectionState.done) {
          return const ArchiveShelfSkeleton();
        }
        final books = ready ? known : snapshot.data ?? const <Novel>[];
        if (books.isNotEmpty) {
          return _KeepShelfPreviewAlive(child: carousel(books));
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Column(
            children: [
              const AppText('立体书架暂未载入，下方列表仍可整理书籍。'),
              const SizedBox(height: 12),
              GlassTextButton(
                onPressed: () => _rebuild(() {
                  for (final id in ids) {
                    if (_known(id) == null) _requests.remove(id);
                  }
                  _previewKey = null;
                }),
                child: const AppText('重新载入'),
              ),
            ],
          ),
        );
      },
    );
  }
}
