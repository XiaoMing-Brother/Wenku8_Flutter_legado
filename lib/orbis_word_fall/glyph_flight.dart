import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 跨路由开书时，详情页被盖住后无法再截图。由发起方在路由结束后释放。
class GlyphFlightSource {
  GlyphFlightSource._(this.image, this.size, this.cover);

  final ui.Image image;
  final Size size;
  final Rect cover;

  static GlyphFlightSource? capture(GlobalKey surfaceKey, GlobalKey coverKey) {
    final surface = surfaceKey.currentContext?.findRenderObject();
    final book = coverKey.currentContext?.findRenderObject();
    if (surface is! RenderRepaintBoundary ||
        !surface.hasSize ||
        book is! RenderBox ||
        !book.hasSize ||
        surface.size.isEmpty) {
      return null;
    }
    try {
      final size = surface.size;
      final cover = MatrixUtils.transformRect(
        book.getTransformTo(surface),
        Offset.zero & book.size,
      ).intersect(Offset.zero & size);
      if (cover.isEmpty) return null;
      final image = surface.toImageSync(
        pixelRatio: math.min(2, 1440 / size.longestSide),
      );
      return GlyphFlightSource._(image, size, cover);
    } catch (error) {
      debugPrint('跳过开书快照 $error');
      return null;
    }
  }
}

class GlyphFlightPainter extends CustomPainter {
  GlyphFlightPainter(this.scene, this.clock) : super(repaint: clock);
  final GlyphFlightScene scene;
  final Animation<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(
      size.width / scene.size.width,
      size.height / scene.size.height,
    );
    scene.paint(canvas, clock.value);
    canvas.restore();
  }

  @override
  bool shouldRepaint(GlyphFlightPainter oldDelegate) =>
      scene != oldDelegate.scene;
}

double _ease(double a, double b, double t) {
  final v = ((t - a) / (b - a)).clamp(0.0, 1.0);
  return v * v * (3 - 2 * v);
}

double _mix(double a, double b, double t) => a + (b - a) * t;

class _Pixel {
  const _Pixel(this.p, this.color);
  final Offset p;
  final Color color;
}

class _Grain {
  _Grain(this.origin, this.dest, math.Random rng, Size size, Rect cover) {
    final y = dest.p.dy / size.height;
    final x = dest.p.dx / size.width;
    final phase = (origin.p.dy - cover.top) / cover.height;
    lift = .018 + (1 - phase) * .10 + rng.nextDouble() * .03;
    start = .343 + (1 - phase) * .145 + .025 * rng.nextDouble();
    end = math.max(
      start + .09,
      .611 + .32 * y + .046 * (rng.nextDouble() - .5) + .022 * (1 - x),
    );
    speed = .67 + rng.nextDouble() * .68;
    wobble = rng.nextDouble() * 6.28;
    radius = .48 + 1.08 * rng.nextDouble();
    // 让同一阵风先将下方墨点托向右侧，再弯回各自的字形。
    final sign = cover.center.dx > size.width / 2 ? -1 : 1;
    final room = sign > 0 ? size.width - cover.center.dx : cover.center.dx;
    gust = room * sign * (.39 + rng.nextDouble() * .22) * (.72 + .28 * y);
    drop = size.height * (.045 + .09 * rng.nextDouble());
  }

  final _Pixel origin, dest;
  late final double lift, start, end, speed, wobble, radius, gust, drop;
}

