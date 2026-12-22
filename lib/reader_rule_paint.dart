import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'reader_extras.dart';

const _maxRuleImageBytes = 8 * 1024 * 1024;
const _maxRuleImageSide = 1024;
const _maxNinePatchSide = 2048;
const _svgBaseWidth = 100.0;
const _svgBaseline = 50.0;

bool _isRawNinePatch(String? source) {
  if (source == null) return false;
  var path = source;
  final query = path.indexOf('?');
  if (query >= 0) path = path.substring(0, query);
  final hash = path.indexOf('#');
  if (hash >= 0) path = path.substring(0, hash);
  return path.toLowerCase().endsWith('.9.png');
}

/// Legado 的 `.9.png` 自动切线：取顶部一行、左侧一列第一段连续的黑色引导线。
({double left, double right, double top, double bottom})? _ninePatchFractions(
  ByteData rgba,
  int width,
  int height,
) {
  if (width < 3 || height < 3) return null;
  bool marked(int x, int y) {
    final offset = (y * width + x) * 4;
    return rgba.getUint8(offset + 3) > 0 &&
        rgba.getUint8(offset) < 32 &&
        rgba.getUint8(offset + 1) < 32 &&
        rgba.getUint8(offset + 2) < 32;
  }

  int? firstX, lastX;
  for (var x = 1; x < width - 1; x++) {
    if (marked(x, 0)) {
      firstX ??= x;
      lastX = x;
    } else if (firstX != null) {
      break;
    }
  }
  int? firstY, lastY;
  for (var y = 1; y < height - 1; y++) {
    if (marked(0, y)) {
      firstY ??= y;
      lastY = y;
    } else if (firstY != null) {
      break;
    }
  }
  if (firstX == null || firstY == null) return null;
  final contentWidth = (width - 2).toDouble();
  final contentHeight = (height - 2).toDouble();
  return (
    left: (firstX - 1) / contentWidth,
    right: (width - 2 - lastX!) / contentWidth,
    top: (firstY - 1) / contentHeight,
    bottom: (height - 2 - lastY!) / contentHeight,
  );
}

/// 高亮规则背景图共用的有界解码缓存。只读取应用可访问的本地文件或
/// data URI，避免导入的规则顺带触发网络请求。
class ReaderRuleImageCache extends ChangeNotifier {
  ReaderRuleImageCache._();
  static final instance = ReaderRuleImageCache._();
  static const _capacity = 16;
  final _images = <String, ui.Image>{};
  final _nineSlices =
      <String, ({double left, double right, double top, double bottom})>{};
  final _loading = <String>{};
  final _failed = <String>{};
  int revision = 0;

  ui.Image? image(String? source) {
    if (source == null) return null;
    final value = _images.remove(source);
    if (value != null) _images[source] = value;
    return value;
  }

  ({double left, double right, double top, double bottom})? nineSlice(
    String? source,
  ) => source == null ? null : _nineSlices[source];

  void request(String? source) {
    final value = source?.trim();
    if (value == null ||
        value.isEmpty ||
        _images.containsKey(value) ||
        _loading.contains(value) ||
        _failed.contains(value)) {
      return;
    }
    _loading.add(value);
    _load(value);
  }

  Future<void> _load(String source) async {
    try {
      final bytes = await _read(source);
      if (bytes == null || bytes.isEmpty || bytes.length > _maxRuleImageBytes) {
        throw const FormatException();
      }
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        final longest = math.max(descriptor.width, descriptor.height);
        // 引导边只有一像素，`.9.png` 在尺寸允许时按原尺寸解码，否则切线会被吃掉。
        final rawNinePatch =
            _isRawNinePatch(source) && longest <= _maxNinePatchSide;
        final scale = !rawNinePatch && longest > _maxRuleImageSide
            ? _maxRuleImageSide / longest
            : 1.0;
        final codec = rawNinePatch
            ? await descriptor.instantiateCodec()
            : await descriptor.instantiateCodec(
                targetWidth: math.max(1, (descriptor.width * scale).round()),
                targetHeight: math.max(1, (descriptor.height * scale).round()),
              );
        try {
          final frame = await codec.getNextFrame();
          // 超出上限只从缓存里移除引用，等最后一次绘制结束后由引擎回收，
          // 不在可能仍在绘制时主动 dispose。
          while (_images.length >= _capacity) {
            _images.remove(_images.keys.first);
          }
          _images[source] = frame.image;
          if (rawNinePatch) {
            final rgba = await frame.image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            if (rgba != null) {
              final fractions = _ninePatchFractions(
                rgba,
                frame.image.width,
                frame.image.height,
              );
              if (fractions != null) _nineSlices[source] = fractions;
            }
          }
        } finally {
          codec.dispose();
        }
      } finally {
        descriptor.dispose();
        buffer.dispose();
      }
    } catch (_) {
      _failed.add(source);
    } finally {
      _loading.remove(source);
    }
    revision++;
    notifyListeners();
  }

  Future<Uint8List?> _read(String source) async {
    if (source.startsWith('data:')) {
      final comma = source.indexOf(',');
      if (comma < 0 ||
          !source.substring(0, comma).toLowerCase().contains(';base64')) {
        return null;
      }
      return base64Decode(source.substring(comma + 1));
    }
    File? file;
    if (source.startsWith('file:')) {
      final uri = Uri.tryParse(source);
      if (uri != null && uri.scheme == 'file') file = File(uri.toFilePath());
    } else {
      file = File(source);
    }
    if (file == null || !await file.exists()) return null;
    if (await file.length() > _maxRuleImageBytes) return null;
    return file.readAsBytes();
  }
}

