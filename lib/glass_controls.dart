import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart' as easy;
import 'app_haptics.dart';
import 'glass_palette.dart';
import 'modern_theme.dart';
import 'motion_ui.dart';
import 'ui_skin.dart';

/// App adapters add controlled values, disabled states and accessibility to the
/// package's own glass controls; the package still owns touch and lens motion.
class AppGlassSwitch extends StatefulWidget {
  const AppGlassSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.activeColor,
    required this.inactiveColor,
    required this.thumbColor,
    required this.style,
    required this.reduceMotion,
    this.haptics = true,
  });
  final bool value, reduceMotion, haptics;
  final FutureOr<void> Function(bool)? onChanged;
  final Color activeColor, inactiveColor, thumbColor;
  final easy.LiquidGlassStyle style;
  @override
  State<AppGlassSwitch> createState() => _AppGlassSwitchState();
}

class _AppGlassSwitchState extends State<AppGlassSwitch> {
  bool? _pending;
  int _request = 0;
  bool get _value => _pending ?? widget.value;
  Future<void> _change(bool value) async {
    final action = widget.onChanged;
    if (action == null || value == _value) return;
    if (widget.haptics) AppHaptics.play(context, HapticCue.selection);
    final request = ++_request;
    setState(() => _pending = value);
    try {
      await action(value);
    } finally {
      if (mounted && request == _request) setState(() => _pending = null);
    }
  }