class _Sheet {
  _Sheet(this.image, this.size, Rect cover, bool incoming, math.Random rng) {
    final ratio = image.width / size.width;
    final nx = (size.width / 4).ceil().clamp(1, 180);
    final ny = (size.height / 16).ceil().clamp(1, 100);
    count = nx * ny;
    tex = Float32List(count * 4);
    transforms = Float32List(count * 4);
    colors = Int32List(count);
    time = Float32List(count);
    drift = Float32List(count);
    dx = Float32List(count);
    final w = size.width / nx, h = size.height / ny;
    for (var i = 0; i < count; i++) {
      final k = i * 4;
      final x = i % nx * w, y = i ~/ nx * h;
      tex[k] = (x * ratio).roundToDouble();
      tex[k + 1] = (y * ratio).roundToDouble();
      tex[k + 2] = ((x + w) * ratio).roundToDouble();
      tex[k + 3] = ((y + h) * ratio).roundToDouble();
      transforms[k] = 1 / ratio;
      final r = rng.nextDouble();
      if (incoming) {
        time[i] =
            .58 +
            .347 * y / size.height +
            .046 * r +
            .02 * (1 - x / size.width);
        drift[i] = -(4 + rng.nextDouble() * 26);
      } else if (cover.contains(Offset(x + w * .5, y + h * .5))) {
        time[i] = .005 + .091 * (cover.bottom - y) / cover.height + .04 * r;
        drift[i] = 4 + rng.nextDouble() * 20;
      } else {
        time[i] = .012 + .115 * r + .068 * (1 - y / size.height);
        drift[i] = 22 + rng.nextDouble() * 115;
      }
      dx[i] = (rng.nextDouble() - .5) * 6;
    }
  }

  final ui.Image image;
  final Size size;
  late final int count;
  late final Float32List tex, transforms, time, drift, dx;
  late final Int32List colors;
  final _paint = Paint()..filterQuality = FilterQuality.low;

  void draw(Canvas c, double t, bool incoming) {
    final ratio = size.width / image.width;
    for (var i = 0; i < count; i++) {
      final v = incoming
          ? 1 - _ease(time[i] - .055, time[i] + .04, t)
          : _ease(time[i], time[i] + .157, t);
      final k = 4 * i;
      colors[i] = ((255 * (1 - v)).round() << 24) | 0xffffff;
      transforms[k + 2] = tex[k] * ratio + dx[i] * v;
      transforms[k + 3] = tex[k + 1] * ratio + drift[i] * v * v;
    }
    c.drawRawAtlas(
      image,
      transforms,
      tex,
      colors,
      BlendMode.modulate,
      null,
      _paint,
    );
  }
}

/// 可独立驱动的离屏场景。prepare 克隆图片句柄，调用方仍负责释放传入图片。
class GlyphFlightScene {
  GlyphFlightScene._(this.size, this.paper, this._grains, this._old, this._new);
  final Size size;
  final Color paper;
  final List<_Grain> _grains;
  final _Sheet _old, _new;

  static Future<GlyphFlightScene> prepare({
    required ui.Image source,
    required ui.Image page,
    required Size size,
    required Rect cover,
    required Color paper,
    int seed = 2070,
    int count = 1800,
  }) async {
    final visibleCover = cover.intersect(Offset.zero & size);
    if (size.isEmpty || visibleCover.isEmpty || count < 1) {
      throw ArgumentError('页面和粒子数量必须为正，封面须在页面内可见');
    }
    final rng = math.Random(seed);
    final bytes = await Future.wait([source.toByteData(), page.toByteData()]);
    final background = paper.toARGB32();
    final pr = background >> 16 & 255,
        pg = background >> 8 & 255,
        pb = background & 255;
    List<_Pixel> sample(ui.Image image, ByteData data, Rect bounds, bool text) {
      final result = <_Pixel>[];
      final sx = image.width / size.width, sy = image.height / size.height;
      for (
        var i = 0;
        i < count * (text ? 52 : 10) && result.length < count;
        i++
      ) {
        final x = bounds.left + rng.nextDouble() * bounds.width;
        final y = bounds.top + rng.nextDouble() * bounds.height;
        final index = 4 * ((y * sy).floor() * image.width + (x * sx).floor());
        final r = data.getUint8(index),
            g = data.getUint8(index + 1),
            b = data.getUint8(index + 2);
        final contrast = (r - pr).abs() + (g - pg).abs() + (b - pb).abs();
        if (data.getUint8(index + 3) < 160 || contrast < (text ? 165 : 85)) {
          continue;
        }
        result.add(_Pixel(Offset(x, y), Color.fromARGB(255, r, g, b)));
      }
      return result;
    }

    final src = sample(source, bytes[0]!, visibleCover, false);
    final dst = sample(page, bytes[1]!, Offset.zero & size, true);
    final grains = <_Grain>[];
    if (src.isNotEmpty && dst.isNotEmpty) {
      for (var i = 0; i < count; i++) {
        grains.add(
          _Grain(src[i % src.length], dst[i % dst.length], rng, size, cover),
        );
      }
    }
    return GlyphFlightScene._(
      size,
      paper,
      grains,
      _Sheet(source.clone(), size, cover, false, rng),
      _Sheet(page.clone(), size, cover, true, rng),
    );
  }

