import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_palette.dart';
import 'glass_palette.dart';
import 'ui_skin.dart';

const _modernSeed = Color(0xFF145BDB);

const _lightBackground = Color(0xFFF3F3F3);
const _lightSurface = Color(0xFFFFFFFF);
const _lightContainerLow = Color(0xFFFAFBFC);
const _lightContainer = Color(0xFFEDEDEE);
const _lightContainerHigh = Color(0xFFE5E5E7);
const _lightContainerHighest = Color(0xFFE4E7EC);
const _lightInk = Color(0xFF15171C);
const _lightMuted = Color(0xFF646469);
const _lightOutline = Color(0xFFDDE1E7);

const _darkBackground = Color(0xFF000000);
const _darkSurface = Color(0xFF242424);
const _darkContainerLow = Color(0xFF141415);
const _darkContainer = Color(0xFF303030);
const _darkContainerHigh = Color(0xFF373737);
const _darkContainerHighest = Color(0xFF434343);
const _darkInk = Color(0xFFF2F2F2);
const _darkMuted = Color(0xFFADADAF);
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
        // 玻璃底色保持中性，不直接使用纯白，环境色才不会被盖成实心白片。
        tint: dark ? GlassSurfaceTokens.darkTint : GlassSurfaceTokens.lightTint,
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
    primary: palette.source == AppPaletteSource.custom
        ? base.primary
        : dark
        ? const Color(0xFF8AB5FF)
        : _modernSeed,
    onPrimary: palette.source == AppPaletteSource.custom
        ? base.onPrimary
        : dark
        ? const Color(0xFF002C68)
        : Colors.white,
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
    pageStart: dark ? _darkBackground : _lightBackground,
    pageEnd: dark ? _darkBackground : _lightBackground,
    milk: scheme.surface,
    darkMilk: scheme.onSurface,
    glassSurface: dark ? _darkContainerHigh : _lightContainer,
    active: scheme.primary,
    track: scheme.surfaceContainerHighest,
    thumb: dark ? _darkInk : _lightSurface,
    action: scheme.primary,
  );
}