  void _released(PointerEvent _) {
    // A cancelled save can finish while the package still lets the finger own
    // the thumb. Reconcile the controlled value after it releases that ownership.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onChanged != null;
    return Semantics(
      toggled: _value,
      enabled: enabled,
      onTap: enabled ? () => _change(!_value) : null,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.space): () {
            if (enabled) _change(!_value);
          },
          const SingleActivator(LogicalKeyboardKey.enter): () {
            if (enabled) _change(!_value);
          },
        },
        child: Focus(
          canRequestFocus: enabled,
          child: IgnorePointer(
            ignoring: !enabled,
            child: ExcludeSemantics(
              child: Listener(
                onPointerUp: _released,
                onPointerCancel: _released,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: enabled ? () => _change(!_value) : null,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: easy.LiquidGlassSwitch(
                      value: _value,
                      enableHaptics: false,
                      horizontalDragOnly: true,
                      onChanged: _change,
                      activeColor: enabled
                          ? widget.activeColor
                          : widget.activeColor.withValues(alpha: .4),
                      inactiveColor: enabled
                          ? widget.inactiveColor
                          : widget.inactiveColor.withValues(alpha: .5),
                      thumbColor: enabled
                          ? widget.thumbColor
                          : widget.thumbColor.withValues(alpha: .55),
                      style: widget.style,
                      layout: UiSkinTokens.of(context).modern
                          ? const easy.LiquidGlassSwitchLayout(
                              width: 52,
                              height: 32,
                              padding: 3,
                              thumbWidth: 26,
                              thumbHeight: 26,
                              expandedThumbWidth: 30,
                              expandedThumbHeight: 30,
                              pinchedHeight: 25,
                            )
                          : const easy.LiquidGlassSwitchLayout().scaled(.9),
                      reserveSwellRoom: true,
                      reduceMotion: widget.reduceMotion,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AppGlassSlider extends StatefulWidget {
  const AppGlassSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.haptics = true,
    this.compact = false,
    required this.activeColor,
    required this.inactiveColor,
    required this.thumbColor,
    required this.style,
    required this.reduceMotion,
  });
  final double value, min, max;
  final int? divisions;
  final bool haptics;
  final bool compact;
  final ValueChanged<double>? onChanged, onChangeStart, onChangeEnd;
  final Color activeColor, inactiveColor, thumbColor;
  final easy.LiquidGlassStyle style;
  final bool reduceMotion;
  @override
  State<AppGlassSlider> createState() => _AppGlassSliderState();
}

class _AppGlassSliderState extends State<AppGlassSlider> {
  late double _draft = widget.value;
  bool _dragging = false;
  bool _changedInGesture = false;
  double _quantize(double value) {
    final span = widget.max - widget.min;
    final steps = widget.divisions;
    if (steps != null && steps > 0 && span > 0) {
      value =
          widget.min +
          ((value - widget.min) / span * steps).round() / steps * span;
    }
    return value.clamp(widget.min, widget.max);
  }

  void _change(double value) {
    final next = _quantize(value);
    if (next == _draft) return;
    final span = widget.max - widget.min;
    final steps = widget.divisions ?? 20;
    if (widget.haptics && span > 0) {
      final previousTick = ((_draft - widget.min) / span * steps).round();
      final nextTick = ((next - widget.min) / span * steps).round();
      if (next == widget.min || next == widget.max) {
        AppHaptics.play(context, HapticCue.boundary);
      } else if (!_changedInGesture || nextTick != previousTick) {
        AppHaptics.play(context, HapticCue.detent);
      }
    }
    _changedInGesture = true;
    setState(() => _draft = next);
    widget.onChanged?.call(next);
  }

  void _start(double _) {
    _dragging = true;
    _changedInGesture = false;
    widget.onChangeStart?.call(_draft);
  }

  void _end(double value) {
    final next = _quantize(value);
    _change(next);
    setState(() => _dragging = false);
    widget.onChangeEnd?.call(next);
  }

  void _adjust(double direction) {
    if (widget.onChanged == null) return;
    _start(_draft);
    _change(_adjusted(direction));
    _end(_draft);
  }

  double _adjusted(double direction) => _quantize(
    _draft + (widget.max - widget.min) / (widget.divisions ?? 20) * direction,
  );

  @override
  void didUpdateWidget(AppGlassSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dragging) _draft = _quantize(widget.value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onChanged != null;
    final span = widget.max - widget.min;
    String percent(double value) =>
        '${(span > 0 ? (value - widget.min) / span * 100 : 0).round()}%';
    return Semantics(
      slider: true,
      enabled: enabled,
      value: percent(_draft),
      increasedValue: enabled && _draft < widget.max
          ? percent(_adjusted(1))
          : null,
      decreasedValue: enabled && _draft > widget.min
          ? percent(_adjusted(-1))
          : null,
      onIncrease: enabled && _draft < widget.max ? () => _adjust(1) : null,
      onDecrease: enabled && _draft > widget.min ? () => _adjust(-1) : null,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              _adjust(1),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () => _adjust(1),
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              _adjust(-1),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
              _adjust(-1),
        },
        child: Focus(
          canRequestFocus: enabled,
          child: IgnorePointer(
            ignoring: !enabled,
            child: ExcludeSemantics(
              child: LayoutBuilder(
                builder: (context, constraints) => easy.LiquidGlassSlider(
                  value: _draft,
                  enableHaptics: false,
                  horizontalDragOnly: true,
                  minimumValue: widget.min,
                  maximumValue: widget.max,
                  onChanged: _change,
                  onChangeStart: _start,
                  onChangeEnd: _end,
                  width: constraints.maxWidth,
                  height: widget.compact ? 48 : 52,
                  minimumTouchHeight: 48,
                  layout: UiSkinTokens.of(context).modern
                      ? const easy.LiquidGlassSliderLayout(
                          trackHeight: 4,
                          thumbWidth: 20,
                          thumbHeight: 20,
                          liftedThumbWidth: 23,
                          liftedThumbHeight: 23,
                          horizontalInset: 12,
                        )
                      : widget.compact
                      ? const easy.LiquidGlassSliderLayout(
                          thumbWidth: 24,
                          thumbHeight: 24,
                          liftedThumbWidth: 36,
                          liftedThumbHeight: 36,
                          horizontalInset: 8,
                        )
                      : const easy.LiquidGlassSliderLayout(),
                  motion: widget.compact || UiSkinTokens.of(context).modern
                      ? const easy.LiquidGlassLensMotionSpec(maxDeformation: 0)
                      : const easy.LiquidGlassLensMotionSpec(),
                  activeColor: enabled
                      ? widget.activeColor
                      : widget.activeColor.withValues(alpha: .4),
                  inactiveColor: widget.inactiveColor,
                  thumbColor: enabled
                      ? widget.thumbColor
                      : widget.thumbColor.withValues(alpha: .55),
                  style: widget.style,
                  reduceMotion: widget.reduceMotion,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AppGlassSegments<T extends Object> extends StatelessWidget {
  const AppGlassSegments({
    super.key,
    required this.groupValue,
    required this.children,
    required this.onValueChanged,
    required this.style,
    required this.pillStyle,
    required this.foregroundColor,
    this.disabledChildren = const {},
    this.haptics = true,
    this.compact = false,
  });
  final T? groupValue;
  final bool haptics;
  final bool compact;
  final Map<T, Widget> children;
  final ValueChanged<T?> onValueChanged;
  final Set<T> disabledChildren;
  final easy.LiquidGlassStyle style;
  final easy.LiquidGlassSegmentedPillStyle pillStyle;
  final Color foregroundColor;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final keys = children.keys.toList();
      final labels = [
        for (final child in children.values)
          child is Text ? child.data ?? '' : '',
      ];
      final textOnly = children.values.every((child) => child is Text);
      final modern = UiSkinTokens.of(context).modern;
      final fontSize = modern
          ? (compact ? 13.0 : ModernTypography.pillLabel.fontSize!)
          : (compact ? 12.5 : 14.0);
      final textStyle = DefaultTextStyle.of(context).style.copyWith(
        fontSize: fontSize,
        height: compact ? 1.2 : 1.4,
        color: foregroundColor,
      );
      // Reserve the package pill's complete bulge, including two-item selectors.
      final growth = pillStyle.growHeight;
      final gutter = math
          .max(
            4.0,
            (growth * (constraints.maxWidth - 8) / (2 * keys.length * 40) - 4) /
                (1 + growth / (keys.length * 40)),
          )
          .ceilToDouble();
      final width = math.max(1.0, constraints.maxWidth - gutter * 2);
      final cellWidth = math.max(1.0, (width - 8) / keys.length);
      var height = compact ? 38.0 : 48.0;
      for (final label in labels) {
        final painter = TextPainter(
          text: TextSpan(text: label, style: textStyle),
          textScaler: MediaQuery.textScalerOf(context),
          textDirection: Directionality.of(context),
        )..layout(maxWidth: cellWidth);
        height = math.max(height, painter.height + 12);
        painter.dispose();
      }
      return _GlassSegmentTapSurface(
        padding: EdgeInsets.symmetric(
          horizontal: gutter,
          vertical: compact ? 5 : 4,
        ),
        onTapAt: keys.every(disabledChildren.contains)
            ? null
            : (position) {
                final localX = (position.dx - gutter).clamp(0.0, width);
                final index = ((localX - 4) / cellWidth).floor().clamp(
                  0,
                  keys.length - 1,
                );
                if (!disabledChildren.contains(keys[index]) &&
                    keys[index] != groupValue) {
                  if (haptics) {
                    AppHaptics.play(context, HapticCue.selection);
                  }
                  onValueChanged(keys[index]);
                }
              },
        child: easy.LiquidGlassSegmented(
          segments: labels,
          selectedIndex: math.max(
            0,
            keys.indexWhere((key) => key == groupValue),
          ),
          disabledIndices: {
            for (var index = 0; index < keys.length; index++)
              if (disabledChildren.contains(keys[index])) index,
          },
          onChanged: (index) {
            if (!disabledChildren.contains(keys[index])) {
              if (haptics && keys[index] != groupValue) {
                AppHaptics.play(context, HapticCue.selection);
              }
              onValueChanged(keys[index]);
            }
          },
          width: width,
          height: height,
          style: style,
          pillStyle: pillStyle,
          labelStyle: easy.LiquidGlassSegmentedLabelStyle(
            selectedColor: foregroundColor,
            unselectedColor: foregroundColor.withValues(alpha: .72),
            fontSize: fontSize,
          ),
          segmentBuilder: textOnly
              ? null
              : (context, index, selected, color) => children[keys[index]]!,
        ),
      );
    },
  );
}

class _GlassSegmentTapSurface extends StatefulWidget {
  const _GlassSegmentTapSurface({
    required this.child,
    required this.onTapAt,
    required this.padding,
  });

  final Widget child;
  final ValueChanged<Offset>? onTapAt;
  final EdgeInsetsGeometry padding;

  @override
  State<_GlassSegmentTapSurface> createState() =>
      _GlassSegmentTapSurfaceState();
}

class _GlassSegmentTapSurfaceState extends State<_GlassSegmentTapSurface> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final visual = _pressed && reduceMotion
        ? ColorFiltered(
            colorFilter: ColorFilter.mode(
              GlassSurfaceTokens.pressedOverlay(Theme.of(context).brightness),
              BlendMode.srcATop,
            ),
            child: widget.child,
          )
        : widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapDown: widget.onTapAt == null
          ? null
          : (_) => setState(() => _pressed = true),
      onTapCancel: widget.onTapAt == null
          ? null
          : () => setState(() => _pressed = false),
      onTapUp: widget.onTapAt == null
          ? null
          : (details) {
              setState(() => _pressed = false);
              widget.onTapAt!(details.localPosition);
            },
      child: AnimatedScale(
        scale: _pressed && !reduceMotion ? .985 : 1,
        duration: reduceMotion ? Duration.zero : NovelMotion.contact,
        curve: NovelMotion.settle,
        child: Padding(padding: widget.padding, child: visual),
      ),
    );
  }
}
