part of 'local_books.dart';

enum LocalMaintenanceTask { layout, covers, storage, directory }

ReaderRichBody _decodeCoordinateBody(String text) =>
    ReaderRichBody.decode(text);

class LocalMaintenanceResult {
  const LocalMaintenanceResult(
    this.message, {
    this.changed = false,
    this.freedBytes = 0,
  });
  final String message;
  final bool changed;
  final int freedBytes;
}

Future<void> _maintenanceRecord(File target, Object record) async {
  final next = File('${target.path}.maintenance-next');
  try {
    await next.writeAsString(jsonEncode(record), flush: true);
    await next.rename(target.path);
  } finally {
    if (await next.exists()) await next.delete();
  }
}

String _sizingIndependent(String body) => ReaderRichBody.decode(body).paragraphs
    .map((p) {
      final image = readerIllustrationUrl(p);
      return image == null ? p : '<!--image-->$image<!--image-->';
    })
    .join('\n\n');

/// All work is file-backed on a worker isolate. One metadata rename commits the
/// new body generation; until then the complete old generation stays readable.
Future<Map<String, dynamic>> _upgradeStoredEpub(
  ({String root, int id, LocalImportOptions options}) job,
) async {
  final folder = Directory('${job.root}/${job.id}');
  final metadata = File('${folder.path}/book.json');
  final record =
      jsonDecode(await metadata.readAsString()) as Map<String, dynamic>;
  final source = Map<String, dynamic>.from(record['source']);
  if (source['richText'] == 2) return source;
  final oldPrefix =
      {
        'layout-rich-v1',
        'layout-rich-v2',
        'layout-markup-v1',
      }.contains(source['layoutFolder'])
      ? '${source['layoutFolder']}/'
      : '';
  final staging = Directory('${folder.path}/.layout-rich-next');
  if (await staging.exists()) await staging.delete(recursive: true);
  await staging.create();
  final stream = InputFileStream('${folder.path}/original');
  try {
    final archive = readLocalBookArchive(stream, maxSize: 1024 * 1024 * 1024);
    final names = <String, String>{};
    final old = _epub(
      LocalBookInput(source['name'], Uint8List(0)),
      job.id,
      source['digest'],
      archive: archive,
      normalizeMarkup: source['epubMarkup'] == epubMarkupVersion,
      preserveRichText: source['richText'] == 1,
      richLayoutLevel: 1,
      autoTitles: job.options.autoTitles,
      mergeUnlistedIllustrations: job.options.inlineEpubImages,
      saveBody: (i, body) =>
          File('${staging.path}/old-$i.txt').writeAsStringSync(body),
      appendBody: (i, body) => File(
        '${staging.path}/old-$i.txt',
      ).writeAsStringSync(body, mode: FileMode.append),
      saveImage: (name, file) => names[file.name] = name,
    );
    final chapters = record['chapters'] as List;
    if (old.novel.chapters.length != chapters.length ||
        old.origins.toSet().length != old.origins.length) {
      throw const FormatException('旧目录与原书不一致，已保留原书和阅读记录');
    }
    for (var i = 0; i < chapters.length; i++) {
      final before = await File(
        '${folder.path}/${oldPrefix}c${chapters[i]['id']}.txt',
      ).readAsString();
      final restored = await File(
        '${staging.path}/old-${i + 1}.txt',
      ).readAsString();
      if (_sizingIndependent(before) != _sizingIndependent(restored)) {
        throw const FormatException('旧正文与原书不一致，未改写正文或阅读记录');
      }
    }
    final rich = _epub(
      LocalBookInput(source['name'], Uint8List(0)),
      job.id,
      source['digest'],
      archive: archive,
      normalizeMarkup: source['epubMarkup'] == epubMarkupVersion,
      autoTitles: job.options.autoTitles,
      mergeUnlistedIllustrations: job.options.inlineEpubImages,
      imageNames: names,
      saveBody: (i, body) =>
          File('${staging.path}/new-$i.txt').writeAsStringSync(body),
      appendBody: (i, body) => File(
        '${staging.path}/new-$i.txt',
      ).writeAsStringSync(body, mode: FileMode.append),
      saveImage: (name, file) => names.putIfAbsent(file.name, () => name),
    );
    final targets = {
      for (final (i, origin) in rich.origins.indexed) origin: i + 1,
    };
    for (var i = 0; i < chapters.length; i++) {
      final before = ReaderRichBody.decode(
        await File(
          '${folder.path}/${oldPrefix}c${chapters[i]['id']}.txt',
        ).readAsString(),
      );
      final index = targets[old.origins[i]];
      // A standalone notes-only section remains in its old directory slot.
      // No chapter ID or series reference is removed by an enrichment.
      final next = index == null
          ? before
          : ReaderRichBody.decode(
              await File('${staging.path}/new-$index.txt').readAsString(),
            );
      final body = ReaderRichBody(
        next.paragraphs,
        formats: next.formats,
        notes: next.notes,
        revision: 'epub-rich-v2',
        coordinateMap: ReaderCoordinateMap.between(
          before.paragraphs,
          next.paragraphs,
          sourceRevision: before.revision,
          previous: before.coordinateMap,
        ),
      ).encode();
      ReaderRichBody.decode(
        body,
      ); // Validate the exact persisted map, not a second parser result.
      await File(
        '${staging.path}/c${chapters[i]['id']}.txt',
      ).writeAsString(body, flush: true);
    }
    await for (final file in staging.list()) {
      if (file is File &&
          RegExp(
            r'^(old|new)-[0-9]+\.txt$',
          ).hasMatch(file.uri.pathSegments.last)) {
        await file.delete();
      }
    }
    final mediaFile = File('${folder.path}/media.json');
    final entries = <String, dynamic>{};
    if (await mediaFile.exists()) {
      final media = jsonDecode(await mediaFile.readAsString());
      if (media is! Map || media['version'] != 1 || media['entries'] is! Map) {
        throw const FormatException('旧插图索引需要修复，已保留原书');
      }
      entries.addAll(Map<String, dynamic>.from(media['entries']));
    }
    for (final entry in names.entries) {
      if (entries[entry.value] != null && entries[entry.value] != entry.key) {
        throw const FormatException('旧插图索引与原书不一致，未改写');
      }
      entries[entry.value] = entry.key;
    }
    await _maintenanceRecord(mediaFile, {'version': 1, 'entries': entries});
    final target = Directory('${folder.path}/layout-rich-v2');
    if (await target.exists()) await target.delete(recursive: true);
    await staging.rename(target.path);
    final changed = {
      ...source,
      'richText': 2,
      'layoutFolder': 'layout-rich-v2',
      'publisherSpacing': 1,
      'publisherLanguages': epubPublisherLanguageVersion,
      'imageSizing': 1,
    };
    await _maintenanceRecord(metadata, {...record, 'source': changed});
    return changed;
  } finally {
    stream.closeSync();
    if (await staging.exists()) await staging.delete(recursive: true);
  }
}