class ReaderRuleFontCache extends ChangeNotifier {
  ReaderRuleFontCache._();
  static final instance = ReaderRuleFontCache._();
  final _families = <String, String>{};
  final _loads = <String, Future<void>>{};
  final _failed = <String>{};
  int revision = 0;

  String? family(String? source) => source == null ? null : _families[source];

  Future<void> ensure(Iterable<ReaderHighlightRule> rules) async {
    await Future.wait([
      for (final rule in rules)
        if (rule.fontPath case final path? when path.trim().isNotEmpty)
          ensurePath(path),
    ]);
  }

  Future<void> ensurePath(String source) =>
      _loads[source] ??= _load(source);

  Future<void> _load(String source) async {
    if (_failed.contains(source)) return;
    try {
      final bytes = await _readRuleBytes(source, 32 * 1024 * 1024);
      if (bytes == null || bytes.isEmpty) throw const FormatException();
      final family =
          'WenkuRuleFont_${sha1.convert(utf8.encode(source)).toString().substring(0, 16)}';
      final loader = FontLoader(family)
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
      _families[source] = family;
    } catch (_) {
      _failed.add(source);
    }
    revision++;
    notifyListeners();
  }
}

Future<Uint8List?> _readRuleBytes(String source, int maxBytes) async {
  if (source.startsWith('data:')) {
    final comma = source.indexOf(',');
    if (comma < 0 ||
        !source.substring(0, comma).toLowerCase().contains(';base64')) {
      return null;
    }
    final bytes = base64Decode(source.substring(comma + 1));
    return bytes.length > maxBytes ? null : bytes;
  }
  File? file;
  if (source.startsWith('file:')) {
    final uri = Uri.tryParse(source);
    if (uri != null && uri.scheme == 'file') file = File(uri.toFilePath());
  } else {
    file = File(source);
  }
  if (file == null || !await file.exists()) return null;
  if (await file.length() > maxBytes) return null;
  return file.readAsBytes();
}

bool readerRuleUsesPaintedBackground(ReaderHighlightRule rule) =>
    rule.paintsBackground;

/// 规则文字样式。需要自定义绘制的底色、边框和线条从 TextStyle 中移除，
/// 防止文字自带的矩形底色盖住圆角边框或背景图。
TextStyle readerRuleRenderStyle(
  ReaderHighlightRule rule,
  bool night, {
  double? baseFontSize,
  double? baseLineHeight,
  bool paintAdvanced = true,
}) {
  final style = rule.styleFor(night, baseFontSize: baseFontSize);
  double? height;
  if (baseFontSize != null &&
      baseLineHeight != null &&
      (rule.lineSpacingTop != 0 || rule.lineSpacingBottom != 0)) {
    final fontSize = math.max(
      1.0,
      baseFontSize + rule.fontSizeOffset.toDouble(),
    );
    height =
        (baseFontSize * baseLineHeight +
            rule.lineSpacingTop +
            rule.lineSpacingBottom) /
        fontSize;
  }
  final removeBackground = paintAdvanced && rule.paintsBackground;
  final removeLine = paintAdvanced && rule.paintsUnderline;
  return TextStyle(
    color: style.color,
    fontSize: style.fontSize,
    fontWeight: style.fontWeight,
    fontStyle: style.fontStyle,
    fontFamily: ReaderRuleFontCache.instance.family(rule.fontPath),
    backgroundColor: removeBackground ? null : style.backgroundColor,
    decoration: removeLine ? null : style.decoration,
    decorationColor: removeLine ? null : style.decorationColor,
    decorationThickness: removeLine ? null : style.decorationThickness,
    decorationStyle: removeLine ? null : style.decorationStyle,
    height: height,
  );
}

