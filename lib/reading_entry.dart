enum ReadingEntry {
  discovery('发现页'),
  shelf('书架页');

  const ReadingEntry(this.label);
  final String label;

  static Set<ReadingEntry> decode(Object? value, {bool legacy = false}) =>
      value is List
      ? {
          for (final entry in values)
            if (value.contains(entry.name) ||
                // 本地页已并入书架，旧偏好按书架直读处理。
                entry == ReadingEntry.shelf && value.contains('local'))
              entry,
        }
      : legacy
      ? values.toSet()
      : {};
}
