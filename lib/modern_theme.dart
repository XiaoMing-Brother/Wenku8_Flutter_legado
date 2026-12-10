import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_palette.dart';
import 'glass_palette.dart';
import 'ui_skin.dart';

/// 极简现代皮肤的默认主色：沿用文库的墨绿气质，但提高了一层明度。
const _modernSeed = Color(0xFF5B7A6D);

const _lightBackground = Color(0xFFF5F6F8);
const _lightSurface = Color(0xFFFFFFFF);
const _lightContainerLow = Color(0xFFFAFBFC);
const _lightContainer = Color(0xFFF1F3F6);
const _lightContainerHigh = Color(0xFFEBEDF1);
const _lightContainerHighest = Color(0xFFE4E7EC);
const _lightInk = Color(0xFF15171C);
const _lightMuted = Color(0xFF6B7280);
const _lightOutline = Color(0xFFDDE1E7);

const _darkBackground = Color(0xFF0C0E12);
const _darkSurface = Color(0xFF15181E);
const _darkContainerLow = Color(0xFF181C22);
const _darkContainer = Color(0xFF1C2027);
const _darkContainerHigh = Color(0xFF232830);
const _darkContainerHighest = Color(0xFF2A3038);
const _darkInk = Color(0xFFEDF0F4);
const _darkMuted = Color(0xFF9AA2AE);
const _darkOutline = Color(0xFF2A2F38);

/// 极简现代皮肤的主题：中性底色、实色卡片、单一强调色。
ThemeData modernTheme(
  Brightness brightness, {
  String? fontFamily,
  AppPalettePreferences palette = const AppPalettePreferences(),
  SystemTonalColors? systemColors,
}) {
  final dark = brightness == Brightness.dark;
  final scheme = _schemeFor(brightness, palette, systemColors);
  final baseText = ThemeData(brightness: brightness).textTheme.apply(
    fontFamily: fontFamily,
    bodyColor: scheme.onSurface,
    displayColor: scheme.onSurface,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? _darkBackground : _lightBackground,
    canvasColor: dark ? _darkBackground : _lightBackground,
    extensions: [
      _tonalFor(scheme),
      UiSkinTokens.modern(scheme),
      GlassPalette(
        // 深色下用高一层的容器色，浮动底栏与圆形图标按钮才不会融进页面。
        tint: dark ? _darkContainerHigh : _lightSurface,
        thumb: dark ? _darkInk : _lightSurface,
      ),
    ],
    cupertinoOverrideTheme: CupertinoThemeData(
      brightness: brightness,
      primaryColor: scheme.primary,
      primaryContrastingColor: scheme.onPrimary,
      scaffoldBackgroundColor: scheme.surface,
    ),
    splashFactory: InkSparkle.splashFactory,
    textTheme: baseText.copyWith(
      headlineMedium: baseText.headlineMedium?.copyWith(
        fontSize: 24,
        height: 1.25,
        fontWeight: FontWeight.w700,
        letterSpacing: -.4,
      ),
      titleLarge: baseText.titleLarge?.copyWith(
        fontSize: 20,
        height: 1.3,
        fontWeight: FontWeight.w600,
        letterSpacing: -.2,
      ),
      titleMedium: baseText.titleMedium?.copyWith(
        fontSize: 16,
        height: 1.35,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: baseText.titleSmall?.copyWith(
        fontSize: 14,
        height: 1.35,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: baseText.bodyLarge?.copyWith(
        fontSize: 15,
        height: 1.6,
        fontWeight: FontWeight.w400,
      ),
      bodyMedium: baseText.bodyMedium?.copyWith(
        fontSize: 14,
        height: 1.6,
        fontWeight: FontWeight.w400,
      ),
      bodySmall: baseText.bodySmall?.copyWith(
        fontSize: 12,
        height: 1.5,
        fontWeight: FontWeight.w400,
      ),
      labelLarge: baseText.labelLarge?.copyWith(
        fontSize: 14,
        height: 1.3,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: baseText.labelSmall?.copyWith(
        fontSize: 11,
        height: 1.3,
        fontWeight: FontWeight.w500,
        letterSpacing: .2,
      ),
    ),
    dividerColor: scheme.outlineVariant,
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: .7,
      space: .7,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainer,
      hintStyle: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.primary, width: 1.4),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: _lightInk,
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: const TextStyle(color: Colors.white, fontSize: 12),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      backgroundColor: _lightInk,
      contentTextStyle: const TextStyle(color: Colors.white, height: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

ColorScheme _schemeFor(
  Brightness brightness,
  AppPalettePreferences palette,
  SystemTonalColors? systemColors,
) {
  final dark = brightness == Brightness.dark;
  if (palette.source == AppPaletteSource.system && systemColors != null) {
    return systemColors
        .scheme(brightness)
        .copyWith(surfaceTint: Colors.transparent);
  }
  final seed = palette.source == AppPaletteSource.custom
      ? palette.color
      : _modernSeed;
  final base = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.tonalSpot,
  );
  return base.copyWith(
    surface: dark ? _darkSurface : _lightSurface,
    onSurface: dark ? _darkInk : _lightInk,
    onSurfaceVariant: dark ? _darkMuted : _lightMuted,
    surfaceDim: dark ? _darkBackground : _lightContainerHigh,
    surfaceBright: dark ? _darkContainerHighest : _lightSurface,
    surfaceContainerLowest: dark ? _darkBackground : _lightSurface,
    surfaceContainerLow: dark ? _darkContainerLow : _lightContainerLow,
    surfaceContainer: dark ? _darkContainer : _lightContainer,
    surfaceContainerHigh: dark ? _darkContainerHigh : _lightContainerHigh,
    surfaceContainerHighest: dark
        ? _darkContainerHighest
        : _lightContainerHighest,
    outline: dark ? const Color(0xFF4A515C) : const Color(0xFF98A0AC),
    outlineVariant: dark ? _darkOutline : _lightOutline,
    inverseSurface: dark ? _lightInk : const Color(0xFF1B1E24),
    onInverseSurface: dark ? _lightSurface : const Color(0xFFF2F4F7),
    surfaceTint: Colors.transparent,
  );
}

/// 复用旧皮肤已有的色调字段，让滑块、开关与页面底色不必区分皮肤来源。
AppTonalColors _tonalFor(ColorScheme scheme) {
  final dark = scheme.brightness == Brightness.dark;
  return AppTonalColors(
    pageStart: scheme.surfaceContainerLow,
    pageEnd: scheme.surfaceContainerLow,
    milk: scheme.surface,
    darkMilk: scheme.onSurface,
    glassSurface: dark ? _darkContainerHigh : _lightContainer,
    active: scheme.primary,
    track: scheme.surfaceContainerHighest,
    thumb: dark ? _darkInk : _lightSurface,
    action: scheme.primary,
  );
}
