import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_search_field.dart';
import 'app_ui.dart';
import 'glass_palette.dart';
import 'ui_skin.dart';
import 'feature_pages.dart';

class ArchiveSearchPage extends StatefulWidget {
  const ArchiveSearchPage({
    super.key,
    required this.title,
    required this.code,
    required this.controller,
    required this.hint,
    required this.onChanged,
    required this.status,
    required this.child,
    this.inputKey,
    this.actions = const [],
    this.dock,
    this.reduceMotion = false,
    this.lockSearch = false,
    this.showSearch = true,
    this.showStatus = false,
  });

  final String title, code, hint;
  final TextEditingController controller;
  final Key? inputKey;
  final ValueChanged<String> onChanged;
  final List<Widget> actions;
  final Widget status, child;
  final Widget? dock;
  final bool reduceMotion, lockSearch, showSearch, showStatus;

  static const _searchFieldHeight = 46.0;
  static const _searchStatusHeight = 46.0;
  static const _searchStatusGap = 4.0;
  static const _searchBottomGap = 6.0;
  static const _searchBodyHeight =
      _searchFieldHeight +
      _searchStatusGap +
      _searchStatusHeight +
      _searchBottomGap;
  static const _searchBodyHeightWithoutStatus =
      _searchFieldHeight + _searchBottomGap;

  static EdgeInsets listPadding(
    BuildContext context, {
    bool hasDock = true,
    bool hasSearch = true,
    bool hasStatus = false,
  }) {
    final page = featurePadding(context);
    return EdgeInsets.fromLTRB(
      page.left,
      hasSearch
          ? page.top +
                (hasStatus ? _searchBodyHeight : _searchBodyHeightWithoutStatus)
          : page.top,
      page.right,
      hasDock && MediaQuery.viewInsetsOf(context).bottom == 0
          ? MediaQuery.viewPaddingOf(context).bottom +
                ArchiveActionDock.height +
                32
          : page.bottom,
    );
  }

  @override
  State<ArchiveSearchPage> createState() => _ArchiveSearchPageState();
}

