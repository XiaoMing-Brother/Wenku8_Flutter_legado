import 'dart:async';
import 'dart:math' as math;
import 'library_reflow.dart';
import 'package:flutter/foundation.dart' show ValueListenable;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart' as easy;

import 'archive_design.dart';
import 'archive_icons.dart';
import 'app_haptics.dart';
import 'app_window_insets.dart';
import 'catalog.dart';
import 'cover_images.dart';
import 'local_book_import_warning.dart';
import 'cover_arrival.dart';
import 'glass_optics.dart';
import 'glass_palette.dart';
import 'app_palette.dart';
import 'glass_controls.dart';
import 'app_language.dart';
import 'modern_theme.dart';
import 'ui_skin.dart';
export 'app_language.dart';
import 'loading_ui.dart';
import 'motion_ui.dart';
import 'native_effects.dart';
import 'performance_preferences.dart';
import 'scroll_edge_blur.dart';
import 'route_identity.dart';
import 'dock_layout.dart';
import 'control_material_scope.dart';

export 'scroll_edge_blur.dart' show ProgressiveBlur, ScrollEdgeProfile;
export 'loading_ui.dart';
export 'motion_ui.dart';
export 'archive_design.dart';
export 'archive_icons.dart';
export 'app_haptics.dart';
export 'glass_controls.dart';
export 'modern_theme.dart' show ModernTypography;
export 'control_material_scope.dart';

const ink = Color(0xFF181818);
const accent = Color(0xFF202020);
const canvas = ArchiveDesign.background;
const hairline = Color(0xFFD8DBD5);

/// Live appearance values are shared by controls, navigation and scroll edges.
class GlassAppearance extends InheritedWidget {
  const GlassAppearance({
    super.key,
    required super.child,
    this.blur = 8,
    this.opacity = .87,
  });

  final double blur;
  final double opacity;

  static GlassAppearance of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassAppearance>() ??
      const GlassAppearance(child: SizedBox.shrink());

  static Color tintOf(BuildContext context, {required double opacity}) =>
      Theme.of(context).extension<GlassPalette>()?.tint ??
      Theme.of(context).extension<AppTonalColors>()?.tint(
        Theme.of(context).brightness,
        opacity,
      ) ??
      ArchiveDesign.glassTint(Theme.of(context).brightness, opacity: opacity);

  @override
  bool updateShouldNotify(GlassAppearance oldWidget) =>
      blur != oldWidget.blur || opacity != oldWidget.opacity;
}

/// System icons follow the app's resolved theme, including a manual theme
/// choice that differs from Android's setting. Page backgrounds paint below
/// transparent bars; SafeArea only insets interactive/readable content.
SystemUiOverlayStyle novelSystemUiStyle(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: brightness,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: dark
        ? Brightness.light
        : Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );
}

ThemeData novelTheme(
  Brightness brightness, {
  String? fontFamily,
  AppPalettePreferences palette = const AppPalettePreferences(),
  SystemTonalColors? systemColors,
  UiSkin skin = UiSkin.classic,
}) {
  if (skin == UiSkin.modern) {
    return modernTheme(
      brightness,
      fontFamily: fontFamily,
      palette: palette,
      systemColors: systemColors,
    );
  }
  final dark = brightness == Brightness.dark;
  final original =
      palette.source == AppPaletteSource.original ||
      palette.source == AppPaletteSource.system && systemColors == null;
  late final baseScheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
    primary: dark ? Colors.white : ink,
    onPrimary: dark ? ink : Colors.white,
    surface: dark ? ArchiveDesign.darkSurface : ArchiveDesign.surface,
    onSurface: dark ? ArchiveDesign.darkInk : ink,
    onSurfaceVariant: dark ? ArchiveDesign.darkMuted : const Color(0xFF646B62),
  );
  late final classicScheme = dark
      ? baseScheme.copyWith(
          surfaceDim: ArchiveDesign.darkBackground,
          surfaceBright: ArchiveDesign.darkRaisedHigh,
          surfaceContainerLowest: ArchiveDesign.darkBackground,
          surfaceContainerLow: ArchiveDesign.darkSurface,
          surfaceContainer: ArchiveDesign.darkRaised,
          surfaceContainerHigh: const Color(0xFF333333),
          surfaceContainerHighest: ArchiveDesign.darkRaisedHigh,
          outline: const Color(0xFF7A7A7A),
          outlineVariant: ArchiveDesign.darkOutline,
          surfaceTint: Colors.transparent,
        )
      : baseScheme;
  final scheme = original
      ? classicScheme
      : palette.source == AppPaletteSource.system
      ? systemColors!.scheme(brightness)
      : ColorScheme.fromSeed(
          seedColor: palette.color,
          brightness: brightness,
          dynamicSchemeVariant: DynamicSchemeVariant.tonalSpot,
        ).copyWith(surfaceTint: Colors.transparent);
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: original
        ? (dark ? ArchiveDesign.darkBackground : canvas)
        : scheme.surface,
    extensions: [
      AppTonalColors.forScheme(scheme, original: original),
      UiSkinTokens.classic(scheme),
    ],
    cupertinoOverrideTheme: CupertinoThemeData(
      brightness: brightness,
      primaryColor: scheme.primary,
      primaryContrastingColor: scheme.onPrimary,
      scaffoldBackgroundColor: scheme.surface,
    ),
    splashFactory: InkRipple.splashFactory,
    textTheme: ThemeData(brightness: brightness).textTheme.apply(
      fontFamily: fontFamily,
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    ),
    dividerColor: original
        ? (dark ? ArchiveDesign.darkOutline : hairline)
        : scheme.outlineVariant,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(ArchiveDesign.panelRadius),
        borderSide: BorderSide(
          color: original
              ? (dark ? ArchiveDesign.darkOutline : hairline)
              : scheme.outlineVariant,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: TextStyle(color: scheme.onInverseSurface, height: 1.5),
      actionTextColor: scheme.onInverseSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ArchiveDesign.panelRadius),
      ),
    ),
  );
}

/// The package's controls share the app's milk/stone palette and optics.
abstract final class AppControls {
  static Color _accent(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (MediaQuery.highContrastOf(context)) return const Color(0xFF747474);
    if (Theme.of(context).extension<AppTonalColors>() case final colors?) {
      return colors.active;
    }
    if (UiSkinTokens.of(context).modern) return scheme.primary;
    return Color.lerp(
      scheme.onSurface,
      scheme.surface,
      scheme.brightness == Brightness.dark ? .46 : .48,
    )!;
  }

  static Color _track(BuildContext context) {
    if (Theme.of(context).extension<AppTonalColors>() case final colors?) {
      return colors.track;
    }
    final scheme = Theme.of(context).colorScheme;
    return Color.lerp(
      scheme.surface,
      scheme.onSurface,
      scheme.brightness == Brightness.dark ? .16 : .10,
    )!;
  }

  static easy.LiquidGlassStyle _material(
    BuildContext context, {
    bool plate = false,
    bool liteGlass = false,
  }) {
    final appearance = GlassAppearance.of(context);
    final highContrast = MediaQuery.highContrastOf(context);
    return easy.LiquidGlassStyle(
      shape: const easy.LiquidGlassShape.continuousRoundedRectangle(
        cornerRadius: 100,
      ),
      specular: const easy.LiquidGlassLight.specular(
        intensity: 0,
        thickness: 0,
      ),
      glow: const easy.LiquidGlassLight.glow(intensity: 0, thickness: 0),
      refractionIndex: 1.03,
      refractionWidth: plate ? 16 : 8,
      dispersion: 0,
      blur: 0,
      color: GlassAppearance.tintOf(context, opacity: appearance.opacity)
          .withValues(
            alpha: highContrast
                ? 1
                : plate
                ? appearance.opacity
                : .10,
          ),
      shadow: plate
          ? null
          : const easy.LiquidGlassShadow(blur: 6, opacity: .12, inset: 3),
      liteGlass:
          liteGlass || !PerformanceScope.of(context).glass || highContrast,
    );
  }

  static AppGlassSwitch toggle(
    BuildContext context, {
    Key? key,
    required bool value,
    required FutureOr<void> Function(bool)? onChanged,
    bool haptics = true,
    bool liteGlass = false,
  }) {
    return AppGlassSwitch(
      key: key,
      value: value,
      onChanged: onChanged,
      haptics: haptics,
      activeColor: _accent(context),
      inactiveColor: _track(context),
      thumbColor:
          Theme.of(context).extension<GlassPalette>()?.thumb ??
          Theme.of(context).extension<AppTonalColors>()?.thumb ??
          ArchiveDesign.milk,
      style: _material(context, liteGlass: liteGlass),
      reduceMotion: MediaQuery.disableAnimationsOf(context),
    );
  }

  static AppGlassSlider slider(
    BuildContext context, {
    Key? key,
    required double value,
    required ValueChanged<double>? onChanged,
    double min = 0,
    double max = 1,
    int? divisions,
    bool haptics = true,
    bool compact = false,
    ValueChanged<double>? onChangeStart,
    ValueChanged<double>? onChangeEnd,
  }) {
    return AppGlassSlider(
      key: key,
      value: value,
      min: min,
      max: max,
      divisions: divisions,
      haptics: haptics,
      compact: compact,
      onChanged: onChanged,
      onChangeStart: onChangeStart,
      onChangeEnd: onChangeEnd,
      activeColor: _accent(context),
      inactiveColor: _track(context),
      thumbColor:
          Theme.of(context).extension<GlassPalette>()?.thumb ??
          Theme.of(context).extension<AppTonalColors>()?.thumb ??
          ArchiveDesign.milk,
      style: _material(context),
      reduceMotion: MediaQuery.disableAnimationsOf(context),
    );
  }

  static Widget segments<T extends Object>(
    BuildContext context, {
    Key? key,
    required T? groupValue,
    required Map<T, Widget> children,
    required ValueChanged<T?> onValueChanged,
    Set<T> disabledChildren = const {},
    bool haptics = true,
    bool compact = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final modern = UiSkinTokens.of(context).modern;
    return DefaultTextStyle.merge(
      style: TextStyle(
        color: scheme.onSurface,
        fontSize: modern ? ModernTypography.pillLabel.fontSize : 14,
        height: 1.4,
        fontWeight: FontWeight.w500,
      ),
      child: AppGlassSegments<T>(
        key: key,
        groupValue: groupValue,
        children: children,
        disabledChildren: disabledChildren,
        haptics: haptics,
        compact: compact,
        onValueChanged: onValueChanged,
        foregroundColor: scheme.onSurface,
        style: _material(context, plate: true),
        pillStyle: easy.LiquidGlassSegmentedPillStyle(
          animated: !MediaQuery.disableAnimationsOf(context),
          glass: PerformanceScope.of(context).glass,
          duration: NovelMotion.enter,
          glassStyle: _material(context),
          restStyle: easy.LiquidGlassStyle(
            color: scheme.onSurface.withValues(alpha: .065),
          ),
        ),
      ),
    );
  }
}

class Atmosphere extends StatelessWidget {
  const Atmosphere({
    super.key,
    required this.child,
    this.headerBackground,
    this.shareGlass = false,
    this.archiveBackdrop = true,
  });
  final Widget child;
  final Widget? headerBackground;
  final bool shareGlass;
  final bool archiveBackdrop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tonal = theme.extension<AppTonalColors>();
    final content = headerBackground == null
        ? child
        : Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(child: headerBackground),
                ),
              ),
              child,
            ],
          );
    final background = archiveBackdrop && !UiSkinTokens.of(context).modern
        ? Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: ArchiveBackdrop(
                  filmColor: tonal?.milk ?? theme.colorScheme.surface,
                ),
              ),
              content,
            ],
          )
        : content;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: tonal != null
              ? [tonal.pageStart, tonal.pageEnd]
              : [theme.scaffoldBackgroundColor, theme.scaffoldBackgroundColor],
        ),
      ),
      child: NativeScrollEdgeGroup(
        child: shareGlass ? NativeGlassGroup(child: background) : background,
      ),
    );
  }
}

/// Route titles are centered on the navigation plane, not on the space left
/// over after the back button. Both sides reserve the wider control group.
class ArchiveHeaderBar extends StatelessWidget {
  const ArchiveHeaderBar({
    super.key,
    required this.title,
    required this.leading,
    this.collapseTitle = false,
    this.actions = const [],
  });

  final Widget title;
  final Widget leading;
  final bool collapseTitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: CustomMultiChildLayout(
      delegate: _ArchiveHeaderLayout(),
      children: [
        LayoutId(id: 'leading', child: leading),
        LayoutId(
          id: 'title',
          child: collapseTitle && UiSkinTokens.of(context).modern
              ? Opacity(
                  opacity: const Interval(.65, 1).transform(
                    context
                            .dependOnInheritedWidgetOfExactType<_HeaderGlass>()
                            ?.progress ??
                        1,
                  ),
                  child: title,
                )
              : title,
        ),
        LayoutId(
          id: 'actions',
          child: Row(mainAxisSize: MainAxisSize.min, children: actions),
        ),
      ],
    ),
  );
}

class _ArchiveHeaderLayout extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final sideConstraints = BoxConstraints(
      maxWidth: size.width / 2,
      maxHeight: size.height,
    );
    final leading = layoutChild('leading', sideConstraints);
    final actions = layoutChild('actions', sideConstraints);
    positionChild('leading', Offset(0, (size.height - leading.height) / 2));
    positionChild(
      'actions',
      Offset(size.width - actions.width, (size.height - actions.height) / 2),
    );
    final gutter = math.max(leading.width, actions.width) + 8;
    final title = layoutChild(
      'title',
      BoxConstraints(
        maxWidth: math.max(0, size.width - gutter * 2),
        maxHeight: size.height,
      ),
    );
    positionChild(
      'title',
      Offset((size.width - title.width) / 2, (size.height - title.height) / 2),
    );
  }

  @override
  bool shouldRelayout(_ArchiveHeaderLayout oldDelegate) => false;
}

/// Content may bounce under this header; its controls never join the scroll
/// viewport's transform or stretching overscroll layer.
class FrostedHeader extends StatefulWidget {
  const FrostedHeader({
    super.key,
    required this.child,
    this.blurBackground = true,
    this.extraHeight = 0,
    this.maskProgress,
  });