  void paint(Canvas canvas, double progress) {
    final t = progress.clamp(0.0, 1.0);
    final bounds = Offset.zero & size;
    canvas.save();
    canvas.clipRect(bounds);
    canvas.drawRect(bounds, Paint()..color = paper);
    if (t == 0 || t >= .999 || _grains.isEmpty) {
      void flat(ui.Image img, double opacity) {
        canvas.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          bounds,
          Paint()
            ..filterQuality = FilterQuality.low
            ..color = Color.fromARGB((255 * opacity).round(), 255, 255, 255),
        );
      }

      if (t == 0 || _grains.isEmpty) flat(_old.image, 1);
      if (t > 0) flat(_new.image, _grains.isEmpty ? _ease(0, 1, t) : 1);
    } else {
      if (t < .38) _old.draw(canvas, t, false);
      if (t > .52) _new.draw(canvas, t, true);
      final paint = Paint()..strokeCap = StrokeCap.round;
      for (final d in _grains) {
        if (t < d.lift || t > d.end + .055) continue;
        final loose = _ease(d.lift, d.lift + .117, t);
        final u = ((t - d.start) / (d.end - d.start)).clamp(0.0, 1.0);
        final v = u * u * (3 - 2 * u);
        final arc = math.pi * v;
        final gust = math.sin(arc);
        final sweep = arc + .45 * gust;
        final phase = d.wobble + 18 * t * d.speed;
        final shake = (1 - v) * loose * 4 + gust * 12;
        final ax = d.origin.p.dx,
            ay = d.origin.p.dy,
            bx = d.dest.p.dx,
            by = d.dest.p.dy;
        // 先聚成一束，再横向展开到各自的笔画。拖尾沿同一曲线的切线绘制。
        final x =
            _mix(ax, bx, v * v) +
            d.gust * math.sin(sweep) +
            math.cos(phase) * shake;
        final y =
            _mix(ay, by, v) + d.drop * gust * gust + math.sin(phase) * shake;
        final length = .016 * 6 * u * (1 - u) * d.speed;
        final sweepRate = math.pi * (1 + .45 * math.cos(arc));
        final vx =
            (2 * v * (bx - ax) + sweepRate * d.gust * math.cos(sweep)) * length;
        final vy = (by - ay + math.pi * d.drop * math.sin(2 * arc)) * length;
        final alpha =
            loose *
            (1 - _ease(d.end - .04, d.end + .046, t)) *
            (1 - _ease(.95, 1, t));
        paint
          ..color = Color.lerp(
            d.origin.color,
            d.dest.color,
            _ease(.46, 1, u),
          )!.withValues(alpha: alpha * (.88 - .33 * gust))
          ..strokeWidth = d.radius * (1.23 - .48 * gust);
        if (u == 0 || u == 1) {
          canvas.drawCircle(Offset(x, y), d.radius * .74, paint);
        } else {
          canvas.drawLine(Offset(x - vx, y - vy), Offset(x, y), paint);
        }
      }
    }
    canvas.restore();
  }

  void dispose() {
    _old.image.dispose();
    _new.image.dispose();
  }
}
