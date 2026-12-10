import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 全站界面风格。经典档案保留网格、档案编号与角标；极简现代改用中性底色、
/// 大圆角和更少的装饰层。两套皮肤共用同一套页面结构，切换只影响视觉。
enum UiSkin {
  classic('经典档案', '网格底纹、档案编号与角标装饰'),
  modern('极简现代', '中性底色、圆角卡片与更轻的层级');

  const UiSkin(this.label, this.description);
  final String label;
  final String description;

  static UiSkin fromRecord(Object? value) =>
      UiSkin.values.where((skin) => skin.name == value).firstOrNull ??
      UiSkin.modern;
}

/// 皮肤相关的设计令牌，统一从主题扩展读取，避免各页面各自判断皮肤。
@immutable
class UiSkinTokens extends ThemeExtension<UiSkinTokens> {
  const UiSkinTokens({
    required this.skin,
    required this.cardRadius,
    required this.controlRadius,
    required this.sheetRadius,
    required this.panelBackground,
    required this.panelBorder,
    required this.panelBorderWidth,
    required this.panelShadow,
    required this.showArchiveCodes,
    required this.showRegistration,
    required this.flatGlass,
  });

  factory UiSkinTokens.classic(ColorScheme scheme) => UiSkinTokens(
    skin: UiSkin.classic,
    cardRadius: 4,
    controlRadius: 6,
    sheetRadius: 28,
    panelBackground: scheme.surface,
    panelBorder: scheme.outlineVariant,
    panelBorderWidth: .7,
    panelShadow: const [],
    showArchiveCodes: true,
    showRegistration: true,
    flatGlass: false,
  );

  factory UiSkinTokens.modern(ColorScheme scheme) => UiSkinTokens(
    skin: UiSkin.modern,
    cardRadius: 16,
    controlRadius: 14,
    sheetRadius: 28,
    panelBackground: scheme.surface,
    panelBorder: scheme.brightness == Brightness.dark
        ? Colors.white.withValues(alpha: .06)
        : scheme.outlineVariant,
    // 浅色白卡靠极轻投影分层；深色阴影不可见，改用微描边和面差。
    panelBorderWidth: scheme.brightness == Brightness.dark ? 1 : 0,
    panelShadow: scheme.brightness == Brightness.dark
        ? const []
        : const [
            BoxShadow(
              color: Color(0x0A101828),
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
            BoxShadow(
              color: Color(0x0D101828),
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
          ],
    showArchiveCodes: false,
    showRegistration: false,
    flatGlass: true,
  );

  final UiSkin skin;
  final double cardRadius;
  final double controlRadius;
  final double sheetRadius;
  final Color panelBackground;
  final Color panelBorder;
  final double panelBorderWidth;
  final List<BoxShadow> panelShadow;

  /// 是否显示 `LIBRARY / BOOKSHELF` 一类的档案编号副标题。
  final bool showArchiveCodes;

  /// 是否绘制卡片四角的档案角标。
  final bool showRegistration;

  /// 玻璃控件是否退化为实色面板（关闭背景采样与模糊）。
  final bool flatGlass;

  bool get modern => skin == UiSkin.modern;

  static const fallback = UiSkinTokens(
    skin: UiSkin.classic,
    cardRadius: 4,
    controlRadius: 6,
    sheetRadius: 28,
    panelBackground: Colors.white,
    panelBorder: Color(0xFFD8DBD5),
    panelBorderWidth: .7,
    panelShadow: [],
    showArchiveCodes: true,
    showRegistration: true,
    flatGlass: false,
  );

  static UiSkinTokens of(BuildContext context) =>
      Theme.of(context).extension<UiSkinTokens>() ?? fallback;

  @override
  UiSkinTokens copyWith({
    UiSkin? skin,
    double? cardRadius,
    double? controlRadius,
    double? sheetRadius,
    Color? panelBackground,
    Color? panelBorder,
    double? panelBorderWidth,
    List<BoxShadow>? panelShadow,
    bool? showArchiveCodes,
    bool? showRegistration,
    bool? flatGlass,
  }) => UiSkinTokens(
    skin: skin ?? this.skin,
    cardRadius: cardRadius ?? this.cardRadius,
    controlRadius: controlRadius ?? this.controlRadius,
    sheetRadius: sheetRadius ?? this.sheetRadius,
    panelBackground: panelBackground ?? this.panelBackground,
    panelBorder: panelBorder ?? this.panelBorder,
    panelBorderWidth: panelBorderWidth ?? this.panelBorderWidth,
    panelShadow: panelShadow ?? this.panelShadow,
    showArchiveCodes: showArchiveCodes ?? this.showArchiveCodes,
    showRegistration: showRegistration ?? this.showRegistration,
    flatGlass: flatGlass ?? this.flatGlass,
  );

  @override
  UiSkinTokens lerp(UiSkinTokens? other, double t) {
    if (other == null || other.skin == skin) return this;
    // 皮肤切换不做逐字段插值：半径与布尔开关插值没有视觉意义，直接交接。
    return t < .5 ? this : other;
  }
}

/// 皮肤偏好的唯一写入点。主题重建由 [changes] 驱动，页面只读不缓存。
abstract final class UiSkinStore {
  static const key = 'uiSkin';
  static final ValueNotifier<UiSkin> changes = ValueNotifier(UiSkin.modern);

  static UiSkin get value => changes.value;

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      changes.value = UiSkin.fromRecord(prefs.getString(key));
    } catch (_) {
      // 读取失败时沿用默认皮肤，不影响启动。
    }
  }

  static Future<void> set(UiSkin skin) async {
    if (changes.value == skin) return;
    changes.value = skin;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, skin.name);
    } catch (_) {
      // 持久化失败只影响下次启动，本次切换仍然生效。
    }
  }
}