/// 按当前默认目录规则重新解析 TXT 目录（如把盗版头/简介归入「前言」）。
/// 将旧阅读位置映射到重新解析后的目录，保留原来的章节对象与批注内容。
typedef LocalDirectoryResolver = Future<Map<String, dynamic>> Function(Map<String, dynamic>);

class LocalDirectoryChange {
  LocalDirectoryChange(
    this.before,
    this.after,
    this.chapters, {
    this.oldChapterIds = const [],
  });
  final List<(int,int)> before, after;
  final List<NovelChapter> chapters;
  final List<int> oldChapterIds;

  // 用原文中非空物理行的序号定位，保留重复段落及同段内的字符偏移。
  Future<Map<String,dynamic>> resolve(Map<String,dynamic> value) async {
    final id = value['chapterId'] as int? ?? 0;
    final byId = id > 0 ? oldChapterIds.indexOf(id) : -1;
    final index = byId >= 0 ? byId : value['chapter'] as int? ?? 0;
    if(index < 0 || index >= before.length) throw const FormatException('旧章节定位无效');
    final (start,end) = before[index];
    final paragraph = value['paragraphIndex'] as int? ??
        ((value['fraction'] as num? ?? 0) * (end-start)).round();
    final line = (start + paragraph).clamp(start,end);
    var low = 0, high = after.length-1;
    while(low < high) {
      final middle = (low+high) ~/ 2;
      if(after[middle].$2 < line) {
        low=middle+1;
      } else {
        high=middle;
      }
    }
    final (first,last) = after[low];
    final at = line.clamp(first,last) - first;
    return {
      ...value,
      'chapter':low, 'chapterId':chapters[low].id, 'paragraphIndex':at,
      if(line < first || line > last) ...{'textOffset':0,'paragraphFraction':0},
      'fraction':at/max(1,last-first+1),'offset':0,'width':0,'layout':'','contentRevision':'',
    };
  }
}

