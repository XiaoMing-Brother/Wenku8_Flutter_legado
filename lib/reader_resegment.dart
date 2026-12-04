import 'dart:math' as math;

/// Legado `ContentHelp.reSegment` 的 Dart 移植：正文自动重新分段。
///
/// 书源常把一段话按固定宽度或逐句换行，直接按行分段会得到一堆只有
/// 半句话的「段落」。这里按 Legado 的规则把被截断的行按句末标点黏回，
/// 并把成对引号的对话拆成独立段落。
///
/// 与 Legado 的差异：不使用 TextProjection（本项目按段落索引重建），
/// 随机强制断句使用固定种子，保证同一章重复分页结果一致。
class ChapterResegmenter {
  const ChapterResegmenter._();

  static const _sentencesEnd = '？。！?!~';
  static const _sentencesEndP = '.？。！?!~';
  static const _sentencesMid = '.，、,—…';
  static const _sentencesSay = '问说喊唱叫骂道着答';
  static const _quotationBefore = '，：,:';
  static const _quotation = '"“”';
  static const _quotationRight = '"”';
  static const _wordMaxLength = 16;
  static final _dialogParagraph = RegExp(r'^["“”][^"“”]+["“”]$');

  static final _imageTag = RegExp(r'<!--image-->[\s\S]*?<!--image-->');
  static final _reviewTag = RegExp(r'<!--fq-review:[^>]*-->');

  /// 把整章正文重新分段；输入输出都使用阅读器的「空行分段」约定。
  static String resegment(
    String content,
    String chapterName, {
    int seed = 0,
  }) {
    if (content.trim().isEmpty) return content;
    final protected = _protect(content);
    final flat = protected.text.replaceAll(RegExp(r'\n+'), '\n');
    final result = _reSegment(flat, chapterName, math.Random(seed));
    final restored = _restore(result, protected.tags);
    return restored.replaceAll(RegExp(r'\n+'), '\n\n');
  }

  // ---- 标记保护 -----------------------------------------------------------

  static ({String text, List<String> tags}) _protect(String content) {
    final tags = <String>[];
    String protect(String value) {
      if (tags.length >= 0x1900) return value;
      final marker = String.fromCharCode(0xE000 + tags.length);
      tags.add(value);
      return marker;
    }

    var text = content.replaceAllMapped(_imageTag, (m) => protect(m[0]!));
    text = text.replaceAllMapped(_reviewTag, (m) => protect(m[0]!));
    return (text: text, tags: tags);
  }

  static String _restore(String text, List<String> tags) {
    if (tags.isEmpty) return text;
    final buffer = StringBuffer();
    for (final unit in text.codeUnits) {
      final index = unit - 0xE000;
      if (index >= 0 && index < tags.length) {
        buffer.write(tags[index]);
      } else {
        buffer.writeCharCode(unit);
      }
    }
    return buffer.toString();
  }

  // ---- 主流程 -------------------------------------------------------------

