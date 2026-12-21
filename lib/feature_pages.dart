import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_ui.dart';
import 'app_palette.dart';
import 'glass_palette.dart';
import 'library_workspace.dart';
import 'ui_skin.dart';

const confirmationTitleStyle = TextStyle(
  fontSize: 18,
  fontWeight: FontWeight.w500,
);

Future<bool> confirmNovelAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = '取消',
  bool destructive = false,
  bool reduceMotion = false,
}) async =>
    await showJellySheet<bool>(
      context: context,
      reduceMotion: reduceMotion,
      confirmation: true,
      builder: (sheet) {
        final modern = UiSkinTokens.of(sheet).modern;
        final heading = ArchiveSection(
          title: title,
          code: 'SYSTEM / CONFIRMATION',
          centeredTitle: true,
          centeredTitleStyle: confirmationTitleStyle,
        );
        final body = AppText(
          message,
          textAlign: modern ? TextAlign.start : TextAlign.center,
          style:
              (modern
                      ? ModernTypography.dialogMessage
                      : const TextStyle(fontSize: 16, height: 1.45))
                  .copyWith(
                    color: modern
                        ? Theme.of(
                            sheet,
                          ).colorScheme.onSurface.withValues(alpha: .8)
                        : Theme.of(sheet).colorScheme.onSurfaceVariant,
                  ),
        );
        final actions = ConfirmationActions(
          cancelLabel: cancelLabel,
          confirmLabel: confirmLabel,
          destructive: destructive,
          haptic: HapticCue.warning,
          onCancel: () => Navigator.pop(sheet),
          onConfirm: () => Navigator.pop(sheet, true),
        );
        return LayoutBuilder(
          builder: (context, constraints) {
            // 横屏或超大字号下允许整张确认卡滚动，避免按钮挤出屏幕。
            final pin =
                modern &&
                constraints.maxHeight >= 260 &&
                constraints.maxWidth >= 300 &&
                MediaQuery.textScalerOf(context).scale(16) <= 22;
            final content = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                heading,
                SizedBox(height: modern ? 14 : 6),
                body,
                if (!pin) ...[const SizedBox(height: 24), actions],
              ],
            );
            final scroll = SingleChildScrollView(
              primary: false,
              physics: const ClampingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(24, modern ? 22 : 12, 24, 24),
              child: content,
            );
            if (!pin) return scroll;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: scroll),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  child: actions,
                ),
              ],
            );
          },
        );
      },
    ) ==
    true;

class ConfirmationActions extends StatelessWidget {
  const ConfirmationActions({
    super.key,
    required this.confirmLabel,
    required this.onConfirm,
    required this.onCancel,
    this.cancelLabel = '取消',
    this.destructive = false,
    this.haptic = HapticCue.action,
    this.cancelKey,
    this.confirmKey,
  });
  final String confirmLabel, cancelLabel;
  final Key? cancelKey, confirmKey;
  final bool destructive;
  final HapticCue haptic;
  final VoidCallback? onCancel, onConfirm;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: GlassTextButton(
              key: cancelKey,
              confirmationColor: scheme.onSurface,
              onPressed: onCancel,
              child: AppText(cancelLabel),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: GlassTextButton(
              key: confirmKey,
              confirmationColor: destructive
                  ? UiSkinTokens.of(context).modern
                        ? GlassSurfaceTokens.confirmationDestructive(
                            scheme.brightness,
                          )
                        : scheme.error
                  : scheme.primary,
              onPressed: onConfirm,
              haptic: haptic,
              child: AppText(confirmLabel),
            ),
          ),
        ],
      ),
    );
  }
}