Future<({LocalDirectoryChange change, List<List<int>> ranges})> _indexDirectory((
  {String name, String oldPath, String nextPath, String staging, bool linked,
   LocalImportOptions previous, LocalImportOptions options, List<int> oldChapterIds}
) job) async {
  Stream<String> read(String path) => localTextBytes(File(path)).transform(utf8.decoder);
  final before = <(int,int)>[], after = <(int,int)>[];
  await indexTextChapters(read(job.oldPath),job.name, options:job.previous,paragraphRanges:before);
  final parsed = await indexTextChapters(read(job.nextPath),job.name, options:job.options,paragraphRanges:after,
    save:job.linked ? null : (index,body)=>writeCompressedLocalText(File('${job.staging}/c$index.txt'),body));
  return (change:LocalDirectoryChange(before,after,parsed.chapters,oldChapterIds:job.oldChapterIds),ranges:parsed.ranges);
}

Future<String?> _rebuildStoredCover(
  ({String root, int id, LocalDocumentInput original}) job,
) async {
  final folder = Directory('${job.root}/${job.id}');
  final metadata = File('${folder.path}/book.json');
  final record =
      jsonDecode(await metadata.readAsString()) as Map<String, dynamic>;
  final source = record['source'] as Map;
  final buffer = job.original.open();
  try {
    final parsed = _epub(
      LocalBookInput(source['name'], Uint8List(0)),
      job.id,
      source['digest'],
      archive: readLocalBookArchive(buffer.stream, maxSize: 1024 * 1024 * 1024),
      coverOnly: true,
    );
    if (parsed.novel.coverUrl == null || parsed.images.isEmpty) return null;
    final image = parsed.images.entries.first;
    final target = File('${folder.path}/${image.key}');
    final next = File('${target.path}.maintenance-next');
    try {
      await next.writeAsBytes(image.value, flush: true);
      await next.rename(target.path);
    } finally {
      if (await next.exists()) await next.delete();
    }
    await _maintenanceRecord(metadata, {
      ...record,
      'novel': {...record['novel'] as Map, 'coverUrl': parsed.novel.coverUrl},
    });
    return parsed.novel.coverUrl;
  } finally {
    buffer.close();
  }
}