  static String _reSegment(
    String content,
    String chapterName,
    math.Random random,
  ) {
    final dict = _makeDict(content);
    final prepared = content
        .replaceAll('&quot;', '“')
        .replaceAll(RegExp(r'''[:：]['"‘”“]+'''), '：“')
        .replaceAll(RegExp(r'''["”“]+\s*["”“][\s"”“]*'''), '”\n“');

    var parts = prepared.split(RegExp(r'\n\s*'));

    // 先把错误截断的行黏回去：上一行不是句末标点时，与下一行合并。
    final buffer = <int>[];
    buffer.addAll('  '.codeUnits);
    final dropTitle = chapterName.trim() == parts[0].trim();
    if (!dropTitle) {
      buffer.addAll(parts[0].replaceAll(RegExp(r'[\u3000\s]+'), '').codeUnits);
    }
    for (var i = 1; i < parts.length; i++) {
      // 行尾可能跟着图片/段评占位符，判断句末标点时要跳过它们，
      // 否则 `“xxx。”<气泡>` 这一段会和下一段粘在一起。
      var index = buffer.length - 1;
      while (index >= 0 && _isPlaceholder(buffer[index])) {
        index--;
      }
      final last = index >= 0 ? buffer[index] : null;
      var previous = index - 1;
      while (previous >= 0 && _isPlaceholder(buffer[previous])) {
        previous--;
      }
      final secondLast = previous >= 0 ? buffer[previous] : null;
      if ((last != null && _sentencesEnd.contains(String.fromCharCode(last))) ||
          (last != null &&
              _quotationRight.contains(String.fromCharCode(last)) &&
              secondLast != null &&
              _sentencesEnd.contains(String.fromCharCode(secondLast)))) {
        buffer.add(0x0A);
      }
      buffer.addAll(parts[i].replaceAll(RegExp(r'[\u3000\s]'), '').codeUnits);
    }

    final segmented = String.fromCharCodes(buffer)
        .replaceAll(RegExp(r'''["”“]+\s*["”“]+'''), '”\n“')
        .replaceAllMapped(
          RegExp(r'''["”“]+([？。！?!~])["”“]+'''),
          (m) => '”${m[1]}\n“',
        )
        .replaceAllMapped(
          RegExp(r'''["”“]+([？。！?!~])([^"”“])'''),
          (m) => '”${m[1]}\n${m[2]}',
        )
        .replaceAllMapped(
          RegExp(r'([问说喊唱叫骂道着答])[.。]'),
          (m) => '${m[1]}。\n',
        );

    parts = segmented.split('\n');
    final out = StringBuffer();
    for (final line in parts) {
      out.write('\n');
      out.write(_findNewLines(line, dict, random));
    }

    var result = _reduceLength(out.toString());
    result = result
        .replaceAll(RegExp(r'^\s+'), '')
        .replaceAll(RegExp(r'''\s*["”“]+\s*["”“][\s"”“]*'''), '”\n“')
        .replaceAll(RegExp(r'''[:：][”“"\s]+'''), '：“')
        .replaceAllMapped(
          RegExp(r'''\n["“”]([^\n"“”]+)([,:，：]["”“])([^\n"“”]+)'''),
          (m) => '\n${m[1]}：“${m[3]}',
        )
        .replaceAll(RegExp(r'\n(\s*)'), '\n');
    return result;
  }

  /// 强制切分：对话模式下过长、且没有提示语的段落按句末标点随机断开。
  static String _reduceLength(String str) {
    final paragraphs = str.split('\n');
    final length = paragraphs.length;
    final dialog = List<bool>.generate(
      length,
      (i) => _dialogParagraph.hasMatch(paragraphs[i]),
    );
    var dialogue = 0;
    for (var i = 0; i < length; i++) {
      if (dialog[i]) {
        if (dialogue < 0) {
          dialogue = 1;
        } else if (dialogue < 2) {
          dialogue++;
        }
      } else {
        if (dialogue > 1) {
          paragraphs[i] = _splitQuote(paragraphs[i]);
          dialogue--;
        } else if (dialogue > 0 && i < length - 2) {
          if (dialog[i + 1]) paragraphs[i] = _splitQuote(paragraphs[i]);
        }
      }
    }
    final buffer = StringBuffer();
    for (var i = 0; i < length; i++) {
      buffer.write('\n');
      buffer.write(paragraphs[i]);
    }
    return buffer.toString();
  }

  /// 对话模式里没有构成 `“xxx”` 的段落，在成对引号处补一个换行。
  static String _splitQuote(String str) {
    final length = str.length;
    if (length < 3) return str;
    if (_quotation.contains(str[0])) {
      final i = _seekIndex(str, _quotation, 1, length - 2, true) + 1;
      if (i > 1 && !_quotationBefore.contains(str[i - 1])) {
        return '${str.substring(0, i)}\n${str.substring(i)}';
      }
    } else if (_quotation.contains(str[length - 1])) {
      final i = length - 1 - _seekIndex(str, _quotation, 1, length - 2, false);
      if (i > 1 && !_quotationBefore.contains(str[i - 1])) {
        return '${str.substring(0, i)}\n${str.substring(i)}';
      }
    }
    return str;
  }