class _ArchiveSearchPageState extends State<ArchiveSearchPage>
    with SingleTickerProviderStateMixin {
  static const _collapseDistance = 68.0;
  double _lastOffset = 0;
  double _reverseTravel = 0;
  bool _revealed = false;
  final _focus = FocusNode();
  final _scrollController = ScrollController();
  late final AnimationController _fold;

  @override
  void initState() {
    super.initState();
    _fold = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _scrollController.addListener(_syncFold);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_syncFold);
    _scrollController.dispose();
    _fold.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _setFold(double value) {
    final next = value.clamp(0.0, 1.0).toDouble();
    if (next == _fold.value) return;
    _fold.value = next;
  }

  void _syncFold() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final offset = position.extentBefore;
    final delta = offset - _lastOffset;
    _lastOffset = offset;
    if (widget.lockSearch || _focus.hasFocus) return;
    if (offset <= 0) {
      _revealed = false;
      _reverseTravel = 0;
      _fold.stop();
      _setFold(0);
      return;
    }
    if (position.outOfRange) return;
    if (!UiSkinTokens.of(context).modern) {
      _fold.stop();
      _setFold(offset / _collapseDistance);
      return;
    }
    // 反向滚动看累计位移，不要求长列表先回到页首。
    if (delta < 0) {
      _reverseTravel -= delta;
      if (!_revealed && _reverseTravel >= 24) {
        _revealed = true;
        _animateFold(0);
        return;
      }
    } else if (delta > 0) {
      _reverseTravel = 0;
      if (_revealed) {
        _revealed = false;
        _fold.stop();
      }
      _setFold(_fold.value + delta / _collapseDistance);
      return;
    }
    if (!_revealed && offset < _collapseDistance) {
      _setFold(offset / _collapseDistance);
    }
  }

  TickerFuture _animateFold(double target) {
    return _fold.animateTo(
      target,
      duration: widget.reduceMotion || MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  void _expand() {
    _revealed = UiSkinTokens.of(context).modern;
    _reverseTravel = 0;
    final animation = _animateFold(0);
    if (!_revealed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
      return;
    }
    animation.then((_) {
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _fold.value == 0) _focus.requestFocus();
      });
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  bool _scroll(ScrollNotification event) {
    if (event.depth != 0 ||
        event.metrics.axis != Axis.vertical ||
        !widget.showSearch) {
      return false;
    }
    if (event is ScrollStartNotification && event.dragDetails != null) {
      _focus.unfocus();
    } else if (event is ScrollEndNotification &&
        !widget.lockSearch &&
        !_focus.hasFocus &&
        !_fold.isAnimating &&
        _fold.value > 0 &&
        _fold.value < 1 &&
        UiSkinTokens.of(context).modern) {
      // 松手时吸附到可点按的一端，避免两个搜索入口都停在禁用区间。
      _revealed = _fold.value < .5;
      _animateFold(_revealed ? 0 : 1);
    }
    return false;
  }

  Widget _searchPanel({required bool compact, required EdgeInsets padding}) =>
      ValueListenableBuilder<double>(
        valueListenable: _fold,
        builder: (context, fold, _) {
          final visible = 1 - fold;
          final hidden = fold >= .999;
          final showStatus = widget.showStatus && !compact;
          return Transform.translate(
            key: const ValueKey('archive-search-panel'),
            offset: Offset(0, -_collapseDistance * fold),
            child: Opacity(
              opacity: visible,
              child: ExcludeFocus(
                excluding: hidden,
                child: IgnorePointer(
                  ignoring: fold > .001,
                  child: Container(
                    color: UiSkinTokens.of(context).modern
                        ? Theme.of(context).scaffoldBackgroundColor
                        : null,
                    padding: padding,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppSearchField(
                          inputKey: widget.inputKey,
                          controller: widget.controller,
                          focusNode: _focus,
                          hint: widget.hint,
                          onChanged: widget.onChanged,
                        ),
                        if (showStatus) ...[
                          const SizedBox(
                            height: ArchiveSearchPage._searchStatusGap,
                          ),
                          SizedBox(
                            height: ArchiveSearchPage._searchStatusHeight,
                            child: widget.status,
                          ),
                        ],
                        const SizedBox(
                          height: ArchiveSearchPage._searchBottomGap,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );

  Widget _searchAction(BuildContext context, bool active) =>
      ValueListenableBuilder<double>(
        valueListenable: _fold,
        builder: (context, fold, _) {
          if (fold <= .08) {
            return const SizedBox(
              key: ValueKey('archive-search-action-slot'),
              width: 46,
              height: 46,
            );
          }
          final visibility = Curves.easeInCubic.transform(fold);
          final color = active
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.onSurface;
          return SizedBox(
            key: const ValueKey('archive-search-action-slot'),
            width: 46,
            height: 46,
            child: ExcludeSemantics(
              excluding: fold < .98,
              child: IgnorePointer(
                ignoring: fold < .98,
                child: Opacity(
                  opacity: visibility,
                  child: Transform.scale(
                    scale: .9 + .1 * visibility,
                    alignment: Alignment.center,
                    child: GlassIconButton(
                      key: const ValueKey('archive-open-search'),
                      icon: active
                          ? CupertinoIcons.search_circle_fill
                          : CupertinoIcons.search,
                      color: color.withValues(alpha: visibility),
                      glassProgress: visibility,
                      label: active ? '搜索：${widget.controller.text}' : '搜索',
                      onPressed: _expand,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final active = widget.controller.text.trim().isNotEmpty;
    final dock = MediaQuery.viewInsetsOf(context).bottom == 0
        ? widget.dock
        : null;
    final page = featurePadding(context);
    return ArchiveFeaturePage(
      title: widget.title,
      code: widget.code,
      actions: [
        if (widget.showSearch) _searchAction(context, active),
        ...widget.actions,
      ],
      child: Stack(
        fit: StackFit.expand,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 160;
              return Stack(
                fit: StackFit.expand,
                children: [
                  NotificationListener<ScrollNotification>(
                    onNotification: _scroll,
                    child: PrimaryScrollController(
                      controller: _scrollController,
                      child: widget.child,
                    ),
                  ),
                  if (widget.showSearch)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: _searchPanel(
                        compact: compact,
                        padding: EdgeInsets.fromLTRB(
                          page.left,
                          page.top,
                          page.right,
                          0,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          if (dock != null) ...[
            const Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: DockUnderlay(contentHeight: ArchiveActionDock.height + 4),
            ),
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: SafeArea(top: false, child: Center(child: dock)),
            ),
          ],
        ],
      ),
    );
  }
}

class ArchiveActionDock extends StatelessWidget {
  const ArchiveActionDock({
    super.key,
    required this.actions,
    required this.addLabel,
    required this.onAdd,
    this.toggle,
  });
  static const height = 64.0;
  static const toggleWidth = 108.0;
  final List<ArchiveDockAction> actions;
  final String addLabel;
  final ValueChanged<BuildContext>? onAdd;
  final Widget? toggle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final modern = UiSkinTokens.of(context).modern;
    final highContrast = MediaQuery.highContrastOf(context);
    final capsule = LiquidGlass(
      radius: height / 2,
      elevated: true,
      overText: !modern,
      blur: modern
          ? GlassSurfaceTokens.floatingDockBlurFor(
              GlassAppearance.of(context).blur,
            )
          : null,
      thickness: modern ? 18 : 20,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          for (final action in actions) Expanded(child: action),
          if (toggle != null) SizedBox(width: toggleWidth, child: toggle),
        ],
      ),
    );
    Widget addButton(BuildContext anchor) {
      final add = LiquidGlass(
        radius: height / 2,
        elevated: true,
        blur: modern
            ? GlassSurfaceTokens.floatingDockBlurFor(
                GlassAppearance.of(context).blur,
              )
            : null,
        thickness: modern ? 18 : 20,
        tintColor: onAdd == null
            ? scheme.surfaceContainerHighest
            : modern
            ? GlassSurfaceTokens.floatingPrimaryTint(scheme)
            : scheme.primary,
        tintOpacity: onAdd == null
            ? .72
            : modern
            ? null
            : 1,
        enabled: onAdd != null,
        semanticLabel: appText(context, addLabel),
        haptic: HapticCue.action,
        onTap: onAdd == null ? null : () => onAdd!(anchor),
        child: SizedBox.square(
          dimension: height,
          child: Center(
            child: ArchiveIcon(
              CupertinoIcons.add,
              size: 28,
              color: onAdd == null
                  ? scheme.onSurface.withValues(alpha: .38)
                  : modern
                  ? scheme.primary
                  : scheme.onPrimary,
            ),
          ),
        ),
      );
      return modern && !highContrast
          ? DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: GlassSurfaceTokens.floatingDockShadow(
                  scheme.brightness,
                  highContrast: highContrast,
                ),
              ),
              child: add,
            )
          : add;
    }

    return SizedBox(
      height: height,
      width:
          actions.length * 70.0 +
          (toggle == null ? 0 : toggleWidth) +
          12 +
          height +
          12,
      child: Row(
        children: [
          Expanded(
            child: modern && !highContrast
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(height / 2),
                      boxShadow: GlassSurfaceTokens.floatingDockShadow(
                        scheme.brightness,
                        highContrast: highContrast,
                      ),
                    ),
                    child: capsule,
                  )
                : capsule,
          ),
          const SizedBox(width: 12),
          GlassMenuAnchor(
            child: Builder(
              builder: (anchor) => Tooltip(
                message: appText(context, addLabel),
                triggerMode: TooltipTriggerMode.manual,
                excludeFromSemantics: true,
                child: addButton(anchor),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ArchiveDockAction extends StatelessWidget {
  const ArchiveDockAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.selected = false,
  });
  final IconData icon;
  final String label;
  final ValueChanged<BuildContext>? onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final modern = UiSkinTokens.of(context).modern;
    final color = onPressed == null
        ? Theme.of(context).disabledColor
        : selected
        ? scheme.primary
        : scheme.onSurface;
    return GlassMenuAnchor(
      child: Builder(
        builder: (anchor) => Semantics(
          button: true,
          selected: selected,
          enabled: onPressed != null,
          child: JellyTapSurface(
            onTap: onPressed == null ? null : () => onPressed!(anchor),
            child: SizedBox(
              height: ArchiveActionDock.height,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ArchiveIcon(icon, size: modern ? 25 : 22, color: color),
                  SizedBox(height: modern ? 2 : 3),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AppText(
                        label,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: modern ? 13 : 11,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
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
  }
}

class ArchiveDockToggle extends StatelessWidget {
  const ArchiveDockToggle({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.toggleKey,
  });

  final String label;
  final bool value;
  final Future<void> Function(bool)? onChanged;
  final Key? toggleKey;

  @override
  Widget build(BuildContext context) {
    final modern = UiSkinTokens.of(context).modern;
    return SizedBox(
      width: ArchiveActionDock.toggleWidth,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppControls.toggle(
            context,
            key: toggleKey,
            value: value,
            onChanged: onChanged,
          ),
          if (modern) const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: AppText(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: modern ? 13 : 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
