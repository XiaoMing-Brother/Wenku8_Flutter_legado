import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'catalog.dart';
import 'cover_images.dart';

/// 从封面提取的两个主色。只保存原始颜色，明暗与淡化在绘制时决定。
@immutable
class CoverAmbientColors {
  const CoverAmbientColors(this.primary, this.secondary);
  final Color primary;
  final Color secondary;

  /// 把封面色校准为适合作为页面背景的色相，避免浅色封面被底色洗掉，
  /// 也给灰度封面一个稳定的主题色倾向。
  CoverAmbientColors forDisplay({required Color fallback, required bool dark}) {
    final primaryHsl = HSLColor.fromColor(primary);
    final secondaryHsl = HSLColor.fromColor(secondary);
    final fallbackHsl = HSLColor.fromColor(fallback);
    final sameHue =
        _hueDistance(primaryHsl.hue, secondaryHsl.hue) < 18 ||
        primary.toARGB32() == secondary.toARGB32();

    Color tone(HSLColor source, {required bool accent, double hueShift = 0}) {
      final chromatic = source.saturation >= .08;
      final baseHue = chromatic ? source.hue : fallbackHsl.hue;
      final baseSaturation = chromatic
          ? source.saturation
          : math.max(fallbackHsl.saturation, .32);
      final hue = (baseHue + hueShift) % 360;
      final saturation = (baseSaturation * (accent ? .90 : 1.08) + .06).clamp(
        dark ? .22 : .30,
        .58,
      );
      final lightness = dark
          ? (0.24 + source.lightness * .13 + (accent ? .02 : 0)).clamp(
              0.24,
              0.38,
            )
          : (0.74 + source.lightness * .05 + (accent ? .015 : 0)).clamp(
              0.74,
              0.80,
            );
      return HSLColor.fromAHSL(1, hue, saturation, lightness).toColor();
    }

    return CoverAmbientColors(
      tone(primaryHsl, accent: false),
      tone(
        sameHue ? primaryHsl : secondaryHsl,
        accent: true,
        hueShift: sameHue ? 24 : 0,
      ),
    );
  }
}

double _hueDistance(double first, double second) {
  final distance = (first - second).abs();
  return math.min(distance, 360 - distance);
}

/// 封面取色：24 px 缩略解码 + 4 bit 分桶，按「占比 × 饱和度」挑选主色。
/// 结果按封面地址缓存在内存里，翻页、重建都不会重复解码。
abstract final class CoverAmbientPalette {
  static final _cache = <String, CoverAmbientColors?>{};
  static final _pending = <String, Future<CoverAmbientColors?>>{};

  static Future<CoverAmbientColors?> resolve(Novel book) {
    final fallback = _fallback(book);
    final url = novelCoverUrl(book);
    if (url == null || url.isEmpty) {
      return Future<CoverAmbientColors?>.value(fallback);
    }
    if (_cache.containsKey(url)) return Future.value(_cache[url]);
    if (_pending[url] case final pending?) return pending;
    final future = _load(book, url, fallback);
    _pending[url] = future;
    return future.whenComplete(() => _pending.remove(url));
  }

  static CoverAmbientColors? _fallback(Novel book) {
    if (book.colors.isEmpty) return null;
    return CoverAmbientColors(
      book.colors.first,
      book.colors.length > 1 ? book.colors[1] : book.colors.first,
    );
  }

  static Future<CoverAmbientColors?> _load(
    Novel book,
    String url,
    CoverAmbientColors? fallback,
  ) async {
    try {
      final bytes = await novelCoverBytes(book, preferBookCache: true);
      if (bytes.length > 12 * 1024 * 1024) return _cache[url] = fallback;
      final colors = await _decode(bytes);
      return _cache[url] = colors ?? fallback;
    } catch (_) {
      return _cache[url] = fallback;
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
  int _loadVersion = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(CoverAmbientGlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (novelCoverUrl(oldWidget.novel) != novelCoverUrl(widget.novel) ||
        !listEquals(oldWidget.novel.colors, widget.novel.colors)) {
      _load();
    }
  }

  Future<void> _load() async {
    final version = ++_loadVersion;
    _colors = null;
    final colors = await CoverAmbientPalette.resolve(widget.novel);
    if (!mounted || version != _loadVersion || colors == null) return;
    setState(() => _colors = colors);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final surface = Theme.of(context).scaffoldBackgroundColor;
    final colors = _colors;
    final tones = (colors ?? CoverAmbientColors(scheme.primary, scheme.primary))
        .forDisplay(fallback: scheme.primary, dark: dark);
    final glowA = Color.lerp(tones.primary, surface, dark ? .18 : .24)!;
    final glowB = Color.lerp(tones.secondary, surface, dark ? .26 : .34)!;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final highContrast = MediaQuery.highContrastOf(context);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: colors == null || highContrast ? 0 : 1),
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
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              glowA.withValues(alpha: dark ? .11 : .14),
                              glowB.withValues(alpha: dark ? .06 : .08),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // 光斑铺满整页，让径向渐变在屏幕外自然收尾，
                    // 避免在卡片或分栏边缘留下矩形硬边。
                    Positioned.fill(
                      child: _blob(
                        glowA,
                        dark ? .60 : .72,
                        const Alignment(-.62, -.68),
                        1.12,
                      ),
                    ),
                    Positioned.fill(
                      child: _blob(
                        glowB,
                        dark ? .42 : .54,
                        const Alignment(.82, -.52),
                        1.02,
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