class ReaderRulePaintRange {
  const ReaderRulePaintRange(
    this.start,
    this.end,
    this.rule, {
    this.paintUnderline = true,
  });
  final int start, end;
  final ReaderHighlightRule rule;
  /// 用户已经在同一段划了线时，自动下划线让位，底色和边框照常。
  final bool paintUnderline;
}

/// 直接读取正文 RenderParagraph 已经排好的选区盒子，在底层画底色、背景图
/// 和边框，在文字上方画带偏移的下划线。和正文共用同一份排版，行内图、
/// 尾部挂件和右对齐都不会出现两套位置。
class ReaderRuleDecoration extends SingleChildRenderObjectWidget {
  const ReaderRuleDecoration({
    super.key,
    required this.style,
    this.prefixLength = 0,
    required this.ranges,
    required this.night,
    required super.child,
  });
  final TextStyle style;
  final int prefixLength;
  final List<ReaderRulePaintRange> ranges;
  final bool night;

  @override
  RenderReaderRuleDecoration createRenderObject(BuildContext context) =>
      RenderReaderRuleDecoration(
        prefixLength: prefixLength,
        ranges: ranges,
        night: night,
        fallbackColor: style.color ?? Colors.white,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderReaderRuleDecoration renderObject,
  ) => renderObject.update(
    prefixLength: prefixLength,
    ranges: ranges,
    night: night,
    fallbackColor: style.color ?? Colors.white,
  );
}

class RenderReaderRuleDecoration extends RenderProxyBox {
  RenderReaderRuleDecoration({
    required this.prefixLength,
    required this.ranges,
    required this.night,
    required this.fallbackColor,
  }) {
    _cache.addListener(_onCache);
    _request();
  }
  final ReaderRuleImageCache _cache = ReaderRuleImageCache.instance;
  int _revision = 0;
  int prefixLength;
  List<ReaderRulePaintRange> ranges;
  bool night;
  Color fallbackColor;

  @override
  Rect get paintBounds => super.paintBounds.inflate(32);

  void _request() {
    for (final range in ranges) {
      _cache.request(range.rule.bgImage);
    }
  }

  void _onCache() {
    if (_cache.revision == _revision) return;
    _revision = _cache.revision;
    markNeedsPaint();
  }

  void update({
    required int prefixLength,
    required List<ReaderRulePaintRange> ranges,
    required bool night,
    required Color fallbackColor,
  }) {
    final changed =
        prefixLength != this.prefixLength ||
        ranges != this.ranges ||
        night != this.night ||
        fallbackColor != this.fallbackColor;
    this.prefixLength = prefixLength;
    this.ranges = ranges;
    this.night = night;
    this.fallbackColor = fallbackColor;
    _request();
    if (changed) markNeedsPaint();
  }

  @override
  void dispose() {
    _cache.removeListener(_onCache);
    super.dispose();
  }

  RenderParagraph? get _paragraph {
    RenderParagraph? found;
    void visit(RenderObject object) {
      if (found != null) return;
      if (object is RenderParagraph) {
        found = object;
        return;
      }
      object.visitChildren(visit);
    }

    visit(this);
    return found;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final paragraph = _paragraph;
    if (paragraph == null || ranges.isEmpty || !paragraph.hasSize) {
      super.paint(context, offset);
      return;
    }
    final length = paragraph.text.toPlainText().length;
    final transform = paragraph.getTransformTo(this);
    final boxes = <(ReaderRulePaintRange, List<Rect>)>[];
    for (final range in ranges) {
      final start = (range.start + prefixLength).clamp(0, length);
      final end = (range.end + prefixLength).clamp(start, length);
      if (end <= start) continue;
      final rects = paragraph
          .getBoxesForSelection(
            TextSelection(baseOffset: start, extentOffset: end),
            boxHeightStyle: ui.BoxHeightStyle.max,
            boxWidthStyle: ui.BoxWidthStyle.tight,
          )
          .map(
            (box) => MatrixUtils.transformRect(
              transform,
              Rect.fromLTRB(box.left, box.top, box.right, box.bottom),
            ),
          )
          .where((box) => box.width > 0 && box.height > 0)
          .toList();
      if (rects.isEmpty) continue;
      final lineHeight = rects.fold<double>(
        0,
        (height, rect) => math.max(height, rect.height),
      );
      boxes.add((
        range,
        _mergeLineBoxes(rects, lineHeight),
      ));
    }
    for (final (range, rects) in boxes) {
      paintReaderRuleBackgrounds(
        context.canvas,
        [for (final rect in rects) rect.shift(offset)],
        range.rule,
        night: night,
        image: _cache.image(range.rule.bgImage),
      );
    }
    super.paint(context, offset);
    for (final (range, rects) in boxes) {
      if (!range.paintUnderline) continue;
      paintReaderRuleUnderlines(
        context.canvas,
        [for (final rect in rects) rect.shift(offset)],
        range.rule,
        night: night,
        fallback: fallbackColor,
      );
    }
  }
}