Future<int> _compactStoredEpub(
  ({String root, int id, LocalImportOptions options}) job,
) async {
  final folder = Directory('${job.root}/${job.id}');
  final metadata =
      jsonDecode(await File('${folder.path}/book.json').readAsString())
          as Map<String, dynamic>;
  final source = metadata['source'] as Map;
  final stream = InputFileStream('${folder.path}/original');
  var freed = 0;
  try {
    final archive = readLocalBookArchive(stream, maxSize: 1024 * 1024 * 1024);
    final entries = <String, String>{};
    final index = File('${folder.path}/media.json');
    if (await index.exists()) {
      final value = jsonDecode(await index.readAsString());
      if (value is! Map || value['version'] != 1 || value['entries'] is! Map) {
        throw const FormatException('插图索引有误，未清理原书资源');
      }
      entries.addAll(Map<String, String>.from(value['entries']));
    } else {
      _epub(
        LocalBookInput(source['name'], Uint8List(0)),
        job.id,
        source['digest'],
        archive: archive,
        autoTitles: job.options.autoTitles,
        preserveRichText: (source['richText'] as int? ?? 0) >= 1,
        richLayoutLevel: source['richText'] as int? ?? 1,
        mergeUnlistedIllustrations: job.options.inlineEpubImages,
        saveBody: (_, _) {},
        appendBody: (_, _) {},
        saveImage: (name, file) => entries[name] = file.name,
      );
      await _maintenanceRecord(index, {'version': 1, 'entries': entries});
    }
    // Only exact, recoverable duplicate images are removed. Covers retain their
    // fast local path; damaged originals or unmatched files remain untouched.
    for (final entry in entries.entries) {
      if (!RegExp(
        r'^img-[0-9]+\.(png|jpg|jpeg|webp|gif)$',
      ).hasMatch(entry.key)) {
        continue;
      }
      final file = File('${folder.path}/${entry.key}'),
          original = archive.findFile(entry.value);
      if (!await file.exists() ||
          original == null ||
          !original.isFile ||
          original.size > 8 * 1024 * 1024 ||
          await file.length() != original.size) {
        continue;
      }
      if (!listEquals(await file.readAsBytes(), original.readBytes())) continue;
      final length = await file.length();
      await file.delete();
      freed += length;
    }
    if ({
      'layout-rich-v1',
      'layout-rich-v2',
      'layout-markup-v1',
    }.contains(source['layoutFolder'])) {
      final chapters = metadata['chapters'] as List;
      for (final chapter in chapters) {
        final active = File(
          '${folder.path}/${source['layoutFolder']}/c${chapter['id']}.txt',
        );
        if (!await active.exists()) {
          throw const FormatException('升级正文不完整，旧正文已保留');
        }
        final body = ReaderRichBody.decode(await active.readAsString());
        if (body.coordinateMap == null || body.paragraphs.isEmpty) {
          throw const FormatException('定位数据不完整，旧正文已保留');
        }
      }
      for (final chapter in chapters) {
        final obsolete = File('${folder.path}/c${chapter['id']}.txt');
        if (await obsolete.exists()) {
          final size = await obsolete.length();
          await obsolete.delete();
          freed += size;
        }
      }
      if (source['layoutFolder'] == 'layout-rich-v2') {
        // The previous rich generation is also recoverable after all active
        // chapters and chained coordinate maps have been validated.
        final previous = Directory('${folder.path}/layout-rich-v1');
        if (await previous.exists()) {
          for (final chapter in chapters) {
            final file = File('${previous.path}/c${chapter['id']}.txt');
            if (await file.exists()) {
              final size = await file.length();
              await file.delete();
              freed += size;
            }
          }
          if (await previous.list().isEmpty) await previous.delete();
        }
      }
    }
    return freed;
  } finally {
    stream.closeSync();
  }
}

extension LocalBookMaintenance on LocalBookStore {
  bool canResolveCoordinates(int id, Map<String, dynamic> position) {
    final book = this.book(id);
    if (book == null || book.chapters.isEmpty) return false;
    final chapter = position['chapterId'] is int && position['chapterId'] > 0
        ? book.chapters.where((c) => c.id == position['chapterId']).firstOrNull
        : book.chapters.elementAtOrNull(position['chapter'] as int? ?? 0);
    if (chapter == null) return false;
    final base = _seriesChapters[id]?[chapter.id]?.bookId ?? id;
    if (position['contentRevision'] == 'epub-rich-v2' &&
        _sources[base]?['layoutFolder'] != 'layout-markup-v1') {
      return false;
    }
    return _sources[base]?['richText'] == 2 ||
        _sources[base]?['layoutFolder'] == 'layout-markup-v1';
  }