  static List<int> _forceSplit(
    String str,
    int offset,
    int min,
    int gain,
    int trigger,
    math.Random random,
  ) {
    final result = <int>[];
    final end = _seekIndexes(str, _sentencesEndP, 0, str.length - 2, true);
    final mid = _seekIndexes(str, _sentencesMid, 0, str.length - 2, true);
    if (end.length < trigger && mid.length < trigger * 3) return result;
    var j = 0;
    var i = min;
    while (i < end.length) {
      var k = 0;
      while (j < mid.length) {
        if (mid[j] < end[i]) k++;
        j++;
      }
      if (random.nextDouble() * gain < 0.8 + k / 2.5) {
        result.add(end[i] + offset);
        i = math.max(i + min, i);
      }
      i++;
    }
    return result;
  }

  /// 按引号配对与句末标点，给一行文字算出需要插入换行的位置。
  static String _findNewLines(
    String str,
    List<String> dict,
    math.Random random,
  ) {
    final chars = str.codeUnits.toList();
    final quotationPositions = <int>[];
    var insN = <int>[];
    final mod = List<int>.filled(str.length, 0);
    var waitClose = false;
    for (var i = 0; i < str.length; i++) {
      final ch = str[i];
      if (!_quotation.contains(ch)) continue;
      final size = quotationPositions.length;
      if (size > 0 && i - quotationPositions[size - 1] == 2) {
        var remove = false;
        if (waitClose) {
          if (',，、/'.contains(str[i - 1])) remove = true;
        } else if (',，、/和与或'.contains(str[i - 1])) {
          remove = true;
        }
        if (remove) {
          // “锅”、“碗” 这类并列引号按一对处理，避免误断句。
          chars[i] = 0x201C;
          chars[i - 2] = 0x201D;
          quotationPositions.removeAt(size - 1);
          mod[size - 1] = 1;
          mod[size] = -1;
          continue;
        }
      }
      quotationPositions.add(i);

      if (i > 1) {
        final before1 = str[i - 1];
        var before2 = '';
        if (_quotationBefore.contains(before1)) {
          if (quotationPositions.length > 1) {
            final lastQuote = quotationPositions[quotationPositions.length - 2];
            var p = 0;
            if (before1 == ',' || before1 == '，') {
              if (quotationPositions.length > 2) {
                p = quotationPositions[quotationPositions.length - 3];
                if (p > 0) before2 = str[p - 1];
              }
            }
            if (before2.isNotEmpty && _sentencesEndP.contains(before2)) {
              insN.add(p - 1);
            } else if (before2 != '的') {
              final lastEnd = _seekLast(str, _sentencesEnd, i, lastQuote);
              insN.add(lastEnd > 0 ? lastEnd : lastQuote);
            }
          }
          waitClose = true;
          mod[size] = 1;
          if (size > 0) {
            mod[size - 1] = -1;
            if (size > 1) mod[size - 2] = 1;
          }
        } else if (waitClose) {
          waitClose = false;
          insN.add(i);
        }
      }
    }

    final size = quotationPositions.length;
    var opend = false;
    if (size > 0) {
      for (var i = 0; i < size; i++) {
        if (mod[i] > 0) {
          opend = true;
        } else if (mod[i] < 0) {
          if (!opend && i > 0) mod[i] = 3;
          opend = false;
        } else {
          opend = !opend;
          mod[i] = opend ? 2 : -2;
        }
      }
      // 断尾必须封闭引号。
      if (opend) {
        if (quotationPositions[size - 1] - chars.length > -3) {
          if (size > 1) mod[size - 2] = 4;
          mod[size - 1] = -4;
        } else if (chars.length >= 2 &&
            !_sentencesSay.contains(String.fromCharCode(chars[chars.length - 2]))) {
          chars.add(0x201D);
        }
      }

      var previousMod = -1;
      var i = 0;
      if (quotationPositions[0] - 1 < 0) {
        i = 1;
        previousMod = 0;
      }
      while (i < size) {
        final j = quotationPositions[i] - 1;
        final currentMod = mod[i];
        if (previousMod < 0 && currentMod > 0 && j >= 0 && j < chars.length) {
          if (_sentencesEnd.contains(String.fromCharCode(chars[j]))) {
            insN.add(j);
          }
        }
        previousMod = currentMod;
        i++;
      }
    }

    // 用「引号里出现两次以上的词」做校验，避免把词条拆开。
    final filtered = <int>[];
    for (final position in insN) {
      if (position < 0 || position >= chars.length) continue;
      if ('"\'”“'.contains(String.fromCharCode(chars[position]))) {
        final start = _seekLast(str, '"\'”“', position - 1, position - _wordMaxLength);
        if (start > 0) {
          final word = str.substring(start + 1, position);
          if (dict.contains(word)) continue;
          if ('的地得'.contains(str[start])) continue;
        }
      }
      filtered.add(position);
    }
    insN = filtered.toSet().toList()..sort();

    // 按引号内/外切换随机断句的强度。
    {
      var j = 0;
      var progress = 0;
      var nextLine = -1;
      if (insN.isNotEmpty) nextLine = insN[j];
      var gain = 3;
      var min = 0;
      var trigger = 2;
      for (final quote in quotationPositions) {
        if (quote > 0) {
          gain = 4;
          min = 2;
          trigger = 4;
        } else {
          gain = 3;
          min = 0;
          trigger = 2;
        }
        while (j < insN.length) {
          if (nextLine >= quote) break;
          nextLine = insN[j];
          if (progress < nextLine) {
            insN.addAll(
              _forceSplit(
                String.fromCharCodes(chars.sublist(progress, nextLine)),
                progress,
                min,
                gain,
                trigger,
                random,
              ),
            );
            progress = nextLine + 1;
          }
          j++;
        }
        if (progress < quote) {
          insN.addAll(
            _forceSplit(
              String.fromCharCodes(chars.sublist(progress, quote + 1)),
              progress,
              min,
              gain,
              trigger,
              random,
            ),
          );
          progress = quote + 1;
        }
      }
      while (j < insN.length) {
        nextLine = insN[j];
        if (progress < nextLine) {
          insN.addAll(
            _forceSplit(
              String.fromCharCodes(chars.sublist(progress, nextLine)),
              progress,
              min,
              gain,
              trigger,
              random,
            ),
          );
          progress = nextLine + 1;
        }
        j++;
      }
      if (progress < chars.length) {
        insN.addAll(
          _forceSplit(
            String.fromCharCodes(chars.sublist(progress)),
            progress,
            min,
            gain,
            trigger,
            random,
          ),
        );
      }
    }

    // 依据配对状态修正引号方向，并记录需要补引号的位置。
    final insQuote = List<bool>.filled(size, false);
    opend = false;
    for (var i = 0; i < size; i++) {
      final p = quotationPositions[i];
      if (mod[i] > 0) {
        chars[p] = 0x201C;
        if (opend) insQuote[i] = true;
        opend = true;
      } else if (mod[i] < 0) {
        chars[p] = 0x201D;
        opend = false;
      } else {
        opend = !opend;
        chars[p] = opend ? 0x201C : 0x201D;
      }
    }
    insN = insN.toSet().toList()..sort();

    // 拼接结果：按位置插入换行与引号。
    final out = <int>[];
    var j = 0;
    var progress = 0;
    var nextLine = insN.isEmpty ? -1 : insN[0];
    for (var i = 0; i < quotationPositions.length; i++) {
      final quote = quotationPositions[i];
      while (j < insN.length) {
        if (nextLine >= quote) break;
        nextLine = insN[j];
        out.addAll(chars.sublist(progress, nextLine + 1));
        out.add(0x0A);
        progress = nextLine + 1;
        j++;
      }
      if (progress < quote) {
        out.addAll(chars.sublist(progress, quote + 1));
        progress = quote + 1;
      }
      if (insQuote[i] && out.length > 2) {
        if (out.last == 0x0A) {
          out.add(0x201C);
        } else {
          out.insertAll(out.length - 1, '”\n'.codeUnits);
        }
      }
    }
    while (j < insN.length) {
      nextLine = insN[j];
      if (progress <= nextLine && nextLine < chars.length) {
        out.addAll(chars.sublist(progress, nextLine + 1));
        out.add(0x0A);
        progress = nextLine + 1;
      }
      j++;
    }
    if (progress < chars.length) {
      out.addAll(chars.sublist(progress));
    }
    return String.fromCharCodes(out);
  }