List<Rect> _mergeLineBoxes(List<Rect> source, double lineHeight) {
  if (source.length < 2) return source;
  final sorted = [...source]..sort((a, b) {
    final vertical = a.top.compareTo(b.top);
    return vertical != 0 ? vertical : a.left.compareTo(b.left);
  });
  final result = <Rect>[];
  for (final rect in sorted) {
    var merged = false;
    for (var index = result.length - 1; index >= 0; index--) {
      final previous = result[index];
      final overlap =
          math.min(previous.bottom, rect.bottom) -
          math.max(previous.top, rect.top);
      if (overlap <= math.min(previous.height, rect.height) * .5) continue;
      final gap = math.max(
        rect.left - previous.right,
        previous.left - rect.right,
      );
      if (gap > math.max(2.0, lineHeight * .45)) continue;
      result[index] = previous.expandToInclude(rect);
      merged = true;
      break;
    }
    if (!merged) result.add(rect);
  }
  return result;
}

Color? _ruleFill(ReaderHighlightRule rule, bool night) =>
    rule.styleFor(night).backgroundColor;

void paintReaderRuleBackgrounds(
  Canvas canvas,
  List<Rect> boxes,
  ReaderHighlightRule rule, {
  required bool night,
  ui.Image? image,
  bool vertical = false,
}) {
  if (boxes.isEmpty) return;
  final fill = _ruleFill(rule, night);
  final border = rule.resolvedBorder(night);
  if (fill == null && border == null && image == null) return;
  for (final box in boxes) {
    final radius = Radius.circular(
      rule.borderRadius.clamp(0, math.min(box.width, box.height) / 2),
    );
    final shape = RRect.fromRectAndRadius(box, radius);
    if (image != null) {
      if (rule.bgImageFit == 3) {
        // 九宫格会按 Legado 的口径向行盒外外扩，不裁剪到行盒本身。
        _paintRuleImage(canvas, box, image, rule, vertical: vertical);
      } else {
        canvas.save();
        canvas.clipRRect(shape);
        _paintRuleImage(canvas, box, image, rule);
        canvas.restore();
      }
    } else if (border != null && fill != null) {
      canvas.save();
      canvas.clipRRect(shape);
      canvas.drawRRect(shape, Paint()..color = fill);
      canvas.restore();
    }
    if (border != null && rule.borderWidth > 0) {
      canvas.drawRRect(
        shape,
        Paint()
          ..color = Color(border)
          ..style = PaintingStyle.stroke
          ..strokeWidth = rule.borderWidth.clamp(.1, 20),
      );
    }
  }
}

void paintReaderRuleUnderlines(
  Canvas canvas,
  List<Rect> boxes,
  ReaderHighlightRule rule, {
  required bool night,
  required Color fallback,
  bool vertical = false,
}) {
  if (boxes.isEmpty || !rule.paintsUnderline) return;
  final color = Color(rule.resolvedLine(night) ?? fallback.toARGB32());
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = rule.width.clamp(.1, 10)
    ..strokeCap = StrokeCap.butt;
  for (final box in boxes) {
    if (vertical) {
      final x =
          box.left + 1 - (rule.underlineOffset - 2).clamp(-2, 20);
      _paintVerticalUnderline(
        canvas,
        Rect.fromLTWH(x, box.top, box.height, 0),
        rule,
        paint,
      );
    } else {
      _paintHorizontalUnderline(canvas, box, rule, paint);
    }
  }
}

void _paintHorizontalUnderline(
  Canvas canvas,
  Rect box,
  ReaderHighlightRule rule,
  Paint paint,
) {
  final start = box.left;
  final end = box.right;
  final y = box.bottom + rule.underlineOffset;
  switch (rule.line) {
    case 1:
      canvas.drawLine(Offset(start, y), Offset(end, y), paint);
    case 2:
      final dash = math.max(2.0, rule.width * 4);
      final gap = math.max(2.0, rule.width * 3);
      for (var x = start; x < end; x += dash + gap) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + dash, end), y),
          paint,
        );
      }
    case 3:
      final wave = math.max(6.0, paint.strokeWidth * 8);
      final path = Path()..moveTo(start, y);
      var x = start;
      while (x < end) {
        final next = math.min(x + wave, end);
        path.quadraticBezierTo((x + next) / 2, y - wave * .22, next, y);
        x = next;
        if (x < end) {
          final down = math.min(x + wave, end);
          path.quadraticBezierTo((x + down) / 2, y + wave * .22, down, y);
          x = down;
        }
      }
      canvas.drawPath(path, paint);
    case 4:
      canvas.drawLine(Offset(start, y), Offset(end, y), paint);
      final second = y + 3 + paint.strokeWidth;
      canvas.drawLine(Offset(start, second), Offset(end, second), paint);
    case 5:
      final path = _ReaderSvgPath.parse(rule.underlineSvgPath ?? '');
      if (path != null && end > start) {
        canvas.save();
        canvas.translate(start, y - _svgBaseline);
        canvas.scale((end - start) / _svgBaseWidth, 1);
        canvas.drawPath(path, paint);
        canvas.restore();
      }
  }
}