  Future<Map<String, dynamic>> resolveReadingCoordinates(
    int id,
    Map<String, dynamic> position, {
    Map<int, Future<ReaderRichBody>>? chapterCache,
  }) async {
    if (!canResolveCoordinates(id, position)) return position;
    final novel = book(id);
    if (novel == null || novel.chapters.isEmpty) return position;
    final chapter = position['chapterId'] is int && position['chapterId'] > 0
        ? novel.chapters.where((c) => c.id == position['chapterId']).firstOrNull
        : novel.chapters.elementAtOrNull(position['chapter'] as int? ?? 0);
    if (chapter == null) return position;
    Future<ReaderRichBody> read() async {
      final text = await chapterContent(id, chapter);
      return text.length > 64 * 1024
          ? compute(_decodeCoordinateBody, text)
          : ReaderRichBody.decode(text);
    }

    final pending = chapterCache?.remove(chapter.id) ?? read();
    if (chapterCache != null) {
      chapterCache[chapter.id] = pending;
      if (chapterCache.length > 2) chapterCache.remove(chapterCache.keys.first);
    }
    final body = await pending;
    if (body.revision.isEmpty) return position;
    final coordinates = body.coordinateMap;
    if (coordinates == null) {
      return {...position, 'contentRevision': body.revision};
    }
    if (!coordinates.accepts(position['contentRevision'] as String? ?? '')) {
      return position;
    }
    final target = coordinates.resolve(
      paragraphs: body.paragraphs,
      paragraph: position['paragraphIndex'] as int?,
      offset: position['textOffset'] as int?,
      paragraphFraction: (position['paragraphFraction'] as num? ?? 0)
          .toDouble(),
      fraction: (position['fraction'] as num? ?? 0).toDouble(),
      revision: position['contentRevision'] as String? ?? '',
    );
    return {
      ...position,
      'contentRevision': body.revision,
      'paragraphIndex': target.paragraph,
      'textOffset': target.offset,
      'paragraphFraction': target.fraction,
      'offset': 0,
      'width': 0,
      'layout': '',
    };
  }

  Set<int> maintenanceOriginals(Iterable<int> ids) => {
    for (final id in ids)
      if (_books.containsKey(id))
        id
      else
        ...?_series[id]?.volumes.map((v) => v.bookId),
  };