  static const toolbarHeight = 56.0;
  static const featherHeight = 56.0;
  static double maskProgressForOffset(double offset) {
    final travel = ((offset - 8) / 56).clamp(0.0, 1.0).toDouble();
    return travel * travel * (3 - 2 * travel);
  }

  final Widget child;
  final bool blurBackground;
  final double extraHeight;
  final double? maskProgress;

  @override
  State<FrostedHeader> createState() => _FrostedHeaderState();
}

class _HeaderGlass extends InheritedWidget {
  const _HeaderGlass(this.progress, {required super.child});
  final double progress;

  @override
  bool updateShouldNotify(_HeaderGlass oldWidget) =>
      progress != oldWidget.progress;
}

class _FrostedHeaderState extends State<FrostedHeader> {
  ScrollController? _controller;
  double _controllerProgress = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = widget.maskProgress == null
        ? PrimaryScrollController.maybeOf(context)
        : null;
    if (identical(next, _controller)) return;
    _controller?.removeListener(_scrollChanged);
    _controller = next;
    _controller?.addListener(_scrollChanged);
    _controllerProgress = _progressOf(_controller);
  }

  double _progressOf(ScrollController? controller) =>
      controller != null && controller.hasClients
      ? FrostedHeader.maskProgressForOffset(controller.offset)
      : 0;

  void _scrollChanged() {
    final next = _progressOf(_controller);
    if ((next - _controllerProgress).abs() < .002) return;
    setState(() => _controllerProgress = next);
  }

  @override
  void dispose() {
    _controller?.removeListener(_scrollChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    // 安全区可能清空 padding，但滚动后的遮罩仍需覆盖状态栏高度；
    // Insets 只约束控件位置，不裁切遮罩。
    final statusHeight = math.max(
      padding.top,
      AppWindowInsets.viewPaddingOf(context).top,
    );
    final appearance = GlassAppearance.of(context);
    final highContrast = MediaQuery.highContrastOf(context);
    final flat = UiSkinTokens.of(context).flatGlass;
    final tonal = Theme.of(context).extension<AppTonalColors>();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final headerFill =
        tonal?.pageStart ?? Theme.of(context).scaffoldBackgroundColor;
    final maskProgress = (widget.maskProgress ?? _controllerProgress)
        .clamp(0.0, 1.0)
        .toDouble();
    final showGlass = maskProgress > .001;
    // 毛玻璃底色：只压住文字可读性，真正的分隔靠模糊与底部羽化。
    final glassTint = headerFill.withValues(
      alpha: (flat ? (dark ? .88 : .86) : (dark ? .42 : .36)) * maskProgress,
    );
    final feather = flat ? 14.0 : FrostedHeader.featherHeight;
    final solidHeight =
        statusHeight + FrostedHeader.toolbarHeight + widget.extraHeight;
    final blurPlateau = solidHeight - 12;
    final sigmaScale = flat ? (widget.extraHeight > 0 ? 5.5 : 5.37) / 8 : 1.0;
    final blurSigma =
        appearance.blur * sigmaScale * maskProgress * (2 - maskProgress);
    return SizedBox(
      key: const ValueKey('frosted-navigation-plane'),
      height:
          statusHeight +
          FrostedHeader.toolbarHeight +
          widget.extraHeight +
          feather,
      child: Stack(
        children: [
          if (flat && !highContrast) ...[
            if (showGlass)
              Positioned.fill(
                child: ProgressiveBlur(
                  key: const ValueKey('header-progressive-blur'),
                  maxSigma: blurSigma,
                  plateauHeight: blurPlateau,
                  shadeOpacity: 0,
                ),
              ),
            if (showGlass)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    key: const ValueKey('header-glass-tint'),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          glassTint,
                          glassTint.withValues(
                            alpha: (dark ? .70 : .68) * maskProgress,
                          ),
                          glassTint.withValues(
                            alpha: (dark ? .26 : .24) * maskProgress,
                          ),
                          glassTint.withValues(alpha: 0),
                        ],
                        stops: const [0, .52, .8, 1],
                      ),
                    ),
                  ),
                ),
              ),
          ] else if (!highContrast && widget.blurBackground && showGlass)
            Positioned.fill(
              child: ProgressiveBlur(
                key: const ValueKey('header-progressive-blur'),
                maxSigma: blurSigma,
                plateauHeight: blurPlateau,
                shadeOpacity: DockLayout.topEdgeShadeOpacity * maskProgress,
              ),
            ),
          if (highContrast && showGlass)
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  key: const ValueKey('header-glass-tint'),
                  color: Theme.of(
                    context,
                  ).colorScheme.surface.withValues(alpha: maskProgress),
                ),
              ),
            ),
          Positioned(
            key: const ValueKey('frosted-header-controls'),
            top: statusHeight,
            left: padding.left + 24,
            right: padding.right + 24,
            height: FrostedHeader.toolbarHeight + widget.extraHeight,
            child: ControlMaterialScope.chrome(
              child: NativeGlassGroup(
                child: _HeaderGlass(
                  maskProgress,
                  child: GlassForeground(child: widget.child),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable pinned navigation plane. The blur paints after the scrollable,
/// while its feather is pointer-transparent and never covers a button's hitbox.
class GlassHeaderLayout extends StatefulWidget {
  const GlassHeaderLayout({
    super.key,
    required this.body,
    required this.header,
    this.showHeader = true,
  });

  final Widget body;
  final Widget header;
  final bool showHeader;

  @override
  State<GlassHeaderLayout> createState() => _GlassHeaderLayoutState();
}

class _GlassHeaderLayoutState extends State<GlassHeaderLayout> {
  final _maskProgress = ValueNotifier<double>(0);

  void _updateProgress(double pixels) {
    final next = FrostedHeader.maskProgressForOffset(pixels);
    if ((next - _maskProgress.value).abs() >= .004) {
      _maskProgress.value = next;
    }
  }

  bool _handleScroll(ScrollNotification notification) {
    if (notification.depth == 0 && notification.metrics.axis == Axis.vertical) {
      _updateProgress(notification.metrics.pixels);
    }
    return false;
  }

  bool _handleMetrics(ScrollMetricsNotification notification) {
    if (notification.depth == 0 && notification.metrics.axis == Axis.vertical) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _updateProgress(notification.metrics.pixels);
      });
    }
    return false;
  }

  @override
  void dispose() {
    _maskProgress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.showHeader) return widget.body;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: _handleMetrics,
      child: NotificationListener<ScrollNotification>(
        onNotification: _handleScroll,
        child: Stack(
          children: [
            Positioned.fill(child: widget.body),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ValueListenableBuilder<double>(
                valueListenable: _maskProgress,
                builder: (context, progress, _) =>
                    FrostedHeader(maskProgress: progress, child: widget.header),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A light scroll-edge treatment below the dock, not another glass plate.
/// It extends to the gesture area without adding an opaque footer or hitbox.
class DockUnderlay extends StatelessWidget {
  const DockUnderlay({super.key, this.contentHeight});
  final double? contentHeight;

  @override
  Widget build(BuildContext context) {
    final blur = GlassAppearance.of(context).blur;
    return IgnorePointer(
      child: SizedBox(
        key: const ValueKey('dock-underlay'),
        height: DockLayout.underlayExtentOf(
          context,
          contentHeight: contentHeight,
        ),
        child: ProgressiveBlur(
          maxSigma: blur,
          plateauHeight: DockLayout.bottomPaddingOf(context, viewPadding: true),
          fromBottom: true,
        ),
      ),
    );
  }
}

class NovelScrollBehavior extends MaterialScrollBehavior {
  const NovelScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => axisDirectionToAxis(details.direction) == Axis.vertical
      ? AppScrollHaptics(child: child)
      : child;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      getPlatform(context) == TargetPlatform.android
      ? const NovelAndroidScrollPhysics(
          parent: BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
        )
      : const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
}

/// Keep the accepted edge bounce, but not iOS's extra motion restart dead zone
/// and carried fling acceleration on Android. Gesture-arena touch slop stays
/// unchanged; accepted drag deltas, including tiny restarts, pass through.
class NovelAndroidScrollPhysics extends ScrollPhysics {
  const NovelAndroidScrollPhysics({super.parent});
  @override
  NovelAndroidScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      NovelAndroidScrollPhysics(parent: buildParent(ancestor));
  @override
  double? get dragStartDistanceMotionThreshold => null;
  @override
  double carriedMomentum(double existingVelocity) => 0;

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final simulation = super.createBallisticSimulation(position, velocity);
    if (simulation is! BouncingScrollSimulation ||
        position.axis != Axis.vertical ||
        position.outOfRange) {
      return simulation;
    }
    final remaining = velocity > 0
        ? position.extentAfter
        : position.extentBefore;
    const bouncingDrag = .135;
    final coastDistance = velocity.abs() / -math.log(bouncingDrag);
    if (remaining <= coastDistance) return simulation;

    final tolerance = simulation.tolerance;
    const secondsPerPixel = .025;
    final stopVelocity = tolerance.distance / secondsPerPixel;
    if (velocity.abs() < stopVelocity) return null;
    simulation.tolerance = Tolerance(
      distance: tolerance.distance,
      time: tolerance.time,
      velocity: stopVelocity,
    );
    return simulation;
  }
}

/// Foreground stays crisp; the glass material itself carries the emission.
class GlassForeground extends StatelessWidget {
  const GlassForeground({super.key, required this.child});
  final Widget child;

  static List<Shadow> shadowsOf(BuildContext context) => const [];

  @override
  Widget build(BuildContext context) => child;
}

class LiquidGlass extends StatefulWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.radius = 28,
    this.shape,
    this.padding = EdgeInsets.zero,
    this.onTap,
    this.haptic = HapticCue.action,
    this.semanticLabel,
    this.elevated = false,
    this.thickness = 20,
    this.blur,
    this.tintColor,
    this.tintOpacity,
    this.rimColor,
    this.rimDirectional = true,
    this.activation = 0,
    this.touchPosition = .5,
    this.shadowStrength = 1,
    this.preserveOptics = false,
    this.morph,
    this.transparent = false,
    this.enabled = true,
    this.headerProgress,
    this.overText = false,
  });

  final Widget child;
  final double radius;
  final ShapeBorder? shape;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final HapticCue? haptic;
  final String? semanticLabel;
  final bool elevated;
  final double thickness;
  final double? blur;
  final Color? tintColor;
  final double? tintOpacity;
  final Color? rimColor;
  final bool rimDirectional;
  final double activation;
  final double touchPosition;
  final double shadowStrength;
  final bool preserveOptics;
  final NativeGlassMorph? morph;
  final bool transparent;
  final bool enabled;
  final double? headerProgress;
  final bool overText;

  @override
  State<LiquidGlass> createState() => _LiquidGlassState();
}

class _LiquidGlassState extends State<LiquidGlass> {
  bool _pressed = false;
  bool _hovered = false;
  bool _focused = false;
  int _iconActivation = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brightness = theme.brightness;
    final dark = brightness == Brightness.dark;
    // Read only the aspects this material uses: a full MediaQuery.of would
    // rebuild every control on screen for each frame of a keyboard animation.
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final opaque = MediaQuery.highContrastOf(context) && !widget.transparent;
    final appearance = GlassAppearance.of(context);
    final overText = widget.overText && UiSkinTokens.of(context).modern;
    final tintOpacity =
        widget.tintOpacity ??
        (overText
            ? math.max(.88, appearance.opacity)
            : GlassSurfaceTokens.opacityFor(appearance.opacity));
    final tint =
        widget.tintColor ??
        GlassAppearance.tintOf(context, opacity: tintOpacity);
    final disabled = !widget.enabled;
    final progress = widget.headerProgress ?? 1.0;
    final interactive = widget.onTap != null && !disabled;
    final resolvedTint = opaque
        ? disabled
              ? Color.alphaBlend(
                  scheme.onSurface.withValues(
                    alpha: GlassSurfaceTokens.disabledFillAlpha,
                  ),
                  scheme.surface,
                )
              : scheme.surface
        : (disabled ? scheme.onSurface : tint).withValues(
            alpha: widget.transparent
                ? 0
                : disabled
                ? GlassSurfaceTokens.disabledFillAlpha
                : tintOpacity * progress,
          );
    final overlay = !interactive
        ? Colors.transparent
        : _pressed
        ? GlassSurfaceTokens.pressedOverlay(brightness)
        : _focused
        ? GlassSurfaceTokens.focusedOverlay(scheme)
        : _hovered
        ? GlassSurfaceTokens.hoveredOverlay(brightness)
        : Colors.transparent;
    final showRim =
        !widget.transparent &&
        !disabled &&
        (_focused || (!opaque && progress > 0));
    final rimColor = _focused
        ? scheme.primary.withValues(alpha: dark ? .90 : .75)
        : widget.headerProgress != null
        ? Colors.white.withValues(alpha: (dark ? .13 : .90) * progress)
        : widget.rimColor ??
              GlassSurfaceTokens.rimColor(
                brightness,
                activation: _pressed ? 1 : 0,
              );
    final rimStroke = _focused ? 1.5 : GlassSurfaceTokens.rimStrokeWidth;
    final rimFeather = _focused || widget.headerProgress != null
        ? .15
        : GlassSurfaceTokens.rimFeather;
    Widget rimAt(double radius) => CustomPaint(
      key: const ValueKey('glass-rim'),
      painter: GlassRimPainter(
        radius: radius,
        color: rimColor,
        strokeWidth: rimStroke,
        feather: rimFeather,
        directional:
            widget.rimDirectional && !_focused && widget.headerProgress == null,
        shape: widget.shape,
      ),
    );
    final morph = widget.morph;
    final rim = !showRim
        ? null
        : morph == null
        ? rimAt(widget.radius)
        : AnimatedBuilder(
            animation: morph.animation,
            builder: (_, _) =>
                rimAt(morph.resolve(morph.radius, widget.radius)),
          );
    final activation = opaque || widget.transparent || disabled
        ? 0.0
        : (widget.activation + (_pressed ? .12 : 0)).clamp(0.0, 1.0).toDouble();
    final surface = NativeBackdrop(
      bypass: widget.transparent || progress == 0,
      effect: NativeEffect.glass,
      radius: widget.radius,
      preserveOptics: widget.preserveOptics,
      morph: widget.morph,
      thickness: opaque || widget.transparent ? 0 : widget.thickness * progress,
      // Small controls transmit the already-frosted live background without
      // two additional optical-blur passes. Overlays opt into their own
      // stronger softening; the page's scroll-edge blur remains independent.
      blur: opaque || widget.transparent
          ? 0
          : widget.blur ?? (overText ? math.min(9, appearance.blur) : 0),
      refractiveIndex: widget.transparent ? 1 : GlassOptics.refractiveIndex,
      activation: activation,
      touchPosition: widget.touchPosition,
      emission: opaque || widget.transparent || disabled
          ? 0
          : progress *
                (dark ? .024 : .010) *
                (1 + .12 * math.max(widget.activation, _pressed ? 1 : 0)),
      tint: resolvedTint,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Material(
            color: Colors.transparent,
            child: Semantics(
              button: widget.onTap != null,
              enabled: interactive || disabled ? widget.enabled : null,
              label: widget.semanticLabel,
              child: InkWell(
                enableFeedback: false,
                onTap: !interactive
                    ? null
                    : () {
                        AppHaptics.play(context, widget.haptic);
                        setState(() => _iconActivation++);
                        widget.onTap!();
                      },
                onHover: !interactive
                    ? null
                    : (hovered) => setState(() => _hovered = hovered),
                onFocusChange: !interactive
                    ? null
                    : (focused) => setState(() => _focused = focused),
                onHighlightChanged: !interactive
                    ? null
                    : (pressed) => setState(() => _pressed = pressed),
                splashFactory: NoSplash.splashFactory,
                splashColor: Colors.transparent,
                highlightColor: Colors.transparent,
                hoverColor: Colors.transparent,
                focusColor: Colors.transparent,
                child: Stack(
                  fit: StackFit.passthrough,
                  children: [
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedContainer(
                          key: const ValueKey('glass-state-overlay'),
                          duration: reduceMotion
                              ? Duration.zero
                              : UiSkinTokens.of(context).modern
                              ? NovelMotion.press
                              : const Duration(milliseconds: 180),
                          curve: UiSkinTokens.of(context).modern
                              ? Curves.easeOutQuad
                              : Curves.easeOut,
                          decoration: BoxDecoration(
                            color: overlay,
                            borderRadius: BorderRadius.circular(widget.radius),
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                    Padding(
                      padding: widget.padding,
                      child: ArchiveIconContact(
                        pressed: _pressed,
                        activation: _iconActivation,
                        child: GlassForeground(child: widget.child),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (rim != null) Positioned.fill(child: IgnorePointer(child: rim)),
        ],
      ),
    );
    final shape = widget.shape;
    if (shape == null) return surface;
    return ClipPath(
      clipper: ShapeBorderClipper(shape: shape),
      child: DecoratedBox(
        decoration: ShapeDecoration(color: resolvedTint, shape: shape),
        child: surface,
      ),
    );
  }
}

/// A compact icon action with the shared hit area, semantics and app haptic.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
    this.haptic = HapticCue.action,
    this.liveGlass = true,
    this.transparent = false,
    this.pageHeight,
    this.compactMainPage = false,
    this.glassProgress,
  }) : child = null;

  /// Shares the standard hit area, glass and press response with icon actions.
  const GlassIconButton.custom({
    super.key,
    required this.child,
    required this.label,
    required this.onPressed,
    this.haptic = HapticCue.action,
    this.liveGlass = true,
    this.transparent = false,
    this.pageHeight,
    this.compactMainPage = false,
    this.glassProgress,
  }) : icon = null,
       color = null;

  final IconData? icon;
  final Widget? child;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final HapticCue? haptic;

  /// Whether to sample and refract the live background.
  ///
  /// False preserves the low-cost painted glass face used by dense book rows.
  final bool liveGlass;
  final bool transparent;
  // Kept for source compatibility; density now has an explicit main-page opt-in.
  final double? pageHeight;
  final bool compactMainPage;
  final double? glassProgress;

  @override
  Widget build(BuildContext context) {
    final compact = compactMainPage || CompactMainPageControls.of(context);
    final geometry = _compactControlGeometry(context);
    final size = compact ? Size(48, geometry.hit) : const Size.square(46);
    final floating =
        ControlMaterialScope.isChromeOf(context) &&
        liveGlass &&
        !transparent &&
        UiSkinTokens.of(context).modern &&
        !MediaQuery.highContrastOf(context);
    final header = floating
        ? context.dependOnInheritedWidgetOfExactType<_HeaderGlass>()
        : null;
    final progress = (glassProgress ?? header?.progress ?? 1.0)
        .clamp(0.0, 1.0)
        .toDouble();
    final scaleX = compact
        ? 40 / 48
        : floating
        ? 44 / 46
        : 1.0;
    final scaleY = compact ? geometry.scale : scaleX;
    final back =
        icon == CupertinoIcons.back || icon == CupertinoIcons.chevron_left;
    final foreground = onPressed == null
        ? Theme.of(context).disabledColor
        : color;
    final content = SizedBox(
      width: size.width,
      height: size.height,
      child: _unscaleCompactContent(
        compact: compact || floating,
        scaleX: scaleX,
        scaleY: scaleY,
        child:
            child ??
            (floating && back
                ? Icon(CupertinoIcons.chevron_left, size: 26, color: foreground)
                : ArchiveIcon(
                    icon,
                    size: compact ? 20 : 21,
                    color: foreground,
                  )),
      ),
    );
    final semanticLabel = appText(context, label);
    final action = Semantics(
      button: true,
      enabled: onPressed != null,
      child: Tooltip(
        message: semanticLabel,
        triggerMode: TooltipTriggerMode.manual,
        excludeFromSemantics: true,
        child: _ExpandedTapTarget(
          padding: compact ? EdgeInsets.zero : const EdgeInsets.all(1),
          onTap: onPressed,
          haptic: haptic,
          child: _scaleCompactFace(
            compact: compact || floating,
            scaleX: scaleX,
            scaleY: scaleY,
            child: liveGlass
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: floating && progress > 0 && onPressed != null
                          ? [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: .085 * progress,
                                ),
                                blurRadius: 20,
                                blurStyle: BlurStyle.outer,
                              ),
                            ]
                          : null,
                    ),
                    // 实时玻璃按矩形采样，圆形按钮首次出现时着色器可能把
                    // 圆外的采样格画成亮色楔形。外阴影留在裁剪外，只裁玻璃层。
                    child: ClipOval(
                      child: LiquidGlass(
                        headerProgress: floating ? progress : null,
                        overText: floating && header == null,
                        radius: 24,
                        elevated: false,
                        transparent: transparent,
                        enabled: onPressed != null,
                        semanticLabel: semanticLabel,
                        onTap: onPressed,
                        haptic: haptic,
                        child: content,
                      ),
                    ),
                  )
                : _PaintedIconAction(
                    size: size,
                    transparent: transparent,
                    label: semanticLabel,
                    onPressed: onPressed,
                    haptic: haptic,
                    child: content,
                  ),
          ),
        ),
      ),
    );
    return LibraryReflowPart(
      // The label and Material button action must share one boundary instead
      // of lending the label to the enclosing book-open action.
      child: liveGlass ? action : MergeSemantics(child: action),
    );
  }
}

/// Retains standard keyboard, focus and gesture-arena handling without adding a
/// live backdrop pass for every visible content-row action.
class _PaintedIconAction extends StatefulWidget {
  const _PaintedIconAction({
    required this.label,
    required this.onPressed,
    required this.haptic,
    required this.child,
    required this.size,
    this.transparent = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final HapticCue? haptic;
  final Widget child;
  final bool transparent;
  final Size size;

  @override
  State<_PaintedIconAction> createState() => _PaintedIconActionState();
}

class _PaintedIconActionState extends State<_PaintedIconAction> {
  int _iconActivation = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brightness = theme.brightness;
    final highContrast = MediaQuery.highContrastOf(context);
    final appearance = GlassAppearance.of(context);
    final enabled = widget.onPressed != null;
    final opacity = GlassSurfaceTokens.opacityFor(appearance.opacity);
    final fill = widget.transparent
        ? Colors.transparent
        : highContrast
        ? scheme.surface
        : !enabled
        ? scheme.onSurface.withValues(
            alpha: GlassSurfaceTokens.disabledFillAlpha,
          )
        : GlassAppearance.tintOf(
            context,
            opacity: opacity,
          ).withValues(alpha: opacity);
    final rim = enabled && !widget.transparent && !highContrast
        ? GlassRimPainter(
            radius: widget.size.shortestSide / 2,
            color: GlassSurfaceTokens.rimColor(brightness),
          )
        : null;
    return Semantics(
      label: widget.label,
      enabled: enabled,
      child: CustomPaint(
        foregroundPainter: rim,
        child: DecoratedBox(
          decoration: ShapeDecoration(color: fill, shape: const CircleBorder()),
          child: Material(
            type: MaterialType.transparency,
            child: IconButton(
              onPressed: !enabled
                  ? null
                  : () {
                      AppHaptics.play(context, widget.haptic);
                      setState(() => _iconActivation++);
                      widget.onPressed!();
                    },
              icon: widget.child,
              iconSize: 21,
              enableFeedback: false,
              padding: EdgeInsets.zero,
              constraints: BoxConstraints.tight(widget.size),
              visualDensity: VisualDensity.standard,
              splashColor: Colors.transparent,
              style:
                  IconButton.styleFrom(
                    fixedSize: widget.size,
                    shape: const CircleBorder(),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    animationDuration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : NovelMotion.contact,
                    splashFactory: NoSplash.splashFactory,
                  ).copyWith(
                    foregroundBuilder: (context, states, child) =>
                        ArchiveIconContact(
                          pressed: states.contains(WidgetState.pressed),
                          activation: _iconActivation,
                          child: child!,
                        ),
                    overlayColor: const WidgetStatePropertyAll(
                      Colors.transparent,
                    ),
                    side: WidgetStateProperty.resolveWith((states) {
                      if (!enabled || !states.contains(WidgetState.focused)) {
                        return BorderSide.none;
                      }
                      return BorderSide(
                        color: scheme.primary.withValues(
                          alpha: brightness == Brightness.dark ? .90 : .75,
                        ),
                        width: 1.5,
                      );
                    }),
                    backgroundColor: WidgetStateProperty.resolveWith((states) {
                      if (!enabled) return Colors.transparent;
                      if (states.contains(WidgetState.pressed)) {
                        return GlassSurfaceTokens.pressedOverlay(brightness);
                      }
                      if (states.contains(WidgetState.focused)) {
                        return GlassSurfaceTokens.focusedOverlay(scheme);
                      }
                      if (states.contains(WidgetState.hovered)) {
                        return GlassSurfaceTokens.hoveredOverlay(brightness);
                      }
                      return Colors.transparent;
                    }),
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared sizing for the detail and batch-action pair, including large text.
({bool stacked, double height, double extent}) glassActionDockGeometry(
  BuildContext context, {
  required String primary,
  required String secondary,
  bool allowStack = true,
}) {
  final media = MediaQuery.of(context);
  final width = math.min(
    DockLayout.actionMaxWidth,
    media.size.width -
        media.viewPadding.horizontal -
        DockLayout.actionSideInset * 2,
  );
  final textStyle =
      Theme.of(context).textTheme.bodyMedium ??
      DefaultTextStyle.of(context).style;
  final modern = UiSkinTokens.of(context).modern;
  final iconExtent = modern ? 25.0 : DockLayout.iconSize;
  final labelSize = modern ? 13.0 : DockLayout.labelFontSize;
  ({double width, double height}) actionSize(String text) {
    final painter = TextPainter(
      text: TextSpan(
        text: appText(context, text),
        style: textStyle.merge(
          TextStyle(fontSize: labelSize, fontWeight: FontWeight.w600),
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: media.textScaler,
    )..layout();
    final result = (
      width: painter.width + iconExtent + 37,
      height: painter.height + 24,
    );
    painter.dispose();
    return result;
  }

  final first = actionSize(primary), second = actionSize(secondary);
  final rowWidth = math.max(0.0, width - DockLayout.actionGap);
  final stacked =
      allowStack &&
      (second.width > rowWidth * 5 / 12 || first.width > rowWidth * 7 / 12);
  final actionHeight = math.max(
    modern ? 64.0 : DockLayout.heightOf(context),
    math.max(first.height, second.height),
  );
  final height = stacked
      ? actionHeight * 2 + DockLayout.actionGap
      : actionHeight;
  return (
    stacked: stacked,
    height: height,
    extent:
        height + DockLayout.bottomPaddingOf(context, viewPadding: true) + 12,
  );
}

({double face, double hit, double scale}) _compactControlGeometry(
  BuildContext context,
) {
  final face = math.max(
    40.0,
    MediaQuery.textScalerOf(context).scale(14) * 1.4 + 12,
  );
  final hit = math.max(48.0, face + 8);
  return (face: face, hit: hit, scale: face / hit);
}

// Paint only the glass face smaller; its original hit box and gesture handling
// stay intact. Counter-scaling the foreground preserves the label/icon sizes.
Widget _scaleCompactFace({
  required bool compact,
  required double scaleY,
  double scaleX = 1,
  required Widget child,
}) => compact
    ? _CompactControlFace(scaleX: scaleX, scaleY: scaleY, child: child)
    : child;

class _CompactControlFace extends StatelessWidget {
  const _CompactControlFace({
    required this.scaleX,
    required this.scaleY,
    required this.child,
  });
  final double scaleX, scaleY;
  final Widget child;

  @override
  Widget build(BuildContext context) => Transform.scale(
    scaleX: scaleX,
    scaleY: scaleY,
    transformHitTests: false,
    child: child,
  );
}

Widget _unscaleCompactContent({
  required bool compact,
  required double scaleY,
  double scaleX = 1,
  required Widget child,
}) => compact
    ? Transform.scale(scaleX: 1 / scaleX, scaleY: 1 / scaleY, child: child)
    : child;

/// 保留紧凑玻璃面的光学尺寸，同时用透明留白扩展指针区域。
/// 玻璃面内的按压仍由内层玻璃控件处理。
class _ExpandedTapTarget extends StatefulWidget {
  const _ExpandedTapTarget({
    required this.child,
    required this.onTap,
    required this.haptic,
    this.padding = EdgeInsets.zero,
    this.minWidth = 0,
  });

  final Widget child;
  final VoidCallback? onTap;
  final HapticCue? haptic;
  final EdgeInsetsGeometry padding;
  final double minWidth;

  @override
  State<_ExpandedTapTarget> createState() => _ExpandedTapTargetState();
}

class _ExpandedTapTargetState extends State<_ExpandedTapTarget> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final interactive = widget.onTap != null;
    final visual = _pressed && reduceMotion
        ? ColorFiltered(
            colorFilter: ColorFilter.mode(
              GlassSurfaceTokens.pressedOverlay(Theme.of(context).brightness),
              BlendMode.srcATop,
            ),
            child: widget.child,
          )
        : widget.child;
    final scaledVisual = AnimatedScale(
      scale: _pressed && !reduceMotion ? .985 : 1,
      duration: reduceMotion ? Duration.zero : NovelMotion.contact,
      curve: NovelMotion.settle,
      child: visual,
    );
    final paddedVisual = Padding(padding: widget.padding, child: scaledVisual);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapDown: interactive ? (_) => setState(() => _pressed = true) : null,
      onTapCancel: interactive ? () => setState(() => _pressed = false) : null,
      onTapUp: interactive
          ? (_) {
              setState(() => _pressed = false);
              AppHaptics.play(context, widget.haptic);
              widget.onTap!();
            }
          : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: widget.minWidth),
        child: Center(widthFactor: 1, heightFactor: 1, child: paddedVisual),
      ),
    );
  }
}

/// 排序列表行左侧的拖动入口，统一使用横线手柄。
class ArchiveReorderHandle extends StatelessWidget {
  const ArchiveReorderHandle({
    super.key,
    required this.index,
    required this.label,
    this.enabled = true,
    this.customSemanticsActions,
  });

  final int index;
  final String label;
  final bool enabled;
  final Map<CustomSemanticsAction, VoidCallback>? customSemanticsActions;

  @override
  Widget build(BuildContext context) => ReorderableDragStartListener(
    index: index,
    enabled: enabled,
    child: Semantics(
      label: label,
      customSemanticsActions: customSemanticsActions,
      child: const SizedBox(
        width: 44,
        height: 48,
        child: Center(
          child: ArchiveIcon(CupertinoIcons.line_horizontal_3, size: 18),
        ),
      ),
    ),
  );
}

/// 多选行共享勾选过渡。整行负责点击和语义，标记本身只绘制状态。
class ArchiveSelectionMark extends StatelessWidget {
  const ArchiveSelectionMark({
    super.key,
    required this.selected,
    this.size = 23,
    this.color,
    this.checkedIcon = CupertinoIcons.checkmark_circle_fill,
  });
  final bool selected;
  final double size;
  final Color? color;
  final IconData checkedIcon;

  @override
  Widget build(BuildContext context) {
    if (!UiSkinTokens.of(context).modern) {
      return ArchiveIcon(
        selected ? checkedIcon : CupertinoIcons.circle,
        size: size,
        color: color,
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: selected ? 1 : 0),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
      curve: Curves.fastOutSlowIn,
      builder: (context, value, child) => Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Color.lerp(
            scheme.onSurface.withValues(alpha: .12),
            scheme.primary,
            value,
          ),
        ),
        alignment: Alignment.center,
        child: ClipRect(
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: value,
            child: child,
          ),
        ),
      ),
      child: ArchiveIcon(
        CupertinoIcons.check_mark,
        color: scheme.onPrimary,
        size: 17,
        animate: false,
      ),
    );
  }
}

/// 保留小箭头的视觉尺寸，扩大触控范围，避免每行都采样背景。
class CompactRowMenuButton extends StatelessWidget {
  const CompactRowMenuButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final semanticLabel = appText(context, label);
    return Tooltip(
      message: semanticLabel,
      triggerMode: TooltipTriggerMode.manual,
      excludeFromSemantics: true,
      child: MergeSemantics(
        child: _PaintedIconAction(
          size: const Size.square(48),
          transparent: true,
          label: semanticLabel,
          onPressed: onPressed,
          haptic: HapticCue.action,
          child: ArchiveIcon(
            CupertinoIcons.chevron_down,
            size: 14,
            animate: false,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class GlassPillButton extends StatelessWidget {
  const GlassPillButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.height = 54,
    this.iconSize = 18,
    this.fontSize = 14,
    this.compactMainPage = false,
    this.tonal = false,
    this.floatingDock = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final double height, iconSize, fontSize;
  final bool compactMainPage;

  /// 极简皮肤下的次要动作：使用中性底色而不是主色填充。
  final bool tonal;

  /// 页面底部常驻操作 Dock 使用更清晰的悬浮玻璃与柔主色强调。
  final bool floatingDock;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact =
        !floatingDock &&
        (compactMainPage || CompactMainPageControls.of(context));
    final geometry = _compactControlGeometry(context);
    final scheme = theme.colorScheme;
    final action = loading ? null : onPressed;
    final modern = UiSkinTokens.of(context).modern;
    final modernDock = modern && floatingDock;
    final faceHeight = modernDock ? 64.0 : height;
    final faceIconSize = modernDock ? math.max(iconSize, 25.0) : iconSize;
    final faceFontSize = modernDock
        ? math.max(fontSize, 13.0)
        : modern && !compact
        ? math.max(fontSize, ModernTypography.buttonLabelLarge.fontSize!)
        : fontSize;
    final color = modern
        ? action == null
              ? scheme.onSurface.withValues(alpha: .38)
              : modernDock
              ? tonal
                    ? scheme.onSurface
                    : scheme.primary
              : tonal
              ? scheme.onSurface
              : scheme.onPrimary
        : (theme.extension<AppTonalColors>()?.action ?? scheme.onSurface)
              .withValues(alpha: action == null ? .45 : 1);
    final body = SizedBox(
      width: 196,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: compact ? geometry.hit : faceHeight,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: compact ? 10 : 12,
          ),
          child: _unscaleCompactContent(
            compact: compact,
            scaleY: geometry.scale,
            child: loading
                ? const SizedBox(
                    width: 128,
                    height: 18,
                    child: ExcludeSemantics(
                      child: LoadingSkeleton(
                        layout: SkeletonLayout.button,
                        label: '正在加载阅读进度',
                      ),
                    ),
                  )
                : ArchivePart(
                    start: .58,
                    end: 1,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ArchiveIcon(
                          icon,
                          size: compact ? 20 : faceIconSize,
                          color: color,
                        ),
                        const SizedBox(width: 9),
                        Flexible(
                          child: AppText(
                            label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: color,
                              fontSize: faceFontSize,
                              fontWeight: modernDock
                                  ? FontWeight.w600
                                  : modern
                                  ? FontWeight.w500
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
    final glass = LiquidGlass(
      radius: faceHeight / 2,
      thickness: modernDock ? 18 : 16,
      elevated: false,
      blur: modernDock
          ? GlassSurfaceTokens.floatingDockBlurFor(
              GlassAppearance.of(context).blur,
            )
          : math.min(9, GlassAppearance.of(context).blur),
      tintColor: modernDock
          ? tonal
                ? null
                : GlassSurfaceTokens.floatingPrimaryTint(scheme)
          : modern
          ? scheme.surfaceContainerHigh
          : null,
      enabled: action != null,
      onTap: action,
      semanticLabel: label,
      child: body,
    );
    final surface = modernDock && !MediaQuery.highContrastOf(context)
        ? DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(faceHeight / 2),
              boxShadow: GlassSurfaceTokens.floatingDockShadow(
                scheme.brightness,
              ),
            ),
            child: glass,
          )
        : glass;
    return Semantics(
      button: true,
      enabled: action != null,
      child: _scaleCompactFace(
        compact: compact,
        scaleY: geometry.scale,
        child: modern && !modernDock && !tonal
            ? Material(
                color: action == null
                    ? scheme.onSurface.withValues(
                        alpha: GlassSurfaceTokens.disabledFillAlpha,
                      )
                    : scheme.primary,
                shape: const StadiumBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: action == null
                      ? null
                      : () {
                          AppHaptics.play(context, HapticCue.action);
                          action();
                        },
                  splashFactory: NoSplash.splashFactory,
                  highlightColor: scheme.onPrimary.withValues(alpha: .14),
                  child: body,
                ),
              )
            : surface,
      ),
    );
  }
}

/// Compact secondary actions use the same material/press model, not a separate
/// stock button theme. Includes retry/reset without turning content cards glass.
class GlassTextButton extends StatelessWidget {
  const GlassTextButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.compact = false,
    this.fullWidth = false,
    this.selected,
    this.haptic = HapticCue.action,
    this.pageHeight,
    this.compactMainPage = false,
    this.confirmationColor,
    this.textOnly = false,
  });
  final Widget child;
  final VoidCallback? onPressed;
  final bool compact;
  final bool fullWidth;
  final bool? selected;
  final HapticCue? haptic;
  final double? pageHeight;
  final bool compactMainPage;
  final Color? confirmationColor;
  final bool textOnly;

  @override
  Widget build(BuildContext context) {
    final smallFace = compactMainPage || CompactMainPageControls.of(context);
    final geometry = _compactControlGeometry(context);
    final tokens = UiSkinTokens.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isSelected = selected == true;
    final labelColor = confirmationColor;
    if (labelColor != null) {
      final dark = scheme.brightness == Brightness.dark;
      return Semantics(
        button: true,
        enabled: onPressed != null,
        child: Material(
          color: tokens.modern
              ? GlassSurfaceTokens.confirmationActionFill(scheme.brightness)
              : Color.alphaBlend(
                  scheme.onSurface.withValues(alpha: dark ? .10 : .065),
                  dark ? scheme.surfaceContainerHigh : Colors.white,
                ),
          shape: tokens.modern
              ? RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(26),
                )
              : null,
          borderRadius: tokens.modern ? null : BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            enableFeedback: false,
            splashFactory: NoSplash.splashFactory,
            highlightColor: GlassSurfaceTokens.pressedOverlay(
              scheme.brightness,
            ),
            onTap: onPressed == null
                ? null
                : () {
                    AppHaptics.play(context, haptic);
                    onPressed!();
                  },
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: DefaultTextStyle.merge(
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: tokens.modern
                      ? ModernTypography.dialogAction.fontSize
                      : 17,
                  height: 1.3,
                  fontWeight: FontWeight.w500,
                  color: onPressed == null
                      ? Theme.of(context).disabledColor
                      : labelColor,
                ),
                child: child,
              ),
            ),
          ),
        ),
      );
    }
    final faceHaptic = selected != null && haptic == HapticCue.action
        ? HapticCue.selection
        : haptic;
    final foreground =
        (tokens.modern && (isSelected || textOnly)
                ? scheme.primary
                : (isSelected
                          ? Theme.of(
                              context,
                            ).extension<AppTonalColors>()?.action
                          : null) ??
                      scheme.onSurface)
            .withValues(
              alpha: onPressed == null
                  ? (tokens.modern
                        ? GlassSurfaceTokens.disabledLabelAlpha
                        : .45)
                  : 1,
            );
    final content = ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: compact ? 48 : 64,
        minHeight: smallFace
            ? geometry.hit
            : tokens.modern
            ? (compact ? 28.5 : 40)
            : 48,
      ),
      child: Padding(
        padding: tokens.modern
            ? EdgeInsets.symmetric(
                horizontal: compact ? 14 : 18,
                vertical: compact ? 5 : 8,
              )
            : EdgeInsets.symmetric(horizontal: compact ? 8 : 14, vertical: 10),
        child: Align(
          widthFactor: fullWidth ? null : 1,
          heightFactor: 1,
          child: _unscaleCompactContent(
            compact: smallFace,
            scaleY: geometry.scale,
            child: DefaultTextStyle.merge(
              style: TextStyle(
                fontSize: tokens.modern ? (compact ? 13 : 15) : 14,
                height: 1.4,
                fontWeight: FontWeight.w500,
                color: foreground,
              ),
              child: ArchivePart(
                start: .24,
                end: .88,
                travel: const Offset(0, 6),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      enabled: onPressed != null,
      selected: selected,
      child: _ExpandedTapTarget(
        // A shared vertical gutter also separates wrapped rows and consecutive
        // actions on secondary settings pages. The optical plates never touch.
        padding: EdgeInsets.symmetric(
          vertical: smallFace ? 0 : (tokens.modern && compact ? 10 : 4),
        ),
        onTap: onPressed,
        haptic: faceHaptic,
        child: _scaleCompactFace(
          compact: smallFace,
          scaleY: geometry.scale,
          child: LiquidGlass(
            radius: 22,
            elevated: false,
            thickness: tokens.modern ? 0 : 20,
            transparent: tokens.modern && textOnly,
            enabled: onPressed != null,
            tintColor: isSelected
                ? scheme.primary
                : tokens.modern
                ? scheme.surfaceContainerHigh
                : null,
            tintOpacity: isSelected
                ? UiSkinTokens.selectionFill(scheme).a
                : null,
            onTap: onPressed,
            haptic: faceHaptic,
            child: content,
          ),
        ),
      ),
    );
  }
}

/// 互斥选项的段选择器：两套皮肤都是玻璃胶囊；极简皮肤用统一的玻璃
/// 段选择器底槽，经典档案回退为一排独立玻璃胶囊。
class ArchiveSegmentedControl<T extends Object> extends StatelessWidget {
  const ArchiveSegmentedControl({
    super.key,
    required this.values,
    required this.value,
    required this.labelOf,
    required this.onChanged,
    this.keyOf,
    this.compact = false,
  });

  final List<T> values;
  final T value;
  final String Function(T value) labelOf;
  final ValueChanged<T> onChanged;
  final Key Function(T value)? keyOf;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tokens = UiSkinTokens.of(context);
    if (!tokens.modern) {
      return Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final item in values)
            GlassTextButton(
              compact: true,
              selected: item == value,
              onPressed: () => onChanged(item),
              child: AppText(labelOf(item)),
            ),
        ],
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return AppControls.segments<T>(
      context,
      groupValue: value,
      compact: compact,
      children: {
        for (final item in values)
          item: KeyedSubtree(
            key: keyOf?.call(item),
            child: AppText(
              labelOf(item),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 13 : ModernTypography.pillLabel.fontSize,
                height: 1.2,
                fontWeight: FontWeight.w500,
                color: item == value ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
          ),
      },
      onValueChanged: (next) {
        if (next == null || next == value) return;
        onChanged(next);
      },
    );
  }
}

/// 筛选类小标签：统一的中性玻璃胶囊，选中时叠一层主色淡底，
/// 避免一排排实心胶囊把页面压成按钮墙。
class ArchiveFilterChip extends StatelessWidget {
  const ArchiveFilterChip({
    super.key,
    required this.label,
    required this.onPressed,
    this.selected = false,
    this.trailing,
    this.fontSize = 13.85,
  });

  final String label;
  final VoidCallback onPressed;
  final bool selected;
  final Widget? trailing;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final tokens = UiSkinTokens.of(context);
    if (!tokens.modern) {
      return GlassTextButton(
        compact: true,
        selected: selected,
        onPressed: onPressed,
        child: AppText(label),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: selected,
      child: _ExpandedTapTarget(
        padding: const EdgeInsets.symmetric(vertical: 4),
        minWidth: 48,
        onTap: onPressed,
        haptic: HapticCue.selection,
        child: LiquidGlass(
          radius: 20,
          thickness: selected ? 10 : 0,
          blur: selected ? math.min(9, GlassAppearance.of(context).blur) : 0,
          elevated: false,
          tintColor: scheme.surfaceContainerHigh,
          onTap: onPressed,
          haptic: HapticCue.selection,
          child: AnimatedContainer(
            duration: reduceMotion ? Duration.zero : NovelMotion.contact,
            curve: NovelMotion.ease,
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: selected
                  ? UiSkinTokens.selectionFill(scheme)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: fontSize,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                    color: selected ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 3), trailing!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget sectionHeader(
  BuildContext context,
  String title,
  String subtitle, {
  required String code,
}) => ArchiveSection(title: title, subtitle: subtitle, code: code);

/// 两套皮肤的列表标题统一使用半粗体。
TextStyle appListTitleStyle(BuildContext context, {Color? color}) {
  final modern = UiSkinTokens.of(context).modern;
  return (modern
          ? ModernTypography.listTitle
          : const TextStyle(fontWeight: FontWeight.w600))
      .copyWith(color: color);
}

/// 列表行副信息。
TextStyle appListDetailStyle(BuildContext context, {Color? color}) => TextStyle(
  fontSize: 12,
  height: 1.4,
  color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
);

class ContentPanel extends StatefulWidget {
  const ContentPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth,
    this.onTap,
    this.haptic = HapticCue.action,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double? radius;
  final Color? backgroundColor;
  final Color? borderColor;
  final double? borderWidth;
  final VoidCallback? onTap;
  final HapticCue? haptic;

  @override
  State<ContentPanel> createState() => _ContentPanelState();
}

class _ContentPanelState extends State<ContentPanel> {
  bool _pressed = false;
  int _iconActivation = 0;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final tokens = UiSkinTokens.of(context);
    final radius = widget.radius ?? tokens.cardRadius;
    final borderWidth = widget.borderWidth ?? tokens.panelBorderWidth;
    final borderColor = widget.borderColor ?? tokens.panelBorder;
    final modernShape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(radius),
      side: borderWidth > 0
          ? BorderSide(color: borderColor, width: borderWidth)
          : BorderSide.none,
    );
    return AnimatedScale(
      scale: !tokens.modern && _pressed && !reduceMotion ? .975 : 1,
      duration: reduceMotion
          ? Duration.zero
          : _pressed
          ? NovelMotion.contact
          : NovelMotion.enter,
      curve: NovelMotion.settle,
      child: DecoratedBox(
        decoration: tokens.modern
            ? ShapeDecoration(
                color: widget.backgroundColor ?? tokens.panelBackground,
                shape: modernShape,
                shadows: tokens.panelShadow,
              )
            : BoxDecoration(
                color: widget.backgroundColor ?? tokens.panelBackground,
                borderRadius: BorderRadius.circular(radius),
                border: borderWidth > 0
                    ? Border.all(color: borderColor, width: borderWidth)
                    : null,
                boxShadow: tokens.panelShadow,
              ),
        child: Material(
          color: Colors.transparent,
          shape: tokens.modern
              ? modernShape.copyWith(side: BorderSide.none)
              : RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(radius),
                ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            enableFeedback: false,
            onTap: widget.onTap == null
                ? null
                : () {
                    AppHaptics.play(context, widget.haptic);
                    setState(() => _iconActivation++);
                    widget.onTap!();
                  },
            onHighlightChanged: widget.onTap == null
                ? null
                : (pressed) => setState(() => _pressed = pressed),
            splashFactory: NoSplash.splashFactory,
            highlightColor: tokens.modern
                ? GlassSurfaceTokens.pressedOverlay(
                    Theme.of(context).brightness,
                  )
                : Colors.transparent,
            child: ArchiveIconContact(
              pressed: _pressed,
              activation: _iconActivation,
              child: ArchiveRegistration(
                child: Padding(padding: widget.padding, child: widget.child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class JellyTapSurface extends StatefulWidget {
  const JellyTapSurface({
    super.key,
    this.tapKey,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.haptic = HapticCue.action,
  });

  final Widget child;
  final Key? tapKey;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final HapticCue? haptic;

  @override
  State<JellyTapSurface> createState() => _JellyTapSurfaceState();
}

class _JellyTapSurfaceState extends State<JellyTapSurface> {
  bool _pressed = false;
  bool _cancelledPress = false;
  int _iconActivation = 0;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedScale(
      scale: _pressed && !reduceMotion ? .985 : 1,
      // A scroll winning the gesture is not a released tap. Do not leave a
      // settling scale on the card while its list is already flinging.
      duration: reduceMotion || _cancelledPress
          ? Duration.zero
          : _pressed
          ? NovelMotion.contact
          : NovelMotion.enter,
      curve: NovelMotion.settle,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: widget.tapKey,
          enableFeedback: false,
          splashFactory: NoSplash.splashFactory,
          highlightColor: reduceMotion
              ? GlassSurfaceTokens.pressedOverlay(Theme.of(context).brightness)
              : Colors.transparent,
          onTapCancel: widget.onTap == null
              ? null
              : () => _cancelledPress = true,
          onHighlightChanged: widget.onTap == null
              ? null
              : (pressed) => setState(() {
                  _pressed = pressed;
                  if (pressed) _cancelledPress = false;
                }),
          onTap: widget.onTap == null
              ? null
              : () {
                  AppHaptics.play(context, widget.haptic);
                  setState(() => _iconActivation++);
                  widget.onTap!();
                },
          onLongPress: widget.onLongPress == null
              ? null
              : () {
                  AppHaptics.play(context, HapticCue.selection);
                  widget.onLongPress!();
                },
          child: ArchiveIconContact(
            pressed: _pressed,
            activation: _iconActivation,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Scope distinguishes discovery, shelf and search copies of the same book.
/// Only the tapped copy shares its identity with the destination cover.
class CoverHeroTag {
  const CoverHeroTag(this.source, this.bookId);
  final Object source;
  final int bookId;

  @override
  bool operator ==(Object other) =>
      other is CoverHeroTag &&
      identical(source, other.source) &&
      bookId == other.bookId;

  @override
  int get hashCode => Object.hash(identityHashCode(source), bookId);
}

int novelCoverDecodeWidth(double width, double pixelRatio) =>
    (width * pixelRatio).ceil().clamp(1, 1536);

class NovelCover extends StatefulWidget {
  const NovelCover(
    this.novel, {
    super.key,
    this.width = 120,
    this.height = 164,
    this.heroTag,
    this.isDetailCover = false,
    this.fadeIn = false,
  });
  final Novel novel;
  final double width;
  final double height;
  final Object? heroTag;
  final bool isDetailCover;
  final bool fadeIn;

  @override
  State<NovelCover> createState() => _NovelCoverState();
}

class _NovelCoverState extends State<NovelCover> {
  Novel get novel => widget.novel;
  double get width => widget.width;
  double get height => widget.height;
  Object? get heroTag => widget.heroTag;
  bool get isDetailCover => widget.isDetailCover;
  bool get fadeIn => widget.fadeIn;
  Object? _requestKey;
  Future<Uint8List>? _request;
  String? _coverChoice;

  @override
  void initState() {
    super.initState();
    _coverChoice = PersonalCovers.shared.choice(novel.id);
    PersonalCovers.shared.addListener(_personalCoverChanged);
  }

  void _personalCoverChanged() {
    final choice = PersonalCovers.shared.choice(novel.id);
    if (choice != _coverChoice) setState(() => _coverChoice = choice);
  }

  @override
  void didUpdateWidget(NovelCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    _coverChoice = PersonalCovers.shared.choice(novel.id);
  }

  @override
  void dispose() {
    PersonalCovers.shared.removeListener(_personalCoverChanged);
    super.dispose();
  }

  Future<Uint8List> _coverRequest(String url) {
    final source = novel.source;
    final key = (
      novel.id,
      url,
      source?.sourceKey,
      source?.bookUrl,
      source?.coverUrl,
      source?.customCoverUrl,
      PersonalCovers.shared.choice(novel.id),
      isDetailCover,
    );
    // 父级布局和其他书籍的封面通知沿用同一任务，避免反复查询磁盘缓存。
    if (_requestKey != key) {
      _requestKey = key;
      _request = novelCoverBytes(novel, preferBookCache: !isDetailCover);
    }
    return _request!;
  }

  @override
  Widget build(BuildContext context) => _buildCover(context);

  Widget _buildCover(BuildContext context) {
    final cover = _visual();
    Widget warning(Widget child) =>
        LocalBookImportWarningCover(book: novel, width: width, child: child);
    if (heroTag == null || MediaQuery.disableAnimationsOf(context)) {
      return warning(cover);
    }
    return warning(
      Hero(
        tag: heroTag!,
        transitionOnUserGestures: true,
        createRectTween: (begin, end) => PaperCoverRectTween.toHero(
          context: context,
          begin: begin,
          end: end,
          returning: !isDetailCover,
        ),
        flightShuttleBuilder: (context, animation, direction, from, to) {
          final pushing = direction == HeroFlightDirection.push;
          // Hero builds the shuttle before the destination has laid out. Both
          // cover faces already carry their explicit width in their container.
          double endpointWidth(BuildContext endpoint) {
            final hero = endpoint.widget;
            final face = hero is Hero ? hero.child : null;
            return face is Container
                ? face.constraints?.maxWidth ?? width
                : width;
          }

          final flightWidth = math.max(
            width,
            math.max(endpointWidth(from), endpointWidth(to)),
          );
          return PaperCoverFlight(
            key: ValueKey('cover-flight-${novel.id}'),
            animation:
                ModalRoute.of(
                  direction == HeroFlightDirection.push ? to : from,
                )?.animation ??
                animation,
            imageProvider: switch (peekNovelCover(novel)) {
              final bytes? => ResizeImage.resizeIfNeeded(
                novelCoverDecodeWidth(
                  flightWidth,
                  MediaQuery.devicePixelRatioOf(context),
                ),
                null,
                MemoryImage(bytes),
              ),
              null => null,
            },
            faceSize: Size(width, height),
            beginPlane: PaperCoverPlane.fromHero(pushing ? from : to),
            endPlane: PaperCoverPlane.fromHero(pushing ? to : from),
            beginOcclusion: PaperCoverPlane.occlusionFromHero(
              pushing ? from : to,
            ),
            endOcclusion: PaperCoverPlane.occlusionFromHero(
              pushing ? to : from,
            ),
            backingColor: novelCoverUrl(novel) == null
                ? accent
                : Theme.of(context).colorScheme.surface,
            child: FittedBox(
              fit: BoxFit.fill,
              child: _visual(recordArrival: false),
            ),
          );
        },
        child: cover,
      ),
    );
  }

  Widget _visual({bool clip = true, bool recordArrival = true}) {
    final fallback = _DefaultNovelCover(
      novel: novel,
      width: width,
      height: height,
    );
    final url = novelCoverUrl(novel);
    final face = url == null || url.isEmpty
        ? fallback
        : Builder(
            builder: (context) {
              final placeholder = ColoredBox(
                color: Theme.of(context).colorScheme.surface,
                child: const LoadingSkeleton(
                  layout: SkeletonLayout.cover,
                  label: '正在载入封面',
                ),
              );
              return FutureBuilder<Uint8List>(
                key: ValueKey((novel.id, url)),
                future: _coverRequest(url),
                initialData: peekNovelCover(novel),
                builder: (context, snapshot) {
                  final bytes = snapshot.data;
                  if (bytes == null) {
                    return snapshot.hasError ? fallback : placeholder;
                  }
                  return Image.memory(
                    bytes,
                    key: ValueKey(('book-cover', novel.id, url)),
                    cacheWidth: novelCoverDecodeWidth(
                      width,
                      MediaQuery.devicePixelRatioOf(context),
                    ),
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (context, error, stack) => fallback,
                    frameBuilder: (context, child, frame, synchronous) =>
                        CoverArrival(
                          bytes: bytes,
                          ready: frame != null,
                          placeholder: placeholder,
                          recordArrival: recordArrival,
                          fade: fadeIn,
                          animateUpdates: !isDetailCover,
                          // Transparent PNGs keep the same substrate when the
                          // skeleton leaves; only the decorative bones vanish.
                          child: ColoredBox(
                            color: Theme.of(context).colorScheme.surface,
                            child: child,
                          ),
                        ),
                  );
                },
              );
            },
          );
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: accent,
        borderRadius: BorderRadius.circular(
          clip ? ArchiveDesign.coverRadius : 0,
        ),
      ),
      child: RepaintBoundary(
        child: !clip
            ? face
            : ClipRRect(
                borderRadius: BorderRadius.circular(ArchiveDesign.coverRadius),
                child: face,
              ),
      ),
    );
  }
}

class _DefaultNovelCover extends StatelessWidget {
  const _DefaultNovelCover({
    required this.novel,
    required this.width,
    required this.height,
  });

  final Novel novel;
  final double width;
  final double height;

  static const _palettes = <(Color, Color, Color)>[
    (Color(0xFF183A37), Color(0xFF2D5D57), Color(0xFFE8C88A)),
    (Color(0xFF26324A), Color(0xFF44566F), Color(0xFFE4C28B)),
    (Color(0xFF4A2C2A), Color(0xFF7B4B43), Color(0xFFF0D3A3)),
    (Color(0xFF3C2A4D), Color(0xFF65517A), Color(0xFFE7C6A6)),
    (Color(0xFF1F3B4D), Color(0xFF396678), Color(0xFFE7C88C)),
    (Color(0xFF403622), Color(0xFF6B5B37), Color(0xFFF1D9A2)),
    (Color(0xFF2D4231), Color(0xFF4F6A4C), Color(0xFFE8D5A4)),
    (Color(0xFF44333A), Color(0xFF6C4E56), Color(0xFFF0CDAA)),
  ];

  static int _seed(Novel novel) {
    var hash = 0x811c9dc5;
    for (final unit in '${novel.title}\u0000${novel.author}'.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  @override
  Widget build(BuildContext context) {
    final palette = _palettes[_seed(novel) % _palettes.length];
    final title = novel.title.trim();
    final initial = title.isEmpty
        ? '文'
        : String.fromCharCode(title.runes.first);
    final light = const Color(0xFFF9F6EF);
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [palette.$1, palette.$2],
            ),
          ),
        ),
        Positioned(
          top: -width * .13,
          right: -width * .05,
          child: ExcludeSemantics(
            child: AppText(
              initial,
              textScaler: TextScaler.noScaling,
              maxLines: 1,
              style: TextStyle(
                color: palette.$3.withValues(alpha: .22),
                fontSize: width * .74,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
          ),
        ),
        Positioned(
          left: width * .11,
          top: height * .12,
          child: Container(
            width: width * .2,
            height: 2,
            color: palette.$3.withValues(alpha: .9),
          ),
        ),
        Positioned(
          left: width * .11,
          right: width * .11,
          bottom: height * .11,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText(
                novel.title,
                // This is printed cover artwork; the adjacent book title still
                // follows the reader's accessibility text scale.
                textScaler: TextScaler.noScaling,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: light,
                  fontWeight: FontWeight.w700,
                  fontSize: width * .145,
                  height: 1.25,
                ),
              ),
              if (novel.author.trim().isNotEmpty) ...[
                SizedBox(height: width * .06),
                AppText(
                  novel.author,
                  textScaler: TextScaler.noScaling,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: light.withValues(alpha: .72),
                    fontSize: width * .078,
                    height: 1.2,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Consistent recovery/empty states use the same typography, spacing and glass
/// action as the rest of the app, rather than unrelated stock dialog styles.
class ContentNotice extends StatelessWidget {
  const ContentNotice({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.onRetry,
    this.actionLabel = '重试',
    this.secondaryAction,
  });
  final IconData icon;
  final String title;
  final String? message;
  final VoidCallback? onRetry;
  final String actionLabel;
  final Widget? secondaryAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final modern = UiSkinTokens.of(context).modern;
    final inSheet =
        context.findAncestorWidgetOfExactType<ArchiveSheetNavigator>() != null;
    return LayoutBuilder(
      builder: (context, constraints) {
        // 固定 180 高度的空态容器里，极简皮肤要压缩图标与间距，避免按钮被裁切。
        final compact =
            modern &&
            constraints.hasBoundedHeight &&
            constraints.maxHeight < 220;
        final badge = compact ? 48.0 : 64.0;
        return Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(compact ? 16 : 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (modern)
                  Container(
                    width: badge,
                    height: badge,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(
                        alpha: Theme.of(context).brightness == Brightness.dark
                            ? .18
                            : .10,
                      ),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: ArchiveIcon(
                      icon,
                      size: compact ? 22 : 26,
                      color: scheme.primary,
                    ),
                  )
                else
                  ArchiveIcon(
                    icon,
                    ambient: true,
                    size: 34,
                    color: scheme.onSurfaceVariant,
                  ),
                SizedBox(height: compact ? 12 : (modern ? 18 : 16)),
                AppText(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: compact ? 15 : (modern ? 16 : 17),
                    height: 1.4,
                    fontWeight: modern ? FontWeight.w500 : FontWeight.w600,
                  ),
                ),
                if (message != null) ...[
                  SizedBox(height: compact ? 5 : 8),
                  AppText(
                    message!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: compact ? 12 : 13,
                      height: compact ? 1.5 : 1.6,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (onRetry != null) ...[
                  SizedBox(height: compact ? 10 : 16),
                  GlassTextButton(
                    fullWidth: inSheet,
                    onPressed: onRetry,
                    child: AppText(actionLabel),
                  ),
                ],
                ?secondaryAction,
              ],
            ),
          ),
        );
      },
    );
  }
}

PageRoute<T> softRoute<T>(
  Widget page, {
  bool reduceMotion = false,
  bool paperFlight = false,
  bool modern = false,
  RouteSettings? settings,
}) => _NovelPageRoute<T>(
  page: page,
  reduceMotion: reduceMotion,
  paperFlight: paperFlight,
  modern: modern,
  settings: settings,
);

class _NovelPageRoute<T> extends CupertinoPageRoute<T> {
  _NovelPageRoute({
    required Widget page,
    required this.reduceMotion,
    required this.paperFlight,
    required this.modern,
    super.settings,
  }) : super(builder: (_) => RepaintBoundary(child: page));

  final bool reduceMotion;
  final bool paperFlight;
  final bool modern;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (!modern || reduceMotion) {
      return super.buildTransitions(
        context,
        animation,
        secondaryAnimation,
        child,
      );
    }
    // 保留 Cupertino 的边缘返回手势。常规页面单独处理下层视差和压暗。
    final active =
        UiSkinTokens.of(context).modern &&
        !MediaQuery.disableAnimationsOf(context);
    final direction = Directionality.of(context) == TextDirection.ltr
        ? 1.0
        : -1.0;
    final behind = active ? secondaryAnimation.value : 0.0;
    final radius = active && !paperFlight
        ? 61.2 * (1 - animation.value).clamp(0.0, .25) * 4
        : 0.0;
    return super.buildTransitions(
      context,
      animation,
      active ? kAlwaysDismissedAnimation : secondaryAnimation,
      FractionalTranslation(
        translation: Offset(-.25 * direction * behind, 0),
        child: ClipRSuperellipse(
          clipBehavior: radius == 0 ? Clip.none : Clip.antiAlias,
          borderRadius: BorderRadiusDirectional.horizontal(
            start: Radius.circular(radius),
          ).resolve(Directionality.of(context)),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: .55 * behind),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => RouteIdentity(
    route: this,
    child: super.buildPage(context, animation, secondaryAnimation),
  );

  @override
  Duration get transitionDuration => reduceMotion
      ? Duration.zero
      : paperFlight
      ? NovelMotion.coverFlight
      : modern
      ? NovelMotion.pageIn
      : NovelMotion.enter;

  @override
  Duration get reverseTransitionDuration => reduceMotion
      ? Duration.zero
      : paperFlight
      ? NovelMotion.coverReturn
      : modern
      ? NovelMotion.pageOut
      : NovelMotion.exit;
}

enum ArchiveSheetSize { small, medium, large }

class ArchiveSheetHeading extends StatelessWidget {
  const ArchiveSheetHeading({
    super.key,
    required this.title,
    required this.code,
    this.actions = const [],
  });

  final String title, code;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final detail = ArchiveSheetNavigator.isDetail(context);
    return Row(
      children: [
        if (detail)
          GlassIconButton(
            icon: CupertinoIcons.chevron_back,
            label: '返回上一级',
            onPressed: () => Navigator.maybePop(context),
          ),
        Expanded(
          child: ArchiveSection(
            title: title,
            code: code,
            centeredTitle: detail,
          ),
        ),
        ...actions,
      ],
    );
  }
}

class ArchiveSheetLayout extends StatelessWidget {
  const ArchiveSheetLayout({
    super.key,
    required this.title,
    required this.code,
    required this.body,
    this.actions = const [],
  });

  final String title, code;
  final Widget body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
          child: ArchiveSheetHeading(
            title: title,
            code: code,
            actions: actions,
          ),
        ),
        Flexible(child: body),
      ],
    );
  }
}

class ArchiveSheetNavigator extends StatefulWidget {
  const ArchiveSheetNavigator({
    super.key,
    required this.child,
    required this.reduceMotion,
  });
  final Widget child;
  final bool reduceMotion;

  static bool isDetail(BuildContext context) =>
      context.findAncestorWidgetOfExactType<_SheetDetail>() != null;

  static void finish<T>(BuildContext context, T result) {
    final detail = context.findAncestorWidgetOfExactType<_SheetDetail>();
    if (detail == null) {
      Navigator.pop(context, result);
    } else {
      detail.finish(result);
    }
  }

  @override
  State<ArchiveSheetNavigator> createState() => _ArchiveSheetNavigatorState();
}

class _SheetDetail extends StatelessWidget {
  const _SheetDetail({required this.finish, required this.builder});
  final ValueChanged<Object?> finish;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) => Builder(builder: builder);
}

class _ArchiveSheetNavigatorState extends State<ArchiveSheetNavigator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
  }

  Widget? _detail;
  VoidCallback? _cancel;

  Future<T?> open<T>(WidgetBuilder builder) async {
    if (_detail != null) return null;
    final route = ModalRoute.of(context)!;
    final focus = FocusManager.instance.primaryFocus;
    focus?.unfocus();
    final completer = Completer<T?>();
    T? result;
    final entry = LocalHistoryEntry(
      onRemove: () {
        if (!completer.isCompleted) completer.complete(result);
      },
    );
    _cancel = () {
      if (!completer.isCompleted) completer.complete(null);
    };
    route.addLocalHistoryEntry(entry);
    setState(() {
      _detail = _SheetDetail(
        builder: builder,
        finish: (value) {
          if (completer.isCompleted) return;
          result = value as T?;
          entry.remove();
        },
      );
    });
    if (widget.reduceMotion) {
      _motion.value = 1;
    } else {
      _motion.forward();
    }
    final value = await completer.future;
    if (!mounted) return null;
    if (!widget.reduceMotion) {
      try {
        await _motion.reverse().orCancel;
      } on TickerCanceled {
        return null;
      }
    }
    _cancel = null;
    if (widget.reduceMotion) _motion.value = 0;
    setState(() => _detail = null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          route.isCurrent &&
          focus?.context != null &&
          focus!.canRequestFocus) {
        focus.requestFocus();
      }
    });
    return value;
  }

  @override
  void dispose() {
    _cancel?.call();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = _detail != null;
    final content = AnimatedBuilder(
      animation: _motion,
      child: widget.child,
      builder: (context, child) {
        final progress = Curves.easeOutCubic.transform(_motion.value);
        return ClipRect(
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              Visibility(
                visible: !active || !_motion.isCompleted,
                maintainState: true,
                child: IgnorePointer(
                  ignoring: active,
                  child: FractionalTranslation(
                    translation: Offset(-progress, 0),
                    child: child,
                  ),
                ),
              ),
              if (active)
                IgnorePointer(
                  ignoring: !_motion.isCompleted,
                  child: FractionalTranslation(
                    translation: Offset(1 - progress, 0),
                    child: _detail,
                  ),
                ),
            ],
          ),
        );
      },
    );
    if (widget.reduceMotion) return content;
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      alignment: Alignment.topCenter,
      curve: Curves.easeOutCubic,
      child: content,
    );
  }
}

Future<T?> showJellySheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  String barrierLabel = '关闭弹层',
  ArchiveSheetSize? size,
  bool secondary = false,
  bool navigable = false,
  bool reduceMotion = false,
  bool guardDragDismiss = false,

  /// 贴底通栏弹出，不套 App 的玻璃卡片、不加拖拽把手。
  /// 用于书源自己带完整界面的网页弹层（段评、活动页等）。
  bool flush = false,
  bool confirmation = false,
  ValueListenable<bool>? previewing,
  double? heightFactor,
  double? maxWidth,
  double? maxHeight,
  Widget Function(Widget)? surfaceWrapper,
  Rect? anchor,
  BuildContext? sourceContext,
}) {
  if (!context.mounted) return Future<T?>.value();
  if (secondary) {
    final host = context.findAncestorStateOfType<_ArchiveSheetNavigatorState>();
    if (host != null) return host.open<T>(builder);
  }
  final calm = reduceMotion || MediaQuery.disableAnimationsOf(context);
  return _showGlassOverlay<T>(
    context: context,
    builder: size == null && !navigable
        ? builder
        : (_) => ArchiveSheetNavigator(
            reduceMotion: calm,
            child: Builder(builder: builder),
          ),
    barrierLabel: barrierLabel,
    reduceMotion: reduceMotion,
    kind: GlassOverlayKind.sheet,
    guardDragDismiss: guardDragDismiss,
    confirmation: confirmation,
    flush: flush,
    previewing: previewing,
    heightFactor: size == ArchiveSheetSize.large ? .85 : heightFactor,
    maxWidth: size == null ? maxWidth : 720,
    maxHeight: maxHeight,
    surfaceWrapper: surfaceWrapper,
    anchor: anchor,
    sourceContext: sourceContext,
    sheetSize: size,
  );
}

/// The trigger holds its layout slot while its material stretches into the
/// route. Restore it after the reverse transition, never behind a second lens.
class GlassMenuAnchor extends StatefulWidget {
  const GlassMenuAnchor({super.key, required this.child});
  final Widget child;

  @override
  State<GlassMenuAnchor> createState() => _GlassMenuAnchorState();
}

class _GlassMenuAnchorState extends State<GlassMenuAnchor> {
  bool open = false;

  void setOpen(bool value) {
    if (mounted && open != value) setState(() => open = value);
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: open,
    child: ExcludeSemantics(
      excluding: open,
      child: Opacity(opacity: open ? 0 : 1, child: widget.child),
    ),
  );
}

final _activeGlassOverlays = Expando<bool>('active-glass-overlay');

GlassMenuSource? _captureGlassSource(
  BuildContext context,
  NavigatorState navigator,
) {
  GlassMenuSource? source;
  void capture(Element element) {
    if (source != null) return;
    final widget = element.widget;
    if (widget is LiquidGlass) {
      RenderBox? sourceBox;
      void findSurface(Element candidate) {
        if (sourceBox != null) return;
        if (candidate.widget is NativeBackdrop) {
          final render = candidate.findRenderObject();
          if (render is RenderBox && render.attached && render.hasSize) {
            sourceBox = render;
          }
        }
        if (sourceBox == null) candidate.visitChildElements(findSurface);
      }

      element.visitChildElements(findSurface);
      final compactFace = element
          .findAncestorWidgetOfExactType<_CompactControlFace>();
      final foreground = Padding(padding: widget.padding, child: widget.child);
      source = GlassMenuSource(
        box: sourceBox,
        radius: widget.radius,
        thickness: widget.thickness,
        blur: widget.blur ?? 0,
        foreground: InheritedTheme.capture(from: element, to: navigator.context)
            .wrap(
              compactFace == null
                  ? foreground
                  : Transform.scale(
                      scaleX: compactFace.scaleX,
                      scaleY: compactFace.scaleY,
                      child: foreground,
                    ),
            ),
      );
      return;
    }
    element.visitChildElements(capture);
  }

  capture(context as Element);
  return source;
}

Future<T?> showGlassMenu<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool reduceMotion = false,
  bool preferBelow = false,
}) async {
  if (!context.mounted) return null;
  if (_activeGlassOverlays[context] == true) return null;
  final owner = context.findAncestorStateOfType<_GlassMenuAnchorState>();
  if (owner?.open ?? false) return null;
  final navigator = Navigator.of(context);
  final box = context.findRenderObject();
  final overlay = navigator.overlay?.context.findRenderObject();
  if (box is! RenderBox ||
      overlay is! RenderBox ||
      !box.attached ||
      !box.hasSize ||
      box.size.isEmpty) {
    return null;
  }
  final appearance = GlassAppearance.of(context);
  final source = _captureGlassSource(context, navigator);
  final sourceBox = source?.box ?? box;
  final route = _GlassOverlayRoute<T>(
    modern: UiSkinTokens.of(context).modern,
    dark: Theme.of(context).brightness == Brightness.dark,
    builder: builder,
    reduceMotion: reduceMotion || MediaQuery.disableAnimationsOf(context),
    appearance: appearance,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    kind: GlassOverlayKind.menu,
    preferBelow: preferBelow,
    // Layout, stretching and hit testing all use the owning Overlay's space.
    // A global offset is wrong for an inset/scaled/nested Navigator.
    anchor: MatrixUtils.transformRect(
      sourceBox.getTransformTo(overlay),
      Offset.zero & sourceBox.size,
    ),
    source: source,
  );
  owner?.setOpen(true);
  _activeGlassOverlays[context] = true;
  try {
    FocusManager.instance.primaryFocus?.unfocus();
    final result = await navigator.push<T>(route);
    await route.completed;
    return result;
  } finally {
    _activeGlassOverlays[context] = false;
    owner?.setOpen(false);
  }
}

Future<T?> _showGlassOverlay<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  required String barrierLabel,
  required bool reduceMotion,
  required GlassOverlayKind kind,
  bool guardDragDismiss = false,
  bool flush = false,
  bool confirmation = false,
  Rect? anchor,
  BuildContext? sourceContext,
  ValueListenable<bool>? previewing,
  double? heightFactor,
  double? maxWidth,
  double? maxHeight,
  Widget Function(Widget)? surfaceWrapper,
  ArchiveSheetSize? sheetSize,
}) async {
  if (!context.mounted) return null;
  if (_activeGlassOverlays[context] == true) return null;
  final navigator = Navigator.of(context);
  final sourceBox = sourceContext?.findRenderObject();
  final source = sourceContext == null
      ? null
      : _captureGlassSource(sourceContext, navigator);
  final owner = sourceContext?.findAncestorStateOfType<_GlassMenuAnchorState>();
  final parent = ModalRoute.of(context);
  // 固定高度表单共用三档。二级面板留出上一级的边缘，短内容仍按需收缩。
  var extent = heightFactor;
  if (sheetSize == null &&
      extent != null &&
      !flush &&
      anchor == null &&
      !confirmation &&
      previewing == null) {
    extent = extent <= .6
        ? .6
        : extent <= .76
        ? .66
        : .88;
    if (parent is _GlassOverlayRoute && parent.heightFactor != null) {
      extent = math.min(extent, math.max(.56, parent.heightFactor! - .04));
    }
  }
  final route = _GlassOverlayRoute<T>(
    modern: UiSkinTokens.of(context).modern,
    dark: Theme.of(context).brightness == Brightness.dark,
    builder: builder,
    kind: kind,
    barrierLabel: barrierLabel,
    anchor: anchor,
    anchorBox: sourceBox is RenderBox && sourceBox.attached && sourceBox.hasSize
        ? sourceBox
        : null,
    source: source,
    reduceMotion: reduceMotion || MediaQuery.disableAnimationsOf(context),
    appearance: GlassAppearance.of(context),
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    previewing: previewing,
    heightFactor: extent,
    sheetSize: sheetSize,
    maxWidth: maxWidth,
    maxHeight: maxHeight,
    surfaceWrapper: surfaceWrapper,
    guardDragDismiss: guardDragDismiss,
    confirmation: confirmation,
    flush: flush,
  );
  _activeGlassOverlays[context] = true;
  owner?.setOpen(true);
  try {
    FocusManager.instance.primaryFocus?.unfocus();
    final result = await navigator.push<T>(route);
    // Do not reflow/load the obscured page during the reverse animation.
    await route.completed;
    return result;
  } finally {
    _activeGlassOverlays[context] = false;
    owner?.setOpen(false);
  }
}

class GlassOverlaySurface extends StatefulWidget {
  const GlassOverlaySurface({
    super.key,
    required this.child,
    this.preserveOptics = false,
    this.morph,
    this.transparent = false,
    this.menu = false,
    this.attached = false,
    this.confirmation = false,
    this.frozen = false,
  });
  final Widget child;
  final bool preserveOptics;
  final NativeGlassMorph? morph;
  final bool transparent;

  /// Drops the backdrop pass while window insets animate. The tint plane keeps
  /// the same silhouette, so the panel only loses its refraction for the
  /// keyboard's few hundred milliseconds instead of re-running the shader on
  /// every one of those frames.
  final bool confirmation;
  final bool menu, attached;
  final bool frozen;

  @override
  State<GlassOverlaySurface> createState() => _GlassOverlaySurfaceState();
}

class _GlassOverlaySurfaceState extends State<GlassOverlaySurface> {
  // Keep the active slider/gesture state when switching between the filtered
  // surface and its transparent preview, including lightweight renderers.
  final _contentKey = GlobalKey();
  @override
  Widget build(BuildContext context) {
    final content = KeyedSubtree(key: _contentKey, child: widget.child);
    final tokens = UiSkinTokens.of(context);
    if (tokens.modern && (widget.menu || widget.attached)) {
      final wide = MediaQuery.sizeOf(context).width > 600;
      final radius = widget.attached
          ? BorderRadius.vertical(top: Radius.circular(tokens.sheetRadius))
          : BorderRadius.circular(
              widget.menu || wide ? tokens.menuRadius : tokens.dialogRadius,
            );
      return Material(
        color: Theme.of(context).colorScheme.surface,
        shape: RoundedSuperellipseBorder(borderRadius: radius),
        clipBehavior: Clip.antiAlias,
        child: content,
      );
    }
    if (widget.confirmation) {
      final scheme = Theme.of(context).colorScheme;
      if (tokens.modern) {
        final appearance = GlassAppearance.of(context);
        final wide = MediaQuery.sizeOf(context).width > 600;
        final radius = wide ? tokens.menuRadius : tokens.dialogRadius;
        final shape = RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(radius),
        );
        final brightness = Theme.of(context).brightness;
        return LiquidGlass(
          transparent: widget.transparent,
          radius: radius,
          shape: shape,
          thickness: widget.frozen ? 0 : 32,
          blur: widget.frozen
              ? 0
              : GlassSurfaceTokens.confirmationBlurFor(appearance.blur),
          tintOpacity: GlassSurfaceTokens.confirmationOpacityFor(
            appearance.opacity,
          ),
          tintColor: GlassSurfaceTokens.confirmationTint(brightness),
          rimColor: GlassSurfaceTokens.confirmationRimColor(brightness),
          rimDirectional: false,
          elevated: false,
          preserveOptics: widget.preserveOptics,
          child: content,
        );
      }
      return Material(
        color: scheme.brightness == Brightness.light
            ? Colors.white
            : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(tokens.dialogRadius),
        clipBehavior: Clip.antiAlias,
        child: content,
      );
    }
    return LiquidGlass(
      transparent: widget.transparent,
      radius: 28,
      // A frozen surface renders the tint plane alone: no backdrop sampling,
      // no refraction shader, same outline and the same foreground.
      thickness: widget.frozen ? 0 : 20,
      elevated: false,
      preserveOptics: widget.preserveOptics,
      morph: widget.morph,
      // Panels contain several labels: soften the underlying text/controls so
      // they do not read as a second, stationary set of foreground glyphs.
      // The shared tint/opacity stays untouched; navigation keeps its clear core.
      blur: widget.frozen ? 0 : math.min(12, GlassAppearance.of(context).blur),
      child: content,
    );
  }
}

/// The keyboard's window-inset animation re-lays out the sheet on every frame.
/// Hold full optics back for the duration of that movement and restore them
/// once the insets settle, so one animation costs one material instead of one
/// material per frame.
class KeyboardOpticsFreeze extends StatefulWidget {
  const KeyboardOpticsFreeze({
    super.key,
    required this.builder,
    this.child,
    this.settle = const Duration(milliseconds: 140),
  });

  final Widget Function(BuildContext context, bool frozen, Widget? child)
  builder;
  final Widget? child;

  /// Inset updates stop arriving before the IME finishes drawing its own
  /// transition; wait a beat so the optics do not flap between values.
  final Duration settle;

  @override
  State<KeyboardOpticsFreeze> createState() => _KeyboardOpticsFreezeState();
}

class _KeyboardOpticsFreezeState extends State<KeyboardOpticsFreeze> {
  /// A candidate bar or toolbar nudging the inset by a few points is not worth
  /// dropping the material for; only a real keyboard movement is.
  static const _significant = 40.0;

  double? _inset;
  bool _frozen = false;
  Timer? _restore;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final previous = _inset;
    if (previous == inset) return;
    _inset = inset;
    // The first sighting is the sheet's resting state, not a transition.
    if (previous == null) return;
    if ((inset - previous).abs() < _significant && !_frozen) return;
    // This element rebuilds right after didChangeDependencies, so the flag
    // needs no extra setState; only the restore is asynchronous.
    _frozen = true;
    _restore?.cancel();
    _restore = Timer(widget.settle, () {
      if (mounted) setState(() => _frozen = false);
    });
  }

  @override
  void dispose() {
    _restore?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _frozen, widget.child);
}