void _paintVerticalUnderline(
  Canvas canvas,
  Rect box,
  ReaderHighlightRule rule,
  Paint paint,
) {
  final x = box.left;
  final start = box.top;
  final end = box.top + box.width;
  switch (rule.line) {
    case 1:
      canvas.drawLine(Offset(x, start), Offset(x, end), paint);
    case 2:
      final dash = math.max(2.0, rule.width * 4);
      final gap = math.max(2.0, rule.width * 3);
      for (var y = start; y < end; y += dash + gap) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x, math.min(y + dash, end)),
          paint,
        );
      }
    case 3:
      final wave = math.max(6.0, paint.strokeWidth * 8);
      final path = Path()..moveTo(x, start);
      var y = start;
      while (y < end) {
        final next = math.min(y + wave, end);
        path.quadraticBezierTo(x - wave * .22, (y + next) / 2, x, next);
        y = next;
        if (y < end) {
          final down = math.min(y + wave, end);
          path.quadraticBezierTo(x + wave * .22, (y + down) / 2, x, down);
          y = down;
        }
      }
      canvas.drawPath(path, paint);
    case 4:
      canvas.drawLine(Offset(x, start), Offset(x, end), paint);
      final second = x - 3 - paint.strokeWidth;
      canvas.drawLine(Offset(second, start), Offset(second, end), paint);
    case 5:
      final path = _ReaderSvgPath.parse(rule.underlineSvgPath ?? '');
      if (path != null && end > start) {
        canvas.save();
        canvas.translate(x + _svgBaseline, start);
        canvas.rotate(math.pi / 2);
        canvas.scale((end - start) / _svgBaseWidth, 1);
        canvas.drawPath(path, paint);
        canvas.restore();
      }
  }
}