  /// 引号内且出现两次以上的词条，用来阻止在词中间断句。
  static List<String> _makeDict(String str) {
    final cache = <String>[];
    final dict = <String>[];
    for (var i = 0; i < str.length; i++) {
      if (!'"\'”“'.contains(str[i])) continue;
      for (var length = 1; length <= _wordMaxLength; length++) {
        final end = i + 1 + length;
        if (end >= str.length) break;
        if (!'"\'”“'.contains(str[end])) continue;
        final word = str.substring(i + 1, end);
        if (word.contains('\n') || word.codeUnits.any(_isPunctuation)) break;
        if (cache.contains(word)) {
          if (!dict.contains(word)) dict.add(word);
        } else {
          cache.add(word);
        }
        break;
      }
    }
    return dict;
  }

  static bool _isPunctuation(int code) =>
      (code >= 0x21 && code <= 0x2F) ||
      (code >= 0x3A && code <= 0x40) ||
      (code >= 0x5B && code <= 0x60) ||
      (code >= 0x7B && code <= 0x7E) ||
      (code >= 0xA1 && code <= 0xBF) ||
      (code >= 0x2000 && code <= 0x206F) ||
      (code >= 0x3000 && code <= 0x303F) ||
      (code >= 0xFE30 && code <= 0xFE6F) ||
      (code >= 0xFF00 && code <= 0xFF65);