  Future<LocalMaintenanceResult> _rebuildDirectory(
    int id, LocalImportOptions? requested, String encoding,
    Future<bool> Function(LocalDirectoryChange)? preview,
    Future<void> Function(LocalDirectoryResolver)? remap,
  ) async {
    final name = _sources[id]!['name'] as String;
    if (!name.toLowerCase().endsWith('.txt')) return const LocalMaintenanceResult('仅 TXT 支持重新解析目录');
    if (seriesFor(id) != null) return const LocalMaintenanceResult('请先恢复为独立书籍再修改目录');
    final folder = Directory('${directory.path}/$id');
    final metadata = File('${folder.path}/book.json');
    final record = jsonDecode(await metadata.readAsString()) as Map<String,dynamic>;
    final previous = importOptionsFor(id);
    var options = requested ?? LocalImportOptions(autoTitles:previous.autoTitles);
    final staging = await folder.createTemp('.directory-');
    final linked = isLinkedText(id);
    final documents = BookDocuments();
    String? decodedPath;
    var keepBackup = false;
    try {
      var old = File('${folder.path}/decoded.txt');
      if (!await localTextExists(old)) old = File('${folder.path}/original');
      var next = old;
      LocalTextSource? source;
      final checkpoints = <List<int>>[];
      if (linked) {
        final index = _linkedIndex(id);
        old = File('${staging.path}/before');
        await index.text(textAccess).transform(utf8.encoder).pipe(old.openWrite());
        next = old;
        source = index.source;
        if(encoding == 'auto' || encoding == source.encoding) {
          checkpoints.addAll(index.checkpoints);
        } else {
          final updated = await textAccess.inspect(source.reference, encoding:encoding);
          if(updated.digest != source.digest) throw const FormatException('原书已发生变化，请重新关联');
          source = updated;
          Stream<String> blocks() async* {
            var offset=0, chars=0;
            while(offset<updated.size) {
              final block=await textAccess.block(updated,offset);
              if(block.next<=offset || block.next>updated.size) throw const FormatException('关联文件读取失败');
              checkpoints.add([chars,offset]);
              yield block.text;
              chars+=block.text.length;
              offset=block.next;
            }
          }
          next=File('${staging.path}/after');
          await blocks().transform(utf8.encoder).pipe(next.openWrite());
        }
      } else if(encoding != 'auto' && Platform.isAndroid) {
        decodedPath = await documents.decodeStoredText(id,encoding);
        next = File(decodedPath);
        await next.openRead().transform(gzip.encoder).pipe(File('${staging.path}/decoded.txt.gz').openWrite());
      }
      if (!await localTextExists(old)) throw const FormatException('缺少原书，无法重新解析');
      if (options.autoTocRule) {
        final store = TxtTocRuleStore.shared;
        await store.load();
        final sample = StringBuffer();
        await for(final piece in localTextBytes(next).transform(utf8.decoder)) {
          sample.write(piece);
          if(sample.length>=20000) break;
        }
        final rule = selectTxtTocRule(store.rules,sample.toString().substring(0,min(sample.length,20000)));
        options = rule == null ? options.withoutAutoTocRule() : options.withTocRule(rule.chapterRule,rule.volumeRule);
      }
      final parsed = await compute(_indexDirectory,(
        name:name,oldPath:old.path,nextPath:next.path,staging:staging.path,linked:linked,
        previous:previous,options:options,
        oldChapterIds:[for(final c in record['chapters'] as List) (c['id'] as num).toInt()],
      ));
      final change=parsed.change;
      final chapters=change.chapters;
      final count=(record['chapters'] as List).length;
      if(change.before.length != count) throw const FormatException('旧目录与原文不一致，已保留原书');
      if(remap==null && !listEquals(change.before,change.after)) return const LocalMaintenanceResult('目录结构变化，需要确认阅读位置映射');
      if(preview!=null && !await preview(change)) return const LocalMaintenanceResult('已取消重新解析');
      final updated = {
        ...record,
        'novel':{...(record['novel'] as Map),'chapterCount':chapters.length},
        'chapters':[for(final c in chapters) {'id':c.id,'title':c.title,'volumeId':c.volumeId,'volumeTitle':c.volumeTitle}],
        'source':{
          ...(record['source'] as Map),'importOptions':options.toJson(),
          if(source!=null) 'linkedText': LocalTextIndex(source,checkpoints,parsed.ranges).toJson(),
          if(decodedPath!=null) 'encoding':'decoded',
          'directoryReparsedAt':DateTime.now().millisecondsSinceEpoch,
        },
      };
      await File('${staging.path}/book.json').writeAsString(jsonEncode(updated),flush:true);
      final backup=await staging.createTemp('backup-');
      final moved=<String>[], installed=<String>[];
      try {
        for(final file in [
          if(!linked) for(var i=1;i<=max(count,chapters.length);i++) 'c$i.txt',
          if(decodedPath!=null) 'decoded.txt',
          'book.json',
        ]) {
          for(final key in [file,if(file!='book.json') '$file.gz']) {
            final target=File('${folder.path}/$key');
            if(await target.exists()) {
              await target.rename('${backup.path}/$key');
              moved.add(key);
            }
            final fresh=File('${staging.path}/$key');
            if(await fresh.exists()) {
              await fresh.rename(target.path);
              installed.add(key);
            }
          }
        }
        await load();
        if(_books[id]?.chapters.length!=chapters.length) throw const FormatException('新目录校验失败');
        await remap?.call(change.resolve);
      } catch (_) {
        keepBackup=true;
        for(final key in installed) { await File('${folder.path}/$key').delete(); }
        for(final key in moved) { await File('${backup.path}/$key').rename('${folder.path}/$key'); }
        await load();
        keepBackup=false;
        rethrow;
      }
      return LocalMaintenanceResult('已重新解析目录：$count → ${chapters.length} 章',changed:true);
    } finally {
      if(!keepBackup) await staging.delete(recursive:true);
      if(decodedPath!=null) await documents.releaseBooks([BookDocumentSelection(name:name,path:decodedPath)]);
    }
  }

