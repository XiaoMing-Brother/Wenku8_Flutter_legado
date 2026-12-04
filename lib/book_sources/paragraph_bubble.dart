import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'book_source_transport.dart';

/// 书源自带的段评气泡。
///
/// 奇思妙想一类书源把气泡写成 `data:image/svg+xml;base64,...`，
/// Legado 直接把它当图片画进正文。这里按同样的口径，由原生 SVG
/// 引擎栅格化后交给 Flutter 显示，形状、比例和文字都保持书源原样。
class ParagraphBubbleImage extends StatelessWidget {
  const ParagraphBubbleImage({
    super.key,
    required this.src,
    required this.markup,
    required this.width,
    required this.height,
    required this.pixelWidth,
    required this.pixelHeight,
    required this.color,
    required this.darkTheme,
    required this.fallback,
  });

  final String src;
  final String markup;
  final double width, height;
  final int pixelWidth, pixelHeight;
  final Color color;
  final bool darkTheme;
  final Widget fallback;

  static final _cache = <String, Future<Uint8List?>>{};
  static const _maxEntries = 512;

  static Future<Uint8List?> _load(
    String src,
    int width,
    int height,
  ) {
    final key = '$width x $height|$src';
    final cached = _cache[key];
    if (cached != null) return cached;
    if (_cache.length >= _maxEntries) _cache.clear();
    final future = const BookSourceTransport()
        .renderBubble(src: src, width: width, height: height)
        .catchError((_) => null);
    _cache[key] = future;
    return future;
  }

  static final _inkPattern = RegExp(
    r'''(?:fill|stroke)\s*[:=]\s*["']?\s*(#[0-9a-fA-F]{3,8})''',
  );

  /// 气泡是不是「深色墨」——只有深色墨才在深色主题下染色，
  /// 书源自己写了彩色（例如起点蓝）就原样显示，和 Legado 一致。
  bool get _needsTint {
    if (!darkTheme) return false;
    final colors = <Color>[];
    for (final match in _inkPattern.allMatches(markup)) {
      final value = match[1]!;
      final hex = value.substring(1);
      final rgb = switch (hex.length) {
        3 => hex.split('').map((c) => '$c$c').join(),
        6 || 8 => hex.substring(0, 6),
        _ => null,
      };
      if (rgb == null) continue;
      final parsed = int.tryParse(rgb, radix: 16);
      if (parsed == null) continue;
      colors.add(Color(0xFF000000 | parsed));
    }
    if (colors.isEmpty) return true; // 没有显式颜色时 SVG 默认就是黑色
    return colors.every((c) => c.computeLuminance() <.35);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: _load(src, pixelWidth, pixelHeight),
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      if (bytes == null || bytes.isEmpty) return fallback;
      final image = Image.memory(
        bytes,
        width: width,
        height: height,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
      );
      if (!_needsTint) return image;
      return ColorFiltered(
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
        child: image,
      );
    },
  );
}