  /// 图片/段评占位符（私有区字符），不参与分段判断。
  static bool _isPlaceholder(int code) => code >= 0xE000 && code <= 0xF8FF;

  static List<int> _seekIndexes(
    String str,
    String key,
    int from,
    int to,
    bool inOrder,
  ) {
    final list = <int>[];
    if (str.length - from < 1) return list;
    var i = from > 0 ? from : 0;
    var t = str.length;
    if (to > 0) t = math.min(t, to);
    while (i < t) {
      final ch = inOrder ? str[i] : str[str.length - i - 1];
      if (key.contains(ch)) {
        if (list.isNotEmpty && i - list.last == 1) {
          list[list.length - 1] = i;
        } else {
          list.add(i);
        }
      }
      i++;
    }
    return list;
  }

  static int _seekLast(String str, String key, int from, int to) {
    if (str.length - from < 1) return -1;
    var i = str.length - 1;
    if (from < i && i > 0) i = from;
    final t = to > 0 ? to : 0;
    while (i > t) {
      if (key.contains(str[i])) return i;
      i--;
    }
    return -1;
  }

  static int _seekIndex(
    String str,
    String key,
    int from,
    int to,
    bool inOrder,
  ) {
    if (str.length - from < 1) return -1;
    var i = from > 0 ? from : 0;
    var t = str.length;
    if (to > 0) t = math.min(t, to);
    while (i < t) {
      final ch = inOrder ? str[i] : str[str.length - i - 1];
      if (key.contains(ch)) return i;
      i++;
    }
    return -1;
  }
}
