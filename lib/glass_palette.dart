import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Shared material values for HyperOS-style soft glass controls.
abstract final class GlassSurfaceTokens {
  static const lightTint = Color(0xFFF5F7F9);
  static const darkTint = Color(0xFF1D1D1E);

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
  });

  final double radius;
  final Color color;
  final double strokeWidth;
  final double feather;
  final bool directional;

  @override
  void paint(Canvas canvas, Size size) {
    if (color.a <= 0 || size.isEmpty) return;
    final rect = (Offset.zero & size).deflate(strokeWidth / 2);
    if (rect.isEmpty) return;
    final outline = RRect.fromRectAndRadius(rect, Radius.circular(radius));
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
    canvas.drawRRect(outline, paint);
  }

  @override
  bool shouldRepaint(GlassRimPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.feather != feather ||
      oldDelegate.directional != directional;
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
