import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// The grain of the primary colour (owner, 2 Nov 2026): fine dark and light specks over a button's coral fill, in [shape], as on the
/// welcome step's beach, on a body lit from above, so the button looks a little raised: lighter at the top, deeper at the bottom, a bright
/// top edge, a dark bottom edge and a soft shadow under it. Paint it above the fill and under the label. The specks are the same every time for a given size, so nothing
/// shimmers as the button rebuilds or animates.
class SandGrainPainter extends CustomPainter {
  const SandGrainPainter({this.shape = const StadiumBorder()});

  final ShapeBorder shape;

  /// Square pixels of button per speck.
  static const _areaPerSpeck = 34.0;

  static const _dark = Color(0x66A8391A);
  static const _light = Color(0x80FFD0BC);
  static const _shade = Color(0xFF8A2C12);

  /// The grain of each button size, recorded once: a repaint no longer works out its shadow path and a thousand circles again. A picture and
  /// not an image: a button at a part of a pixel or under the frame's scale would come out soft, and the grain has to stay as drawn. The
  /// latest few; a frame already drawn keeps its own reference.
  static final _cache = <(Size, ShapeBorder), ui.Picture>{};
  static const _cacheSize = 8;

  static ui.Picture _picture(Size size, ShapeBorder shape) {
    final key = (size, shape);
    final hit = _cache.remove(key);
    if (hit != null) return _cache[key] = hit;
    final recorder = ui.PictureRecorder();
    SandGrainPainter(shape: shape)._draw(Canvas(recorder), size);
    final picture = recorder.endRecording();
    if (_cache.length >= _cacheSize) _cache.remove(_cache.keys.first)?.dispose();
    return _cache[key] = picture;
  }

  /// The soft shadow on what is under the button, never on the button itself.
  void _shadow(Canvas canvas, Rect area, Path body) {
    canvas.save();
    canvas.clipPath(Path.combine(PathOperation.difference, Path()..addRect(area.inflate(14)), body));
    canvas.drawPath(
      body.shift(const Offset(0, 3)),
      Paint()
        ..color = _shade.withValues(alpha: .34)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.drawPicture(_picture(size, shape));
  }

  void _draw(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    final body = shape.getOuterPath(area);
    _shadow(canvas, area, body);
    canvas.save();
    canvas.clipPath(body);
    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: .24), Colors.white.withValues(alpha: 0), _shade.withValues(alpha: 0), _shade.withValues(alpha: .3)],
          stops: const [0, .46, .54, 1],
        ).createShader(area),
    );
    final r = math.Random(size.width.round() * 31 + size.height.round());
    final dark = Paint()..color = _dark;
    final light = Paint()..color = _light;
    final count = (size.width * size.height / _areaPerSpeck).round();
    for (var i = 0; i < count; i++) {
      canvas.drawCircle(Offset(r.nextDouble() * size.width, r.nextDouble() * size.height), .35 + r.nextDouble() * r.nextDouble() * .75, i.isEven ? dark : light);
    }
    // The edges, last: half of the stroke is clipped away, leaving a fine rim inside the shape.
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: .5), Colors.white.withValues(alpha: 0), _shade.withValues(alpha: 0), _shade.withValues(alpha: .42)],
          stops: const [0, .36, .64, 1],
        ).createShader(area),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(SandGrainPainter old) => old.shape != shape;
}
