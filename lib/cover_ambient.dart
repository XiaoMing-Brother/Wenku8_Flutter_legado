import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'catalog.dart';
import 'cover_images.dart';

/// 从封面提取的两个主色。只保存原始颜色，明暗与淡化在绘制时决定。
@immutable
class CoverAmbientColors {
  const CoverAmbientColors(this.primary, this.secondary);
  final Color primary;
  final Color secondary;
}

/// 封面取色：24 px 缩略解码 + 4 bit 分桶，按「占比 × 饱和度」挑选主色。
/// 结果按封面地址缓存在内存里，翻页、重建都不会重复解码。
abstract final class CoverAmbientPalette {
  static final _cache = <String, CoverAmbientColors?>{};
  static final _pending = <String, Future<CoverAmbientColors?>>{};

  static Future<CoverAmbientColors?> resolve(Novel book) {
    final url = novelCoverUrl(book);
    if (url == null || url.isEmpty) {
      return Future<CoverAmbientColors?>.value();
    }
    if (_cache.containsKey(url)) return Future.value(_cache[url]);
    if (_pending[url] case final pending?) return pending;
    final future = _load(book, url);
    _pending[url] = future;
    return future.whenComplete(() => _pending.remove(url));
  }

  static Future<CoverAmbientColors?> _load(Novel book, String url) async {
    try {
      final bytes = await novelCoverBytes(book, preferBookCache: true);
      if (bytes.length > 12 * 1024 * 1024) return _cache[url] = null;
      final colors = await _decode(bytes);
      return _cache[url] = colors;
    } catch (_) {
      // 封面未缓存或断网时保持页面原底色，下次进入再试。
      return _cache[url] = null;
    }
  }

  static Future<CoverAmbientColors?> _decode(Uint8List bytes) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    ui.Image? image;
    try {
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final longest = math.max(descriptor.width, descriptor.height);
      if (longest <= 0) return null;
      final scale = 24 / longest;
      codec = await descriptor.instantiateCodec(
        targetWidth: math.max(1, (descriptor.width * scale).round()),
        targetHeight: math.max(1, (descriptor.height * scale).round()),
      );
      image = (await codec.getNextFrame()).image;
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      if (data == null) return null;
      return fromPixels(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } finally {
      image?.dispose();
      codec?.dispose();
      descriptor?.dispose();
      buffer.dispose();
    }
  }

  /// 供缩略解码与测试复用：输入 RGBA 像素，输出主色与次色。
  static CoverAmbientColors? fromPixels(Uint8List rgba) {
    final buckets = <int, _Bucket>{};
    for (var i = 0; i + 3 < rgba.length; i += 4) {
      if (rgba[i + 3] < 128) continue;
      final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
      final max = math.max(r, math.max(g, b));
      final min = math.min(r, math.min(g, b));
      if (max < 36 || min > 240) continue;
      final key = (r >> 4) << 8 | (g >> 4) << 4 | (b >> 4);
      (buckets[key] ??= _Bucket()).add(r, g, b);
    }
    if (buckets.isEmpty) return null;
    final scored = buckets.values.toList()
      ..sort((a, b) => b.score.compareTo(a.score));
    final primary = scored.first.color;
    final primaryHue = HSLColor.fromColor(primary).hue;
    var secondary = primary;
    for (final bucket in scored.skip(1)) {
      final color = bucket.color;
      final hue = HSLColor.fromColor(color).hue;
      final distance = (hue - primaryHue).abs();
      if (math.min(distance, 360 - distance) >= 22) {
        secondary = color;
        break;
      }
    }
    return CoverAmbientColors(primary, secondary);
  }
}

class _Bucket {
  int count = 0, r = 0, g = 0, b = 0;
  double score = 0;

  void add(int red, int green, int blue) {
    count++;
    r += red;
    g += green;
    b += blue;
    final max = math.max(red, math.max(green, blue));
    final min = math.min(red, math.min(green, blue));
    score += 0.35 + (max == 0 ? 0 : (max - min) / max);
  }

  Color get color => Color.fromARGB(255, r ~/ count, g ~/ count, b ~/ count);
}

/// 详情页顶部的封面氛围光：两团低饱和径向渐变，取色完成后淡入。
class CoverAmbientGlow extends StatefulWidget {
  const CoverAmbientGlow({super.key, required this.novel});
  final Novel novel;

  @override
  State<CoverAmbientGlow> createState() => _CoverAmbientGlowState();
}

class _CoverAmbientGlowState extends State<CoverAmbientGlow> {
  CoverAmbientColors? _colors;
  String? _url;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(CoverAmbientGlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (novelCoverUrl(oldWidget.novel) != novelCoverUrl(widget.novel)) _load();
  }

  Future<void> _load() async {
    final url = novelCoverUrl(widget.novel);
    _url = url;
    _colors = null;
    final colors = await CoverAmbientPalette.resolve(widget.novel);
    if (!mounted || _url != url || colors == null) return;
    setState(() => _colors = colors);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final surface = Theme.of(context).scaffoldBackgroundColor;
    final colors = _colors;
    final base = colors?.primary ?? scheme.primary;
    final accent = colors?.secondary ?? base;
    final glowA = Color.lerp(base, surface, dark ? .56 : .70)!;
    final glowB = Color.lerp(accent, surface, dark ? .66 : .82)!;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: colors == null ? 0 : 1),
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => Opacity(
            opacity: t,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Stack(
                  children: [
                    // 光斑铺满整页，让径向渐变在屏幕外自然收尾，
                    // 避免在卡片或分栏边缘留下矩形硬边。
                    Positioned.fill(
                      child: _blob(
                        glowA,
                        dark ? .55 : .9,
                        const Alignment(-.55, -.62),
                        1.05,
                      ),
                    ),
                    Positioned.fill(
                      child: _blob(
                        glowB,
                        dark ? .40 : .7,
                        const Alignment(.78, -.78),
                        .92,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _blob(Color color, double alpha, Alignment center, double radius) =>
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: center,
            radius: radius,
            colors: [
              color.withValues(alpha: alpha),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      );
}