  Future<LocalMaintenanceResult> maintain(
    int id,
    LocalMaintenanceTask task, {
    LocalImportOptions? options,
    String encoding = 'auto',
    Future<bool> Function(LocalDirectoryChange)? preview,
    Future<void> Function(LocalDirectoryResolver)? remap,
  }) async {
    late LocalMaintenanceResult result;
    final work = _writes.catchError((Object _) {}).then((_) async {
      final source = _sources[id], before = _books[id];
      if (source == null || before == null) {
        throw const FormatException('本地原书不存在');
      }
      if (isLinkedBook(id) && task == LocalMaintenanceTask.storage) {
        result = const LocalMaintenanceResult('已关联原文件，无重复原书需要清理；必要的排版缓存保留');
        return;
      }
      if ((source['name'] as String).toLowerCase().endsWith('.txt') &&
          task == LocalMaintenanceTask.storage) {
        final bytes = await compute(_compactStoredText, (
          root: directory.path,
          id: id,
        ));
        result = LocalMaintenanceResult(
          bytes > 0 ? '已压缩阅读副本，原书与阅读记录保留' : '无需清理',
          changed: bytes > 0,
          freedBytes: bytes,
        );
        return;
      }
      if (task == LocalMaintenanceTask.directory) {
        result = await _rebuildDirectory(id, options, encoding, preview, remap);
        return;
      }
      if (!(source['name'] as String).toLowerCase().endsWith('.epub')) {
        result = const LocalMaintenanceResult('此项用于 EPUB，原书保留');
        return;
      }
      switch (task) {
        case LocalMaintenanceTask.layout:
          if (source['richText'] == 2) {
            result = const LocalMaintenanceResult('已使用新版排版');
            break;
          }
          final next = await compute(_upgradeStoredEpub, (
            root: directory.path,
            id: id,
            options: importOptionsFor(id),
          ));
          _sources[id] = next;
          result = const LocalMaintenanceResult(
            '排版已升级，目录与旧定位保留',
            changed: true,
          );
        case LocalMaintenanceTask.covers:
          final cover = await _withOriginalInput(
            id,
            (path) => compute(_rebuildStoredCover, (
              root: directory.path,
              id: id,
              original: path,
            )),
          );
          if (cover == null) {
            result = const LocalMaintenanceResult('原书未提供封面');
            break;
          }
          _books[id] = Novel.fromSnapshot({
            ...before.toSnapshot(),
            'coverUrl': cover,
          }).withChapters(before.chapters);
          LocalBookMedia.evict(id);
          _coveredBooks.remove(id);
          result = LocalMaintenanceResult(
            _coverOverrides.containsKey(id) ? '原书封面已重建，自选封面仍保留' : '原书封面已重建',
            changed: true,
          );
        case LocalMaintenanceTask.storage:
          final bytes = await compute(_compactStoredEpub, (
            root: directory.path,
            id: id,
            options: importOptionsFor(id),
          ));
          result = LocalMaintenanceResult(
            bytes > 0 ? '已整理重复资源' : '无需清理',
            changed: bytes > 0,
            freedBytes: bytes,
          );
        case LocalMaintenanceTask.directory:
          // 已在 EPUB 分支之前处理（TXT / 关联原文件）。
          result = const LocalMaintenanceResult('目录已处理');
      }
      // Layout and compaction keep chapter identities unchanged. Only a cover
      // rebuild needs affected first-volume series refreshed, not all chapters
      // of every merged book for every task in a 700-book batch.
      if (task == LocalMaintenanceTask.covers && result.changed) {
        await _refreshSeries(coverOriginals: {id});
      }
      if (!_disposed) notifyListeners();
    });
    _writes = work;
    await work;
    return result;
  }
}

Future<int> _compactStoredText(({String root, int id}) job) async {
  final folder = '${job.root}/${job.id}';
  final raw = jsonDecode(await File('$folder/book.json').readAsString()) as Map;
  // Only known derived files are candidates. Neither original nor unknown
  // files, chapter IDs, series definitions or reading coordinates are changed.
  var freed = 0;
  for (final chapter in raw['chapters'] as List) {
    final id = chapter['id'];
    if (id is! int || id <= 0) throw const FormatException('本地目录有误，未整理正文');
    final file = File('$folder/c$id.txt');
    if (!await localTextExists(file)) {
      throw const FormatException('本地正文不完整，请先恢复原书');
    }
    freed += await compactLocalText(file);
  }
  final decoded = File('$folder/decoded.txt');
  if (await decoded.exists()) {
    final original = File('$folder/original');
    if (await original.exists() &&
        await original.length() == await decoded.length() &&
        await sameLocalTextBytes(original.openRead(), decoded.openRead())) {
      final size = await decoded.length();
      await decoded.delete();
      freed += size;
    } else {
      freed += await compactLocalText(decoded);
    }
  }
  return freed;
}
