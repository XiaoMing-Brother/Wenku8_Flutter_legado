part of 'pages.dart';

/// 阅读页图标按钮与底栏控制区。
extension _ReaderControls on _ReaderPageState {
  Widget _readerAction({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    int activation = 0,
  }) => Expanded(
    child: Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      child: JellyTapSurface(
        key: key,
        onTap: onPressed,
        child: SizedBox(
          height: DockLayout.heightOf(context),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ArchiveIconContact(
                  pressed: false,
                  activation: activation,
                  child: ArchiveIcon(
                    icon,
                    size: DockLayout.iconSize,
                    color: onPressed == null
                        ? Theme.of(context).disabledColor
                        : null,
                  ),
                ),
                const SizedBox(height: DockLayout.labelGap),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AppText(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: DockLayout.labelFontSize,
                        fontWeight: FontWeight.w500,
                        color: onPressed == null
                            ? Theme.of(context).disabledColor
                            : null,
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

  Widget _readerBottomControls(BuildContext context) => ActiveListenableBuilder(
    listenable: Listenable.merge([
      widget.state.settingsChanges,
      widget.state.historyChanges,
    ]),
    builder: (context) {
      final generation = _contentGeneration;
      final dockEntries = readerToolbarEntries(
        _readerEntries,
        _readerPreferences.dockActions,
      );
      final dockAnimation = _chrome.drive(
        CurveTween(curve: const Interval(0, .90)),
      );
      final progressAnimation = _chrome.drive(
        CurveTween(curve: const Interval(.10, 1)),
      );
      return ValueListenableBuilder<bool>(
        valueListenable: _followPrompt,
        builder: (context, follow, controls) => ReaderFollowDock(
          visible: _listening != null && follow,
          chrome: _chrome,
          hiddenExtent: math.max(
            0,
            MediaQuery.viewPaddingOf(context).bottom +
                _readerPreferences.marginBottom +
                ReaderScrollLocation.extentOf(context) -
                readerDockBottomPadding(context) -
                (LocalPlatform.ios ? 0 : readerDockPaintPadding.bottom),
          ),
          reduceMotion: widget.state.reduceMotion,
          onEnable: _enableListeningFollow,
          controls: controls!,
        ),
        child: Listener(
          onPointerDown: (_) => _contentTapSurface.commitPreview(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_autoPaused)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GlassTextButton(
                      key: const ValueKey('reader-auto-resume'),
                      onPressed: _startAutoScroll,
                      child: AppText(_paginated ? '继续自动翻页' : '继续自动滚动'),
                    ),
                  ),
                ReaderChromeLayer(
                  animation: progressAnimation,
                  interactionThreshold: 0,
                  maintainSize: true,
                  slide: const Offset(0, 1.28),
                  curve: NovelMotion.settle,
                  scaleFrom: .90,
                  clip: false,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: DockLayout.widthFor(5) - 32,
                    ),
                    child: ReaderChromeValueBuilder(
                      visibility: progressAnimation,
                      valueListenable: _chromeSourceProgress,
                      builder: (context, source) {
                        final sourceFraction =
                            !_paginated &&
                                source?.chapter == _chapter &&
                                source?.generation == _contentGeneration &&
                                identical(source?.content, _currentContent)
                            ? source?.fraction
                            : null;
                        return ReaderChapterProgress(
                          key: ValueKey((
                            'reader-chrome-progress',
                            _sourceBook.chapters.isEmpty
                                ? 0
                                : _sourceBook.chapters[_chapter].id,
                          )),
                          compact: true,
                          chapterLabel: _sourceBook.chapters.isEmpty
                              ? '目录为空'
                              : '第${_authoredDirectory ? _directoryOrdinal + 1 : _chapter + 1}章',
                          position: _paginated || sourceFraction != null
                              ? _currentPosition()
                              : null,
                          progressFraction: sourceFraction,
                          onFind: _findInChapter,
                          onSeek: _commitChromeProgress,
                          onPrevious: _chapter > 0
                              ? () => _go(_chapter - 1)
                              : null,
                          onNext: _chapter + 1 < _sourceBook.chapters.length
                              ? () => _go(_chapter + 1)
                              : null,
                          onPreview: (value) {
                            if (generation == _contentGeneration) {
                              _previewChromeProgress(value);
                            }
                          },
                          onCommitted: (value) {
                            if (generation == _contentGeneration) {
                              _commitChromeProgress(value);
                            }
                          },
                          onPreviewChanged: (active) {
                            if (generation != _contentGeneration) return;
                            _chromeProgressActive = active;
                            _typographyPreviewing = active;
                            if (active) {
                              _selection.clear();
                              _stopAutoScroll();
                              _suspendListeningFollow();
                              _clearBookmarkLanding();
                            }
                          },
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ReaderChromeLayer(
                  animation: dockAnimation,
                  interactionThreshold: 0,
                  maintainSize: true,
                  slide: const Offset(0, 1),
                  curve: NovelMotion.settle,
                  scaleFrom: .96,
                  clip: false,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: DockLayout.widthFor(
                        dockEntries.length
                            .clamp(1, ReaderPreferences.maxDockActions)
                            .toInt(),
                      ),
                    ),
                    child: GlassMenuAnchor(
                      child: KeyedSubtree(
                        key: _readerDockKey,
                        child: LiquidGlass(
                          key: const ValueKey('reader-liquid-dock'),
                          overText: true,
                          radius: DockLayout.heightOf(context) / 2,
                          thickness: 16,
                          padding: const EdgeInsets.symmetric(
                            horizontal: DockLayout.horizontalInset,
                          ),
                          child: Row(
                            children: [
                              for (final entry in dockEntries)
                                _readerAction(
                                  key: ValueKey(
                                    entry.id == 'catalogue' ||
                                            entry.id == 'bookmarks'
                                        ? 'reader-${entry.id}-entry'
                                        : 'reader-dock-${entry.id}',
                                  ),
                                  icon: entry.icon,
                                  label: entry.label,
                                  onPressed: entry.action,
                                  activation: entry.id == 'night'
                                      ? _nightIconActivation
                                      : 0,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