class GlassMenuSource {
  const GlassMenuSource({
    required this.foreground,
    this.radius = 24,
    this.thickness = 20,
    this.blur = 0,
    this.box,
  });
  final Widget foreground;
  final double radius;
  final double thickness;
  final double blur;
  final RenderBox? box;
}

/// Both the route and rendering fixtures use this same material/content split.
class GlassMenuSurface extends StatelessWidget {
  const GlassMenuSurface({
    super.key,
    required this.animation,
    required this.anchor,
    required this.child,
    this.source,
    this.reduceMotion = false,
  });
  final Animation<double> animation;
  final Rect anchor;
  final Widget child;
  final GlassMenuSource? source;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final reduced = reduceMotion || MediaQuery.disableAnimationsOf(context);
    return GlassOverlaySurface(
      menu: true,
      preserveOptics: true,
      morph: reduced
          ? null
          : NativeGlassMorph(
              animation: animation,
              radius: source?.radius ?? 24,
              thickness: source?.thickness ?? 20,
              blur: source?.blur ?? 0,
            ),
      child: reduced
          ? child
          : GlassMenuContents(
              animation: animation,
              sourceSize: anchor.size,
              sourceRadius: source?.radius ?? 24,
              source: source?.foreground ?? const SizedBox.shrink(),
              child: ArchiveMotionScope(animation: animation, child: child),
            ),
    );
  }
}

