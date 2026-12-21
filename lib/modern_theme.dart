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
const _lightInk = Color(0xFF050505);
const _lightMuted = Color(0xFF646469);
const _lightOutline = Color(0xFFDDE1E7);

const _darkBackground = Color(0xFF000000);
const _darkSurface = Color(0xFF242424);
const _darkContainerLow = Color(0xFF141415);
const _darkContainer = Color(0xFF303030);
const _darkContainerHigh = Color(0xFF373737);
const _darkContainerHighest = Color(0xFF434343);
const _darkInk = Color(0xFFF5F5F5);
const _darkMuted = Color(0xFFADADAF);
const _darkOutline = Color(0xFF2A2F38);

/// 极简现代的 HyperOS 字号与字重层级。
///
/// 参考 `mi_like_ui` 的 `MiTypography`：顶栏与弹窗标题用 Medium，设置行和正文
/// 保持 Regular，按钮与胶囊用 Medium。主导航和悬浮操作 Dock 例外，保留按
/// HyperOS 4 截图对齐过的 13 / w600。
abstract final class ModernTypography {
  static const masthead = TextStyle(
    fontSize: 31.83,
    height: 1.1,
    fontWeight: FontWeight.w500,
    letterSpacing: -.5,
  );
  static const routeTitle = TextStyle(
    fontSize: 18,
    height: 1.3,
    fontWeight: FontWeight.w500,
  );
  static const sectionTitle = TextStyle(
    fontSize: 17,
    height: 1.3,
    fontWeight: FontWeight.w600,
    letterSpacing: -.1,
  );
  static const sectionSubtitle = TextStyle(
    fontSize: 13,
    height: 1.45,
    fontWeight: FontWeight.w400,
  );
  static const settingTitle = TextStyle(
    fontSize: 16,
    height: 1.35,
    fontWeight: FontWeight.w400,
  );
  static const settingSubtitle = TextStyle(
    fontSize: 13,
    height: 1.4,
    fontWeight: FontWeight.w400,
  );
  static const settingValue = TextStyle(
    fontSize: 14,
    height: 1.3,
    fontWeight: FontWeight.w400,
  );
  static const listTitle = TextStyle(
    fontSize: 16,
    height: 1.35,
    fontWeight: FontWeight.w400,
  );
  static const listSubtitle = TextStyle(
    fontSize: 13,
    height: 1.4,
    fontWeight: FontWeight.w400,
  );
  static const cardTitle = TextStyle(
    fontSize: 13.85,
    height: 1.3,
    fontWeight: FontWeight.w500,
  );
  static const buttonLabel = TextStyle(
    fontSize: 13,
    height: 1.25,
    fontWeight: FontWeight.w500,
  );
  static const buttonLabelLarge = TextStyle(
    fontSize: 15,
    height: 1.25,
    fontWeight: FontWeight.w500,
  );
  static const pillLabel = TextStyle(
    fontSize: 13.85,
    height: 1.2,
    fontWeight: FontWeight.w500,
  );
  static const menuItem = TextStyle(
    fontSize: 15.9,
    height: 1.25,
    fontWeight: FontWeight.w500,
  );
  static const dialogTitle = TextStyle(
    fontSize: 18,
    height: 1.25,
    fontWeight: FontWeight.w500,
  );
  static const dialogMessage = TextStyle(
    fontSize: 15.9,
    height: 1.45,
    fontWeight: FontWeight.w400,
  );
  static const dialogAction = TextStyle(
    fontSize: 15.9,
    height: 1.25,
    fontWeight: FontWeight.w500,
  );
  static const searchHint = TextStyle(
    fontSize: 16.5,
    height: 1.25,
    fontWeight: FontWeight.w400,
  );
  static const body = TextStyle(
    fontSize: 15.9,
    height: 1.55,
    fontWeight: FontWeight.w400,
  );
  static const caption = TextStyle(
    fontSize: 12,
    height: 1.4,
    fontWeight: FontWeight.w400,
  );

  /// 主导航与底部悬浮 Dock 的标签，按 HyperOS 4 截图保持半粗。
  static const dockLabel = TextStyle(
    fontSize: 13,
    height: 1.2,
    fontWeight: FontWeight.w600,
  );
}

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
      _tonalFor(
        scheme,
        original:
            palette.source == AppPaletteSource.original ||
            (palette.source == AppPaletteSource.system && systemColors == null),
      ),
      UiSkinTokens.modern(
        scheme,
        panelBackground:
            dark &&
                (palette.source != AppPaletteSource.system ||
                    systemColors == null)
            ? const Color(0xFF1E1E1E)
            : scheme.surface,
      ),
      GlassPalette(
        // 玻璃底色保持中性，不直接使用纯白，环境色才不会被盖成实心白片。
        tint: dark ? GlassSurfaceTokens.darkTint : GlassSurfaceTokens.lightTint,
        thumb: _lightSurface,
      ),
    ],
    cupertinoOverrideTheme: CupertinoThemeData(
      brightness: brightness,
      primaryColor: scheme.primary,
      primaryContrastingColor: scheme.onPrimary,
      scaffoldBackgroundColor: scheme.surface,
    ),
    splashFactory: NoSplash.splashFactory,
    textTheme: baseText.copyWith(
      headlineMedium: baseText.headlineMedium?.copyWith(
        fontSize: 24,
        height: 1.25,
        fontWeight: FontWeight.w500,
        letterSpacing: -.4,
      ),
      titleLarge: baseText.titleLarge?.copyWith(
        fontSize: 20,
        height: 1.3,
        fontWeight: FontWeight.w500,
        letterSpacing: -.2,
      ),
      titleMedium: baseText.titleMedium?.copyWith(
        fontSize: 16,
        height: 1.35,
        fontWeight: FontWeight.w500,
      ),
      titleSmall: baseText.titleSmall?.copyWith(
        fontSize: 15,
        height: 1.35,
        fontWeight: FontWeight.w500,
      ),
      bodyLarge: baseText.bodyLarge?.copyWith(
        fontSize: 15.9,
        height: 1.55,
        fontWeight: FontWeight.w400,
      ),
      bodyMedium: baseText.bodyMedium?.copyWith(
        fontSize: 15,
        height: 1.45,
        fontWeight: FontWeight.w400,
      ),
      bodySmall: baseText.bodySmall?.copyWith(
        fontSize: 13,
        height: 1.4,
        fontWeight: FontWeight.w400,
      ),
      labelLarge: baseText.labelLarge?.copyWith(
        fontSize: 15,
        height: 1.25,
        fontWeight: FontWeight.w500,
      ),
      labelSmall: baseText.labelSmall?.copyWith(
        fontSize: 12,
        height: 1.3,
        fontWeight: FontWeight.w400,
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
      hintStyle: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: scheme.onSurfaceVariant,
      ),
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
AppTonalColors _tonalFor(ColorScheme scheme, {required bool original}) {
  final dark = scheme.brightness == Brightness.dark;
  return AppTonalColors(
    pageStart: dark ? _darkBackground : _lightBackground,
    pageEnd: dark ? _darkBackground : _lightBackground,
    milk: scheme.surface,
    darkMilk: scheme.onSurface,
    glassSurface: dark ? _darkContainerHigh : _lightContainer,
    // 明暗共用控件蓝。带文字的实心按钮继续使用高对比度 primary / onPrimary。
    active: original ? const Color(0xFF4980F7) : scheme.primary,
    track: scheme.surfaceContainerHighest,
    thumb: _lightSurface,
    action: scheme.primary,
  );
}
