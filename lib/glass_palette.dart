import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Shared material values for HyperOS-style soft glass controls.
abstract final class GlassSurfaceTokens {
  static const lightTint = Color(0xFFF5F7F9);
  static const darkTint = Color(0xFF1D1D1E);
  static const confirmationLightTint = Color(0xFFFEFEFE);
  static const confirmationDarkTint = Color(0xFF242424);

  static const pressedOverlayLight = Color(0x1A000000);
  static const pressedOverlayDark = Color(0x24FFFFFF);
  static const hoveredOverlayLight = Color(0x0D000000);
  static const hoveredOverlayDark = Color(0x12FFFFFF);

  static const disabledFillAlpha = .12;
  static const disabledLabelAlpha = .38;

  static const rimStrokeWidth = 1.0;
  static const rimFeather = .45;

  /// Keeps the user's opacity range while making the default glass clearer.
  static double opacityFor(double requested) {
    final value = requested.clamp(0.0, 1.0).toDouble();
    return value * value;
  }

  /// 确认框需要比普通控件更重的背景虚化，同时保留用户设置的强弱关系。
  static double confirmationBlurFor(double requested) {
    if (requested <= 0) return 0;
    return (requested * 2.5).clamp(18.0, 28.0).toDouble();
  }

  /// 确认框保留背景色透射，同时为正文与危险操作维持稳定的最低底色。
  static double confirmationOpacityFor(double requested) {
    final value = requested.clamp(0.0, 1.0).toDouble();
    return math.max(.60, value * value * value);
  }

  static Color confirmationTint(Brightness brightness) =>
      brightness == Brightness.dark
      ? confirmationDarkTint
      : confirmationLightTint;

  /// HyperOS 弹窗的亮边比普通控件更完整，沿整个 squircle 轮廓保持可见。
  static Color confirmationRimColor(Brightness brightness) =>
      Colors.white.withValues(alpha: brightness == Brightness.dark ? .22 : .92);

  /// 主导航与操作 Dock 承载图标和标签，需要更明显的柔化并保留关闭能力。
  static double floatingDockBlurFor(double requested) {
    if (requested <= 0) return 0;
    return (requested * 2).clamp(14.0, 24.0).toDouble();
  }

  /// 悬浮 Dock 的主操作使用淡色玻璃，避免大块实色盖住页面。
  static Color floatingPrimaryTint(ColorScheme scheme) {
    final dark = scheme.brightness == Brightness.dark;
    final base = dark ? darkTint : lightTint;
    return Color.alphaBlend(
      scheme.primary.withValues(alpha: dark ? .20 : .10),
      base,
    );
  }

  /// 悬浮 Dock 共用同一层次，高对比度下依靠描边与实色保证可读性。
  static List<BoxShadow> floatingDockShadow(
    Brightness brightness, {
    bool highContrast = false,
  }) {
    if (highContrast) return const [];
    if (brightness == Brightness.dark) {
      return const [
        BoxShadow(
          color: Color(0x52000000),
          blurRadius: 22,
          offset: Offset(0, 8),
        ),
      ];
    }
    return const [
      BoxShadow(color: Color(0x0A101828), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(color: Color(0x0D101828), blurRadius: 18, offset: Offset(0, 6)),
      BoxShadow(
        color: Color(0x14101828),
        blurRadius: 26,
        offset: Offset(0, 10),
        spreadRadius: -2,
      ),
    ];
  }

  /// 确认框按钮叠在玻璃面上，只改变局部深浅，不遮挡透出的背景色。
  static Color confirmationActionFill(Brightness brightness) =>
      brightness == Brightness.dark
      ? Colors.white.withValues(alpha: .10)
      : Colors.black.withValues(alpha: .075);

  /// 浅色玻璃下使用更深的暖红，深色玻璃保留珊瑚红，兼顾可读性。
  static Color confirmationDestructive(Brightness brightness) =>
      brightness == Brightness.dark
      ? const Color(0xFFFF9789)
      : const Color(0xFFB13C34);

  static Color pressedOverlay(Brightness brightness) =>
      brightness == Brightness.dark ? pressedOverlayDark : pressedOverlayLight;

  static Color hoveredOverlay(Brightness brightness) =>
      brightness == Brightness.dark ? hoveredOverlayDark : hoveredOverlayLight;

  static Color focusedOverlay(ColorScheme scheme) => scheme.primary.withValues(
    alpha: scheme.brightness == Brightness.dark ? .18 : .10,
  );

  static Color rimColor(Brightness brightness, {double activation = 0}) {
    final base = brightness == Brightness.dark ? .24 : .42;
    return Colors.white.withValues(
      alpha: (base + .12 * activation.clamp(0.0, 1.0)).clamp(0.0, .72),
    );
  }
}

/// Paints the soft inner rim shared by live and lightweight glass surfaces.
class GlassRimPainter extends CustomPainter {
  const GlassRimPainter({
    required this.radius,
    required this.color,
    this.strokeWidth = GlassSurfaceTokens.rimStrokeWidth,
    this.feather = GlassSurfaceTokens.rimFeather,
    this.directional = true,
    this.shape,
  });

  final double radius;
  final Color color;
  final double strokeWidth;
  final double feather;
  final bool directional;
  final ShapeBorder? shape;

  @override
  void paint(Canvas canvas, Size size) {
    if (color.a <= 0 || size.isEmpty) return;
    final rect = (Offset.zero & size).deflate(strokeWidth / 2);
    if (rect.isEmpty) return;
    final Path outline;
    if (shape case final border?) {
      outline = border.getOuterPath(rect);
    } else {
      outline = Path()
        ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..isAntiAlias = true;
    if (directional) {
      paint.shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0, .52, 1],
        colors: [
          color,
          color.withValues(alpha: color.a * .44),
          color.withValues(alpha: color.a * .14),
        ],
      ).createShader(rect);
    } else {
      paint.color = color;
    }
    if (feather > 0) {
      paint.maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, feather);
    }
    canvas.drawPath(outline, paint);
  }

  @override
  bool shouldRepaint(GlassRimPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.feather != feather ||
      oldDelegate.directional != directional ||
      oldDelegate.shape != shape;
}

/// Optional local material colors; other app surfaces keep their defaults.
@immutable
class GlassPalette extends ThemeExtension<GlassPalette> {
  const GlassPalette({required this.tint, required this.thumb});
  final Color tint, thumb;
  @override
  GlassPalette copyWith({Color? tint, Color? thumb}) =>
      GlassPalette(tint: tint ?? this.tint, thumb: thumb ?? this.thumb);
  @override
  GlassPalette lerp(GlassPalette? other, double t) => other == null
      ? this
      : GlassPalette(
          tint: Color.lerp(tint, other.tint, t)!,
          thumb: Color.lerp(thumb, other.thumb, t)!,
        );
}