class GlassMenuItem extends StatelessWidget {
  const GlassMenuItem({
    super.key,
    required this.label,
    required this.onPressed,
    this.selected = false,
    this.order = 0,
    this.icon,
  });
  final String label;
  final VoidCallback onPressed;
  final bool selected;
  final int order;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final modern = UiSkinTokens.of(context).modern;
    final scheme = Theme.of(context).colorScheme;
    final foreground = selected
        ? (modern ? scheme.primary : scheme.surface)
        : scheme.onSurface;
    return Semantics(
      selected: selected,
      child: JellyTapSurface(
        onTap: onPressed,
        haptic: HapticCue.selection,
        child: GlassForeground(
          child: ArchivePart(
            start: .06 + order.clamp(0, 8) * .025,
            end: .62 + order.clamp(0, 8) * .025,
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: selected && !modern
                    ? scheme.onSurface.withValues(alpha: .9)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(
                  modern ? 18 : ArchiveDesign.panelRadius,
                ),
              ),
              child: Row(
                children: [
                  if (icon != null)
                    ArchiveIcon(icon, size: 20, color: foreground)
                  else if (!modern)
                    ExcludeSemantics(
                      child: SizedBox(
                        width: 3,
                        height: 3,
                        child: ColoredBox(
                          color: selected
                              ? Theme.of(context).colorScheme.surface
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (icon != null || !modern)
                    SizedBox(width: icon == null ? 10 : 14),
                  Expanded(
                    child: AppText(
                      label,
                      style: TextStyle(
                        color: foreground,
                        fontSize: modern
                            ? ModernTypography.menuItem.fontSize
                            : 14,
                        fontWeight: !modern && selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (selected)
                    ArchiveIcon(
                      CupertinoIcons.check_mark,
                      size: 17,
                      color: foreground,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassOverlayRoute<T> extends PopupRoute<T>
    with AppHapticModalBarrier<T> {
  final bool modern, dark;
  _GlassOverlayRoute({
    required this.modern,
    required this.dark,
    required this.builder,
    required this.kind,
    this.barrierLabel = '关闭弹层',
    required this.reduceMotion,
    required this.appearance,
    required this.themes,
    this.anchor,
    this.anchorBox,
    this.source,
    this.previewing,
    this.heightFactor,
    this.maxWidth,
    this.maxHeight,
    this.sheetSize,
    this.surfaceWrapper,
    this.preferBelow = false,
    this.guardDragDismiss = false,
    this.confirmation = false,
    this.flush = false,
  });
  final WidgetBuilder builder;
  final GlassOverlayKind kind;
  @override
  final String barrierLabel;
  final bool reduceMotion;
  final GlassAppearance appearance;
  final CapturedThemes themes;
  final Rect? anchor;
  final RenderBox? anchorBox;
  final GlassMenuSource? source;
  final ValueListenable<bool>? previewing;
  final double? heightFactor;
  final double? maxWidth;
  final double? maxHeight;
  final ArchiveSheetSize? sheetSize;
  final Widget Function(Widget)? surfaceWrapper;
  final bool preferBelow;
  final bool guardDragDismiss;

  /// 贴底通栏：跳过玻璃卡片外壳与拖拽把手，宽度取满、底边对齐屏幕。
  final bool flush;
  final bool confirmation;

  @override
  void install() {
    super.install();
    previewing?.addListener(changedInternalState);
  }

  @override
  void dispose() {
    previewing?.removeListener(changedInternalState);
    super.dispose();
  }

  @override
  Duration get transitionDuration => reduceMotion
      ? Duration.zero
      : modern && kind == GlassOverlayKind.menu
      ? NovelMotion.menuIn
      : NovelMotion.enter;
  @override
  Duration get reverseTransitionDuration => reduceMotion
      ? Duration.zero
      : modern && kind == GlassOverlayKind.menu
      ? NovelMotion.menuOut
      : NovelMotion.exit;

  bool get _springSheet =>
      modern &&
      kind == GlassOverlayKind.sheet &&
      anchor == null &&
      anchorBox == null &&
      !flush &&
      !reduceMotion;

  @override
  Simulation? createSimulation({required bool forward}) {
    if (!_springSheet) return super.createSimulation(forward: forward);
    return SpringSimulation(
      forward ? NovelMotion.panelExpand : NovelMotion.panelCollapse,
      controller!.value,
      forward ? 1 : 0,
      0,
      snapToEnd: true,
      tolerance: const Tolerance(distance: .001, velocity: .05),
    );
  }

  @override
  bool get barrierDismissible => true;
  @override
  Color get barrierColor {
    if (previewing?.value ?? false) return Colors.transparent;
    final menu = kind == GlassOverlayKind.menu;
    if (modern) {
      return Colors.black.withValues(
        alpha: dark
            ? .60
            : menu
            ? .30
            : .20,
      );
    }
    return menu
        ? Colors.transparent
        : Colors.black.withValues(alpha: confirmation ? .24 : .16);
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final overlay =
        navigator!.overlay!.context.findRenderObject()! as RenderBox;
    final trigger = anchorBox;
    final origin = trigger != null && trigger.attached && trigger.hasSize
        ? MatrixUtils.transformRect(
            trigger.getTransformTo(overlay),
            Offset.zero & trigger.size,
          )
        : anchor;
    final dockSheet =
        kind == GlassOverlayKind.sheet && origin != null && source != null;
    // 只有明确指定高度的长表单贴底，锚定面板和透明预览仍保持悬浮。
    final attached =
        modern &&
        !confirmation &&
        !flush &&
        heightFactor != null &&
        origin == null &&
        previewing == null;
    final sheetContent = ArchiveMotionScope(
      animation: animation,
      enabled: !reduceMotion,
      child: Builder(builder: builder),
    );
    final material = GlassOverlayTransition(
      springSheet: _springSheet,
      animation: animation,
      kind: dockSheet ? GlassOverlayKind.menu : kind,
      reduceMotion: reduceMotion,
      anchor: origin,
      coordinateSpace: overlay,
      child: kind == GlassOverlayKind.sheet
          ? flush
                // 书源网页自带整套界面：只保留贴底通栏与顶部圆角，
                // 不再叠 App 的玻璃卡片、拖拽把手和侧边留白。
                ? ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(18),
                    ),
                    child: sheetContent,
                  )
                : _GlassSheet(
                    attached: attached,
                    confirmation: confirmation,
                    reduceMotion: reduceMotion,
                    guardDragDismiss: guardDragDismiss,
                    previewing: previewing,
                    animation: animation,
                    anchor: dockSheet ? origin : null,
                    source: dockSheet ? source : null,
                    child: sheetContent,
                  )
          : GlassMenuSurface(
              animation: animation,
              anchor: origin!,
              source: source,
              reduceMotion: reduceMotion,
              child: SingleChildScrollView(
                primary: false,
                padding: const EdgeInsets.all(8),
                child: ArchiveMotionScope(
                  animation: animation,
                  enabled: !reduceMotion,
                  child: Builder(builder: builder),
                ),
              ),
            ),
    );
    final surface = surfaceWrapper?.call(material) ?? material;
    return themes.wrap(
      GlassAppearance(
        blur: appearance.blur,
        opacity: appearance.opacity,
        child: Material(
          type: MaterialType.transparency,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final media = MediaQuery.of(context);
              final safe = _popupSafeRect(overlay, constraints.biggest, media);
              if (kind == GlassOverlayKind.menu) {
                return CustomSingleChildLayout(
                  delegate: _GlassMenuPlacement(
                    origin!,
                    safe,
                    preferBelow,
                    modern,
                  ),
                  child: surface,
                );
              }
              if (flush) {
                final height = math.min(
                  900.0,
                  constraints.maxHeight * (heightFactor ?? .8),
                );
                return Stack(
                  children: [
                    Positioned(
                      left: safe.left,
                      bottom: 0,
                      width: safe.width,
                      height: height,
                      child: surface,
                    ),
                  ],
                );
              }
              final phoneDialog = modern && confirmation && safe.width <= 600;
              final width = math.min(
                maxWidth ??
                    (attached
                        ? 640.0
                        : phoneDialog
                        ? 369.2
                        : 440.0),
                math.max(0.0, safe.width - (attached ? 0 : 24)),
              );
              final bottomGap = dockSheet || attached
                  ? 0.0
                  : origin != null
                  ? 8.0
                  : phoneDialog
                  ? math.min(16.0, safe.height * .04)
                  : 10.0;
              final bottomInset = attached ? media.padding.bottom : 0.0;
              final sheetBottom = math.min(
                dockSheet ? origin.bottom : origin?.top ?? safe.bottom,
                safe.bottom,
              );
              // The keyboard drives a window-inset animation that re-runs this
              // build every frame. Size the panel from the calm rect and only
              // move it: an expanded text field then keeps its box, so its text
              // is never re-laid out mid-flight, and the glass surface never
              // re-rasterises at a new size on the way up.
              final calm = media.viewInsets == EdgeInsets.zero
                  ? safe
                  : _popupSafeRect(
                      overlay,
                      constraints.biggest,
                      media.copyWith(viewInsets: EdgeInsets.zero),
                    );
              final calmBottom = math.min(
                dockSheet ? origin.bottom : origin?.top ?? calm.bottom,
                calm.bottom,
              );
              final available = math.min(switch (sheetSize) {
                ArchiveSheetSize.small => constraints.maxHeight * .45,
                ArchiveSheetSize.medium => constraints.maxHeight * .65,
                _ => maxHeight ?? double.infinity,
              }, math.max(0.0, calmBottom - calm.top - 22));
              // Same panel, displaced instead of reshaped: the keyboard only
              // takes room away when the panel would run past the top edge.
              final panelHeight = math.min(
                heightFactor == null
                    ? available
                    : math.min(760.0, available * heightFactor!),
                math.max(
                  0.0,
                  sheetBottom - calm.top - (modern ? bottomGap : 0),
                ),
              );
              return Stack(
                children: [
                  Positioned(
                    left: safe.center.dx - width / 2,
                    bottom:
                        math.max(
                          0,
                          constraints.maxHeight - sheetBottom - bottomInset,
                        ) +
                        bottomGap,
                    width: width,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: panelHeight + bottomInset,
                      ),
                      child: heightFactor == null
                          ? surface
                          : SizedBox(
                              height: panelHeight + bottomInset,
                              child: surface,
                            ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// Window insets are expressed in view coordinates, not an inset Navigator's
// local coordinates. Intersect once; do not add keyboard + bottom safe area.
Rect _popupSafeRect(RenderBox overlay, Size size, MediaQueryData media) {
  final padding = media.padding;
  final keyboard = media.viewInsets;
  final left = math.max(padding.left, keyboard.left);
  final top = math.max(padding.top, keyboard.top);
  final global = Rect.fromLTRB(
    left,
    top,
    math.max(left, media.size.width - math.max(padding.right, keyboard.right)),
    math.max(
      top,
      media.size.height - math.max(padding.bottom, keyboard.bottom),
    ),
  );
  final inverse = Matrix4.tryInvert(overlay.getTransformTo(null));
  final local = inverse == null
      ? Rect.zero
      : MatrixUtils.transformRect(inverse, global);
  final clipped = local.intersect(Offset.zero & size);
  if (clipped.width >= 0 && clipped.height >= 0) return clipped;
  return Rect.fromLTWH(
    local.left.clamp(0, size.width),
    local.top.clamp(0, size.height),
    0,
    0,
  );
}

class _GlassMenuPlacement extends SingleChildLayoutDelegate {
  _GlassMenuPlacement(this.anchor, this.safe, this.preferBelow, this.modern);
  final bool modern;
  final Rect anchor;
  final Rect safe;
  final bool preferBelow;
  Rect get available => Rect.fromLTWH(
    safe.left + math.min(12, safe.width / 2),
    math.min(safe.top + math.min(12, safe.height / 2), math.max(0, anchor.top)),
    math.max(0, safe.width - 24),
    math.max(0, safe.height - 24),
  );
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        minWidth: math.min(modern ? 200 : 248, available.width),
        maxWidth: math.min(modern ? 288 : 248, available.width),
        maxHeight: available.height,
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final area = available;
    final x = (anchor.right - childSize.width).clamp(
      area.left,
      math.max(area.left, area.right - childSize.width),
    );
    final below = preferBelow ? anchor.bottom + 8 : anchor.top;
    final y = below + childSize.height <= area.bottom
        ? below
        : (preferBelow ? anchor.top - 8 : anchor.bottom) - childSize.height;
    return Offset(
      x.toDouble(),
      y.clamp(area.top, math.max(area.top, area.bottom - childSize.height)),
    );
  }

  @override
  bool shouldRelayout(_GlassMenuPlacement oldDelegate) =>
      modern != oldDelegate.modern ||
      anchor != oldDelegate.anchor ||
      safe != oldDelegate.safe ||
      preferBelow != oldDelegate.preferBelow;
}

class _GlassSheet extends StatefulWidget {
  final bool confirmation;
  final bool attached;
  const _GlassSheet({
    required this.attached,
    required this.confirmation,
    required this.child,
    required this.reduceMotion,
    this.guardDragDismiss = false,
    this.previewing,
    this.animation,
    this.anchor,
    this.source,
  });
  final Widget child;
  final bool reduceMotion;
  final bool guardDragDismiss;
  final ValueListenable<bool>? previewing;
  final Animation<double>? animation;
  final Rect? anchor;
  final GlassMenuSource? source;
  @override
  State<_GlassSheet> createState() => _GlassSheetState();
}

class _GlassSheetState extends State<_GlassSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drag = AnimationController.unbounded(
    vsync: this,
  );
  final _surfaceKey = GlobalKey();
  bool _cancelled = false;
  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  void _restore() {
    if (widget.reduceMotion || MediaQuery.disableAnimationsOf(context)) {
      _drag.value = 0;
    } else {
      _drag.animateTo(0, duration: NovelMotion.enter, curve: NovelMotion.ease);
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _cancelled = false,
    onPointerCancel: (_) => _cancelled = true,
    child: GestureDetector(
      onVerticalDragStart: (_) => _drag.stop(),
      onVerticalDragUpdate: (details) =>
          _drag.value = math.max(0, _drag.value + details.delta.dy),
      onVerticalDragEnd: (details) {
        if (_cancelled) {
          _restore();
          return;
        }
        final box =
            _surfaceKey.currentContext!.findRenderObject()! as RenderBox;
        if ((details.primaryVelocity ?? 0) > 550 ||
            _drag.value > box.size.height * .24) {
          AppHaptics.play(context, HapticCue.action);
          if (ModalRoute.of(context)?.willHandlePopInternally == true) {
            _restore();
            Navigator.of(context).maybePop();
          } else if (widget.guardDragDismiss) {
            // Editors opt in without changing existing sheets' drag contract.
            if (ModalRoute.of(context)?.popDisposition ==
                RoutePopDisposition.doNotPop) {
              _restore();
            }
            Navigator.of(context).maybePop();
          } else {
            Navigator.of(context).pop();
          }
        } else {
          _restore();
        }
      },
      onVerticalDragCancel: _restore,
      child: AnimatedBuilder(
        animation: _drag,
        child: RepaintBoundary(
          child: KeyboardOpticsFreeze(
            child: _contents(context),
            builder: (context, frozen, child) => ValueListenableBuilder<bool>(
              valueListenable:
                  widget.previewing ?? const AlwaysStoppedAnimation(false),
              builder: (context, previewing, child) {
                return GlassOverlaySurface(
                  key: _surfaceKey,
                  attached: widget.attached,
                  confirmation: widget.confirmation,
                  transparent: previewing,
                  frozen: frozen || ModalRoute.isCurrentOf(context) == false,
                  preserveOptics: widget.source != null,
                  morph:
                      widget.source == null ||
                          widget.reduceMotion ||
                          MediaQuery.disableAnimationsOf(context)
                      ? null
                      : NativeGlassMorph(
                          animation: widget.animation!,
                          radius: widget.source!.radius,
                          thickness: widget.source!.thickness,
                          blur: widget.source!.blur,
                        ),
                  child: child!,
                );
              },
              child: child,
            ),
          ),
        ),
        builder: (context, child) => Transform.translate(
          key: const ValueKey('glass-sheet-drag'),
          offset: Offset(0, _drag.value),
          child: child,
        ),
      ),
    ),
  );

  Widget _contents(BuildContext context) {
    if (widget.confirmation) return widget.child;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 12),
        ValueListenableBuilder<bool>(
          valueListenable:
              widget.previewing ?? const AlwaysStoppedAnimation(false),
          builder: (context, previewing, child) =>
              Opacity(opacity: previewing ? 0 : 1, child: child),
          child: Container(
            width: UiSkinTokens.of(context).modern ? 45 : 32,
            height: UiSkinTokens.of(context).modern ? 4 : 3,
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: .18),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Flexible(child: widget.child),
        if (widget.attached)
          SizedBox(height: MediaQuery.paddingOf(context).bottom),
      ],
    );
    if (widget.source == null ||
        widget.reduceMotion ||
        MediaQuery.disableAnimationsOf(context)) {
      return content;
    }
    return GlassMenuContents(
      animation: widget.animation!,
      sourceSize: widget.anchor!.size,
      sourceRadius: widget.source!.radius,
      source: widget.source!.foreground,
      child: content,
    );
  }
}