void _paintRuleImage(
  Canvas canvas,
  Rect box,
  ui.Image image,
  ReaderHighlightRule rule, {
  bool vertical = false,
}) {
  final paint = Paint()..filterQuality = FilterQuality.medium;
  final source = Rect.fromLTWH(
    0,
    0,
    image.width.toDouble(),
    image.height.toDouble(),
  );
  final scale = rule.bgImageScale.clamp(.1, 5).toDouble();
  switch (rule.bgImageFit) {
    case 0:
      canvas.save();
      canvas.translate(box.left, box.top);
      canvas.clipRect(Rect.fromLTWH(0, 0, box.width, box.height));
      canvas.scale(scale);
      paint.shader = ImageShader(
        image,
        TileMode.repeated,
        TileMode.repeated,
        Float64List.fromList(const [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
      );
      canvas.drawRect(
        Rect.fromLTWH(0, 0, box.width / scale, box.height / scale),
        paint,
      );
      canvas.restore();
    case 1:
      canvas.drawImageRect(
        image,
        source,
        Rect.fromCenter(
          center: box.center,
          width: box.width * scale,
          height: box.height * scale,
        ),
        paint,
      );
    case 2:
      final fit = math.max(
            box.width / image.width,
            box.height / image.height,
          ) *
          scale;
      final width = image.width * fit;
      final height = image.height * fit;
      canvas.drawImageRect(
        image,
        source,
        Rect.fromCenter(
          center: box.center,
          width: width,
          height: height,
        ),
        paint,
      );
    case 3:
      if (vertical) {
        // 竖排的「长度」沿列方向：把九宫格顺时针转 90°，左右长度偏移和
        // 中间带都跟着列走，下划线仍在同一侧。
        canvas.save();
        canvas.translate(box.center.dx, box.center.dy);
        canvas.rotate(math.pi / 2);
        _paintNineSlice(
          canvas,
          Rect.fromCenter(
            center: Offset.zero,
            width: box.height,
            height: box.width,
          ),
          image,
          rule,
        );
        canvas.restore();
      } else {
        _paintNineSlice(canvas, box, image, rule);
      }
  }
}

void _paintNineSlice(
  Canvas canvas,
  Rect box,
  ui.Image image,
  ReaderHighlightRule rule,
) {
  final cells = readerRuleNineSliceCells(
    imageWidth: image.width.toDouble(),
    imageHeight: image.height.toDouble(),
    box: box,
    rule: rule,
    auto: ReaderRuleImageCache.instance.nineSlice(rule.bgImage),
  );
  final paint = Paint()..filterQuality = FilterQuality.medium;
  for (final cell in cells) {
    canvas.save();
    canvas.clipRect(cell.destination);
    canvas.drawImageRect(image, cell.source, cell.painted, paint);
    canvas.restore();
  }
}

class ReaderRuleSliceCell {
  const ReaderRuleSliceCell({
    required this.source,
    required this.destination,
    required this.painted,
  });
  final Rect source, destination, painted;
}

/// Legado `ReaderNineSliceLayout` 的同一套口径：整张图随行盒等比缩放，
/// 只有中间一格沿文字长度拉伸，四条边按同一倍率外扩。
List<ReaderRuleSliceCell> readerRuleNineSliceCells({
  required double imageWidth,
  required double imageHeight,
  required Rect box,
  required ReaderHighlightRule rule,
  ({double left, double right, double top, double bottom})? auto,
  double seamOverlap = .5,
}) {
  if (imageWidth <= 0 || imageHeight <= 0) return const [];
  final border = _isRawNinePatch(rule.bgImage) ? 1.0 : 0.0;
  final contentWidth = math.max(0.0, imageWidth - border * 2);
  final contentHeight = math.max(0.0, imageHeight - border * 2);
  if (contentWidth <= 0 || contentHeight <= 0) return const [];

  var leftPx =
      (contentWidth *
              (rule.manualNineSlice
                  ? rule.npLeft.clamp(0.0, 1.0)
                  : (auto?.left ?? 1 / 3).clamp(0.0, 1.0)))
          .roundToDouble();
  var rightPx =
      (contentWidth *
              (rule.manualNineSlice
                  ? rule.npRight.clamp(0.0, 1.0)
                  : (auto?.right ?? 1 / 3).clamp(0.0, 1.0)))
          .roundToDouble();
  var topPx =
      (contentHeight *
              (rule.manualNineSlice
                  ? rule.npTop.clamp(0.0, 1.0)
                  : (auto?.top ?? 1 / 3).clamp(0.0, 1.0)))
          .roundToDouble();
  var bottomPx =
      (contentHeight *
              (rule.manualNineSlice
                  ? rule.npBottom.clamp(0.0, 1.0)
                  : (auto?.bottom ?? 1 / 3).clamp(0.0, 1.0)))
          .roundToDouble();

  // 中间带至少留整图高的 25%，上下两条边按比例缩回。
  final minBand = (contentHeight * .25).roundToDouble().clamp(
    0.0,
    contentHeight,
  );
  final maxEdge = contentHeight - minBand;
  final edgeSum = topPx + bottomPx;
  if (edgeSum > maxEdge && edgeSum > 0) {
    topPx = (topPx * maxEdge / edgeSum).roundToDouble();
    bottomPx = maxEdge - topPx;
  }
  // 左右各留至少 1px 的中格可拉，切线交叉时图案不会被切断。
  final maxColumn = math.max(0.0, contentWidth - 1);
  final columnSum = leftPx + rightPx;
  if (columnSum > maxColumn && columnSum > 0) {
    leftPx = (leftPx * maxColumn / columnSum).roundToDouble();
    rightPx = maxColumn - leftPx;
  }

  final contentBand = contentHeight - topPx - bottomPx;
  final scale = rule.bgImageScale.clamp(.1, 5).toDouble();
  final lineHeight = box.height;
  final verticalScale = contentBand > 0 && lineHeight > 0
      ? lineHeight * scale / contentBand
      : 1.0;
  final overhang = lineHeight * (scale - 1) / 2;
  final frame = Rect.fromLTRB(
    box.left - leftPx * verticalScale,
    box.top - (overhang + topPx * verticalScale),
    box.right + rightPx * verticalScale,
    box.bottom + (overhang + bottomPx * verticalScale),
  );
  final textWidth = box.width;
  final stretchLeft = math.max(rule.bgLengthOffsetLeft, -textWidth / 2);
  final stretchRight = math.max(rule.bgLengthOffsetRight, -textWidth / 2);
  final sx = <double>[
    border,
    border + leftPx,
    border + contentWidth - rightPx,
    border + contentWidth,
  ];
  final sy = <double>[
    border,
    border + topPx,
    border + contentHeight - bottomPx,
    border + contentHeight,
  ];
  final dx = <double>[
    frame.left,
    box.left - stretchLeft,
    box.right + stretchRight,
    frame.right,
  ];
  final dy = <double>[
    frame.top,
    box.top - overhang,
    box.bottom + overhang,
    frame.bottom,
  ];
  if (dx[1] > dx[2]) dx[2] = dx[1];
  if (dy[1] > dy[2]) dy[2] = dy[1];
  final cells = <ReaderRuleSliceCell>[];
  for (var row = 0; row < 3; row++) {
    for (var column = 0; column < 3; column++) {
      if (sx[column] == sx[column + 1] || sy[row] == sy[row + 1]) continue;
      final destination = Rect.fromLTRB(
        dx[column],
        dy[row],
        dx[column + 1],
        dy[row + 1],
      );
      if (destination.width <= 0 || destination.height <= 0) continue;
      cells.add(
        ReaderRuleSliceCell(
          source: Rect.fromLTRB(
            sx[column],
            sy[row],
            sx[column + 1],
            sy[row + 1],
          ),
          destination: destination,
          painted: Rect.fromLTRB(
            dx[column] > dx[0] ? dx[column] - seamOverlap : dx[column],
            dy[row] > dy[0] ? dy[row] - seamOverlap : dy[row],
            dx[column + 1] < dx[3]
                ? dx[column + 1] + seamOverlap
                : dx[column + 1],
            dy[row + 1] < dy[3]
                ? dy[row + 1] + seamOverlap
                : dy[row + 1],
          ),
        ),
      );
    }
  }
  return cells;
}

/// Legado 的自定义线使用 SVG path data，并以宽度 100、基线 50 横向拉伸。
class _ReaderSvgPath {
  static final _cache = <String, Path>{};
  static Path? parse(String source) {
    if (source.trim().isEmpty) return null;
    final cached = _cache[source];
    if (cached != null) return cached;
    final path = _parse(source);
    if (path == null) return null;
    if (_cache.length >= 32) _cache.remove(_cache.keys.first);
    return _cache[source] = path;
  }

  static Path? _parse(String source) {
    final tokens = _tokens(source);
    if (tokens.isEmpty) return null;
    final path = Path();
    var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
    var controlX = 0.0, controlY = 0.0, index = 0;
    var last = '';
    double number(int at, double fallback) =>
        double.tryParse(tokens[at]) ?? fallback;
    bool command(String value) =>
        value.length == 1 && RegExp(r'[A-Za-z]').hasMatch(value);
    while (index < tokens.length) {
      final token = tokens[index++];
      switch (token) {
        case 'M':
        case 'm':
          if (index + 1 >= tokens.length) break;
          final dx = number(index++, x), dy = number(index++, y);
          x = token == 'm' ? x + dx : dx;
          y = token == 'm' ? y + dy : dy;
          startX = x;
          startY = y;
          path.moveTo(x, y);
          last = token;
        case 'L':
        case 'l':
          while (index + 1 < tokens.length && !command(tokens[index])) {
            final dx = number(index++, x), dy = number(index++, y);
            x = token == 'l' ? x + dx : dx;
            y = token == 'l' ? y + dy : dy;
            path.lineTo(x, y);
          }
          last = token;
        case 'H':
        case 'h':
          while (index < tokens.length && !command(tokens[index])) {
            final value = number(index, x);
            index++;
            x = token == 'h' ? x + value : value;
            path.lineTo(x, y);
          }
          last = token;
        case 'V':
        case 'v':
          while (index < tokens.length && !command(tokens[index])) {
            final value = number(index, y);
            index++;
            y = token == 'v' ? y + value : value;
            path.lineTo(x, y);
          }
          last = token;
        case 'C':
        case 'c':
          while (index + 5 < tokens.length && !command(tokens[index])) {
            final ox = token == 'c' ? x : 0.0, oy = token == 'c' ? y : 0.0;
            final x1 = number(index++, x) + ox, y1 = number(index++, y) + oy;
            final x2 = number(index++, x) + ox, y2 = number(index++, y) + oy;
            final nx = number(index++, x) + ox, ny = number(index++, y) + oy;
            path.cubicTo(x1, y1, x2, y2, nx, ny);
            controlX = x2;
            controlY = y2;
            x = nx;
            y = ny;
          }
          last = token;
        case 'S':
        case 's':
          while (index + 3 < tokens.length && !command(tokens[index])) {
            final ox = token == 's' ? x : 0.0, oy = token == 's' ? y : 0.0;
            final x2 = number(index++, x) + ox, y2 = number(index++, y) + oy;
            final nx = number(index++, x) + ox, ny = number(index++, y) + oy;
            final smooth = last.toLowerCase() == 'c' || last.toLowerCase() == 's';
            final x1 = smooth ? 2 * x - controlX : x;
            final y1 = smooth ? 2 * y - controlY : y;
            path.cubicTo(x1, y1, x2, y2, nx, ny);
            controlX = x2;
            controlY = y2;
            x = nx;
            y = ny;
          }
          last = token;
        case 'Q':
        case 'q':
          while (index + 3 < tokens.length && !command(tokens[index])) {
            final ox = token == 'q' ? x : 0.0, oy = token == 'q' ? y : 0.0;
            final x1 = number(index++, x) + ox, y1 = number(index++, y) + oy;
            final nx = number(index++, x) + ox, ny = number(index++, y) + oy;
            path.quadraticBezierTo(x1, y1, nx, ny);
            controlX = x1;
            controlY = y1;
            x = nx;
            y = ny;
          }
          last = token;
        case 'A':
        case 'a':
          while (index + 6 < tokens.length && !command(tokens[index])) {
            final rx = number(index++, 0).abs();
            final ry = number(index++, 0).abs();
            final rotation = number(index++, 0);
            final large = number(index++, 0) != 0;
            final sweep = number(index++, 0) != 0;
            final ox = token == 'a' ? x : 0.0, oy = token == 'a' ? y : 0.0;
            final nx = number(index++, x) + ox, ny = number(index++, y) + oy;
            _arc(path, x, y, nx, ny, rx, ry, rotation, large, sweep);
            x = nx;
            y = ny;
          }
          last = token;
        case 'Z':
        case 'z':
          path.close();
          x = startX;
          y = startY;
          last = token;
        default:
          last = token;
      }
    }
    return path;
  }

  static List<String> _tokens(String source) {
    final result = <String>[];
    final buffer = StringBuffer();
    void flush() {
      if (buffer.isEmpty) return;
      result.add(buffer.toString());
      buffer.clear();
    }

    for (final char in source.split('')) {
      if (RegExp(r'\s').hasMatch(char) || char == ',') {
        flush();
      } else if (RegExp(r'[A-Za-z]').hasMatch(char)) {
        flush();
        result.add(char);
      } else if (char == '-' && buffer.isNotEmpty) {
        final text = buffer.toString();
        if (!text.endsWith('e') && !text.endsWith('E')) flush();
        buffer.write(char);
      } else if (char == '.' && buffer.toString().contains('.')) {
        flush();
        buffer.write(char);
      } else {
        buffer.write(char);
      }
    }
    flush();
    return result;
  }

  static void _arc(
    Path path,
    double x1,
    double y1,
    double x2,
    double y2,
    double rx,
    double ry,
    double rotation,
    bool large,
    bool sweep,
  ) {
    if (rx == 0 || ry == 0 || (x1 == x2 && y1 == y2)) {
      path.lineTo(x2, y2);
      return;
    }
    final phi = rotation * math.pi / 180;
    final cosPhi = math.cos(phi), sinPhi = math.sin(phi);
    final dx = (x1 - x2) / 2, dy = (y1 - y2) / 2;
    final xp = cosPhi * dx + sinPhi * dy;
    final yp = -sinPhi * dx + cosPhi * dy;
    var localRx = rx.abs(), localRy = ry.abs();
    final check = xp * xp / (localRx * localRx) + yp * yp / (localRy * localRy);
    if (check > 1) {
      final grow = math.sqrt(check);
      localRx *= grow;
      localRy *= grow;
    }
    final rx2 = localRx * localRx, ry2 = localRy * localRy;
    final x2p = xp * xp, y2p = yp * yp;
    final numerator = rx2 * ry2 - rx2 * y2p - ry2 * x2p;
    final denominator = rx2 * y2p + ry2 * x2p;
    final factor = math.sqrt(
      math.max(0, numerator) / math.max(1e-10, denominator),
    ) * (large == sweep ? -1 : 1);
    final cxp = factor * localRx * yp / localRy;
    final cyp = -factor * localRy * xp / localRx;
    final cx = cosPhi * cxp - sinPhi * cyp + (x1 + x2) / 2;
    final cy = sinPhi * cxp + cosPhi * cyp + (y1 + y2) / 2;
    double angle(double ux, double uy, double vx, double vy) {
      final length = math.sqrt((ux * ux + uy * uy) * (vx * vx + vy * vy));
      final cosine = ((ux * vx + uy * vy) / math.max(length, 1e-10)).clamp(
        -1.0,
        1.0,
      );
      final result = math.acos(cosine) * 180 / math.pi;
      return ux * vy - uy * vx < 0 ? -result : result;
    }
    final ux = (xp - cxp) / localRx, uy = (yp - cyp) / localRy;
    final vx = (-xp - cxp) / localRx, vy = (-yp - cyp) / localRy;
    final start = angle(1, 0, ux, uy) * math.pi / 180;
    var sweepAngle = angle(ux, uy, vx, vy);
    if (!sweep && sweepAngle > 0) sweepAngle -= 360;
    if (sweep && sweepAngle < 0) sweepAngle += 360;
    path.arcTo(
      Rect.fromLTWH(
        cx - localRx,
        cy - localRy,
        localRx * 2,
        localRy * 2,
      ),
      start,
      sweepAngle * math.pi / 180,
      false,
    );
  }
}
