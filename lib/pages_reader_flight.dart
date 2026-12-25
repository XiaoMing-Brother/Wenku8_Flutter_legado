part of 'pages.dart';

/// 仅在阅读器完成排版和进度恢复后采集正文，避免把加载骨架作为落点。
extension _ReaderFlight on _ReaderPageState {
  bool get _flightEnabled =>
      _readerPreferences.glyphFlight &&
      !widget.state.effectiveReduceMotion &&
      !MediaQuery.disableAnimationsOf(context);

  void _beginFlight() {
    _flightActive = true;
    // 远程章节慢时及时露出原有的加载和重试界面。
    _flightTimeout = Timer(const Duration(milliseconds: 600), _finishFlight);
  }

  void _clearFlight() {
    _flightTimeout?.cancel();
    _flightTimeout = null;
    _flightClock.stop();
    _flightScene?.dispose();
    _flightScene = null;
    _flightActive = false;
  }

  void _finishFlight() {
    if (!mounted || !_flightActive) return;
    _rebuildReader(_clearFlight);
    _syncReadingActivity();
    _scheduleChromeHint();
  }

  void _flightLayoutReady() {
    if (_flightTimeout == null) return;
    _flightTimeout!.cancel();
    _flightTimeout = null;
    // 恢复阅读进度可能在本帧末尾 jumpTo，再等一帧取最终的文字落点。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _flightActive && !_exitInProgress) {
        unawaited(_playFlight(closing: false));
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _playFlight({required bool closing}) async {
    final source = widget.entryFlight!;
    final surface = _flightSurface.currentContext?.findRenderObject();
    final generation = _contentGeneration;
    bool current() =>
        mounted &&
        _flightActive &&
        closing == _exitInProgress &&
        generation == _contentGeneration &&
        _flightEnabled &&
        _ready &&
        !_restoring &&
        _activityRouteCurrent &&
        surface is RenderRepaintBoundary &&
        surface.hasSize &&
        surface.size == source.size;
    try {
      if (surface is! RenderRepaintBoundary || !current()) return;
      final paper = _readerPreferences.background(
        Theme.of(context).brightness == Brightness.dark,
      );
      final image = surface.toImageSync(
        pixelRatio: source.image.width / source.size.width,
      );
      final origin = source.image.clone();
      final GlyphFlightScene scene;
      try {
        scene = await GlyphFlightScene.prepare(
          source: origin,
          page: image,
          size: source.size,
          cover: source.cover,
          paper: paper,
        );
      } finally {
        image.dispose();
        origin.dispose();
      }
      if (!current()) {
        scene.dispose();
        return;
      }
      _rebuildReader(() => _flightScene = scene);
      if (closing) {
        await _flightClock.reverse(from: 1).orCancel;
      } else {
        await _flightClock.forward(from: 0).orCancel;
      }
    } on TickerCanceled {
      // 被点按跳过或路由已释放。
    } catch (error) {
      debugPrint('跳过字落成页 $error');
    } finally {
      if (!closing && !_exitInProgress) _finishFlight();
    }
  }

  Future<void> _returnToDetail() async {
    if (widget.entryFlight == null ||
        !_flightEnabled ||
        !_ready ||
        _sourceChanged ||
        _sourceBook.source != widget.novel.source) {
      return;
    }
    _rebuildReader(() => _flightActive = true);
    _syncReadingActivity();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await _playFlight(closing: true);
  }

  Widget _withFlight(Widget reader) {
    final source = widget.entryFlight;
    if (source == null) return reader;
    final scene = _flightScene;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(key: _flightSurface, child: reader),
        if (_flightActive)
          GestureDetector(
            key: const ValueKey('reader-glyph-flight'),
            behavior: HitTestBehavior.opaque,
            onTap: _exitInProgress ? null : _finishFlight,
            child: scene != null
                ? CustomPaint(painter: GlyphFlightPainter(scene, _flightClock))
                : _exitInProgress
                ? null
                : RawImage(image: source.image, fit: BoxFit.fill),
          ),
      ],
    );
  }
}