class ArchiveFeaturePage extends StatelessWidget {
  const ArchiveFeaturePage({
    super.key,
    required this.title,
    required this.code,
    required this.child,
    this.actions = const [],
    this.canPop = true,
    this.collapseTitle = false,
    this.onBack,
  });
  final String title, code;
  final Widget child;
  final List<Widget> actions;
  final bool canPop;
  final bool collapseTitle;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) => LibraryWorkspace(
    child: immersive(
      header: ArchiveHeaderBar(
        collapseTitle: collapseTitle,
        leading: GlassIconButton(
          icon: CupertinoIcons.back,
          label: '返回',
          onPressed: canPop ? onBack ?? () => Navigator.pop(context) : null,
        ),
        title: ArchiveRouteTitle(title: title, code: code),
        actions: actions,
      ),
      child: child,
    ),
  );

  // 详情可能已处于分栏中，阅读和看图需要占满窗口，避免再嵌套工作区。
  static Widget immersive({
    required Widget header,
    required Widget child,
    bool showHeader = true,
    bool archiveBackdrop = true,
    Widget? headerBackground,
    Widget? bottomNavigationBar,
    bool? resizeToAvoidBottomInset,
  }) => Scaffold(
    resizeToAvoidBottomInset: resizeToAvoidBottomInset,
    bottomNavigationBar: bottomNavigationBar,
    body: Atmosphere(
      archiveBackdrop: archiveBackdrop,
      headerBackground: headerBackground,
      child: GlassHeaderLayout(
        showHeader: showHeader,
        header: header,
        body: child,
      ),
    ),
  );
}

EdgeInsets featurePadding(BuildContext context) => EdgeInsets.fromLTRB(
  24,
  MediaQuery.paddingOf(context).top + FrostedHeader.toolbarHeight + 20,
  24,
  MediaQuery.paddingOf(context).bottom + 32,
);

class FeatureEntry extends StatelessWidget {
  const FeatureEntry({
    super.key,
    required this.title,
    required this.icon,
    required this.onTap,
    this.subtitle,
    this.showIconBackground = true,
  });
  final String title;
  final String? subtitle;
  final IconData icon;
  final VoidCallback? onTap;
  final bool showIconBackground;

  @override
  Widget build(BuildContext context) {
    final modern = UiSkinTokens.of(context).modern;
    final coloredIcon = modern && showIconBackground;
    final glyph = ArchiveIcon(
      icon,
      size: 21,
      color: coloredIcon
          ? Colors.white
          : modern
          ? Theme.of(context).colorScheme.onSurface
          : null,
    );
    return ContentPanel(
      onTap: onTap,
      child: ArchivePart(
        start: .18,
        end: .84,
        travel: const Offset(0, 6),
        child: Row(
          children: [
            if (modern)
              SizedBox.square(
                dimension: 38,
                child: coloredIcon
                    ? DecoratedBox(
                        key: const ValueKey('feature-icon-background'),
                        decoration: ShapeDecoration(
                          color: switch (icon) {
                            CupertinoIcons.chart_bar ||
                            CupertinoIcons.speedometer => const Color(
                              0xFFDE6828,
                            ),
                            CupertinoIcons.bookmark ||
                            CupertinoIcons.wand_stars => const Color(
                              0xFF995ACF,
                            ),
                            CupertinoIcons.link ||
                            CupertinoIcons.globe => const Color(0xFF168A75),
                            CupertinoIcons.settings ||
                            CupertinoIcons.folder => const Color(0xFF69788E),
                            CupertinoIcons.antenna_radiowaves_left_right =>
                              const Color(0xFFE45655),
                            _ =>
                              Theme.of(
                                    context,
                                  ).extension<AppTonalColors>()?.active ??
                                  Theme.of(context).colorScheme.primary,
                          },
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Center(child: glyph),
                      )
                    : Center(child: glyph),
              )
            else
              glyph,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    title,
                    style: TextStyle(
                      fontSize: modern ? 16 : null,
                      fontWeight: modern ? FontWeight.w400 : FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 5),
                    AppText(
                      subtitle!,
                      maxLines: modern ? 2 : null,
                      overflow: modern ? TextOverflow.ellipsis : null,
                      style: TextStyle(
                        fontSize: modern ? 13 : 12,
                        height: 1.4,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            const ArchiveIcon(CupertinoIcons.chevron_right, size: 14),
          ],
        ),
      ),
    );
  }
}

class FeatureError extends StatelessWidget {
  const FeatureError(this.text, {super.key});
  final String? text;
  @override
  Widget build(BuildContext context) => text == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Semantics(
            liveRegion: true,
            child: AppText(
              text!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        );
}
