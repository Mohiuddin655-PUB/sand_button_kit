import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// The platform's reduced motion.
bool _reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// The press on a sand button (owner, 2 Nov 2026): the spot under the finger sinks into the sand, with a little kicked up around it, and the
/// sand settles back when the finger lifts. It goes between the grain and the label, filling the button, and only watches the pointer, so
/// the button's own press still gets the tap. The longer the finger stays, the wider it slowly gets, up to [_DentPainter]'s limit; a
/// quick tap still shows before it settles. Dragging leaves a furrow behind it, as wide as the dent, which stays until the finger lifts and then
/// fades where it is. The grains in them belong to the button and stay put: the finger only uncovers them. With
/// reduced motion the dent is there while pressed, with nothing moving and no furrow.
class SandDent extends StatefulWidget {
  const SandDent({super.key, this.shape = const StadiumBorder(), this.enabled = true, required this.child});

  final ShapeBorder shape;
  final bool enabled;
  final Widget child;

  @override
  State<SandDent> createState() => _SandDentState();
}

class _SandDentState extends State<SandDent> with TickerProviderStateMixin {
  /// How far even a quick tap goes before it settles.
  static const _quickTap = .3;

  late final AnimationController _depth =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900), reverseDuration: const Duration(milliseconds: 520))
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed && _pointer == null) _depth.reverse();
        });
  final _at = ValueNotifier<Offset?>(null);

  /// The furrows, and the time their fading is measured against, in seconds; it runs only while there is one.
  final _furrows = <_Furrow>[];
  _Furrow? _drawing;
  final _now = ValueNotifier<double>(0);
  late final Ticker _clock = createTicker(_tick);
  double _clockBase = 0;

  int? _pointer;
  Offset? _pressedAt;

  /// How deep the dent was when the drag began: from there its size stays, and is the furrow's.
  double? _dragDepth;

  void _down(PointerDownEvent e) {
    if (!widget.enabled || _pointer != null) return;
    _pointer = e.pointer;
    _at.value = e.localPosition;
    _pressedAt = e.localPosition;
    _dragDepth = null;
    if (_reduceMotion(context)) {
      _depth.value = 1;
    } else {
      _depth.forward(from: 0);
    }
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    final from = _at.value;
    _at.value = e.localPosition;
    if (from == null || _reduceMotion(context)) return;
    var furrow = _drawing;
    if (furrow == null) {
      // It starts where the finger was.
      _dragDepth ??= _depth.value;
      furrow = _drawing = _Furrow(from, _dragDepth!);
      _furrows.add(furrow);
      if (!_clock.isActive) unawaited(_clock.start());
    }
    if ((e.localPosition - furrow.points.last).distance >= _traceStep && furrow.points.length < _traceMost) furrow.points.add(e.localPosition);
  }

  void _tick(Duration elapsed) {
    _now.value = _clockBase + elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _furrows.removeWhere((f) => f.ended != null && _now.value - f.ended! >= _traceFade);
    if (_furrows.isNotEmpty || _pointer != null) return;
    _clockBase = _now.value;
    _clock.stop();
  }

  void _up(int pointer) {
    if (pointer != _pointer) return;
    _pointer = null;
    _drawing?.ended = _now.value;
    _drawing = null;
    if (_reduceMotion(context)) {
      _depth.value = 0;
    } else if (_depth.value >= _quickTap) {
      _depth.reverse();
    } else {
      _depth.animateTo(_quickTap);
    }
  }

  @override
  void didUpdateWidget(SandDent old) {
    super.didUpdateWidget(old);
    if (!widget.enabled && _pointer != null) _up(_pointer!);
  }

  @override
  void dispose() {
    _clock.dispose();
    _depth.dispose();
    _at.dispose();
    _now.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerUp: (e) => _up(e.pointer),
    onPointerCancel: (e) => _up(e.pointer),
    // Its own layer: it repaints every frame while it moves, and the page around the button needn't.
    child: RepaintBoundary(
      child: CustomPaint(painter: _DentPainter(_depth, _at, widget.shape, () => _pressedAt, () => _dragDepth, _furrows, _now), child: widget.child),
    ),
  );
}

/// How long a furrow takes to fade, in seconds; how far the finger goes between its points; and how many it has at most.
const double _traceFade = 2.6;
const double _traceStep = 3;
const int _traceMost = 200;

class _Furrow {
  _Furrow(Offset start, this.depth) : points = [start];

  final List<Offset> points;

  /// The dent's depth when it began, which gives the furrow its radius.
  final double depth;

  /// The button's grains it has uncovered so far, and how many of [points] have been looked at for them.
  final grains = <int>{};
  int scanned = 0;

  /// The button's size [grains] were found for: they are places in that size's grains.
  Size? size;

  /// When the finger lifted; null while it is still drawing.
  double? ended;
}

class _DentPainter extends CustomPainter {
  _DentPainter(this.depth, this.at, this.shape, this.pressedAt, this.dragDepth, this.furrows, this.now) : super(repaint: Listenable.merge([depth, at, now]));

  final AnimationController depth;
  final ValueNotifier<Offset?> at;
  final ShapeBorder shape;
  final Offset? Function() pressedAt;
  final double? Function() dragDepth;
  final List<_Furrow> furrows;
  final ValueNotifier<double> now;

  static const _shade = Color(0xFF8A2C12);

  /// Grains kicked up as it sinks.
  static const _grains = 12;

  /// Square pixels of button per grain packed into a hollow.
  static const _areaPerGrain = 175.0;

  /// The button's own grains, the same every time for a size: a dent or a furrow shows the ones it is over.
  static final _fields = <Size, List<(Offset, double)>>{};

  static List<(Offset, double)> _field(Size size) => _fields[size] ??= () {
    if (_fields.length >= 8) _fields.remove(_fields.keys.first);
    final r = math.Random(size.width.round() * 31 + size.height.round());
    return [
      for (var i = 0; i < size.width * size.height / _areaPerGrain; i++) (Offset(r.nextDouble() * size.width, r.nextDouble() * size.height), .5 + r.nextDouble() * .5),
    ];
  }();

  /// A dent's radius at [v] of its depth: what a tap makes from the start, slowly growing while the finger stays.
  static double _radius(Size size, double v) => math.min(size.height * .6, 40.0) * (.68 + .32 * Curves.easeOut.transform(v));

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipPath(shape.getOuterPath(Offset.zero & size));
    for (final f in furrows) {
      _furrow(canvas, size, f);
    }
    _dent(canvas, size);
    canvas.restore();
  }

  /// A groove lit like the dent, with its radius: sand pushed up along it, the upper wall in soft shade and the lower lip catching the
  /// light, over the button's own grains. Nothing in it changes as it fades, all together.
  void _furrow(Canvas canvas, Size size, _Furrow f) {
    final points = f.points;
    if (points.length < 2) return;
    final ended = f.ended;
    final left = ended == null ? 1.0 : (1 - (now.value - ended) / _traceFade).clamp(0.0, 1.0);
    if (left <= 0) return;
    final r = _radius(size, f.depth);
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    Paint stroke(double width, Color color, {double blur = 0, BlendMode mode = BlendMode.srcOver}) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = color
        ..blendMode = mode;
      if (blur > 0) paint.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
      return paint;
    }

    // A band of [band], left only where [cut] does not cover it.
    final area = Offset.zero & size;
    final fade = Paint()..color = Color.fromRGBO(255, 255, 255, left);
    void edge(Path band, double width, Color color, Path cut, double cutWidth, double blur) {
      canvas.saveLayer(area, fade);
      canvas.drawPath(band, stroke(width, color));
      canvas.drawPath(cut, stroke(cutWidth, Colors.black, blur: blur, mode: BlendMode.dstOut));
      canvas.restore();
    }

    // The sand pushed up along it.
    edge(path, r * 2.56, Colors.white.withValues(alpha: .16), path, r * 2, 3);

    // The grains on its floor.
    final field = _field(size);
    // The button changed size: its grains are new, so they are found again.
    if (f.size != size) {
      f.size = size;
      f.grains.clear();
      f.scanned = 0;
    }
    for (; f.scanned < points.length; f.scanned++) {
      final p = points[f.scanned];
      for (var i = 0; i < field.length; i++) {
        if ((field[i].$1 - p).distance < r * .92) f.grains.add(i);
      }
    }
    final speck = Paint()..color = _shade.withValues(alpha: .25 * left);
    for (final i in f.grains) {
      canvas.drawCircle(field[i].$1, field[i].$2, speck);
    }

    // The upper wall and the lower lip.
    edge(path, r * 2, _shade.withValues(alpha: .18), path.shift(Offset(0, r * .2)), r * 2, 3);
    edge(path, r * 2, Colors.white.withValues(alpha: .42), path.shift(const Offset(0, -2)), r * 2, 1);
  }

  void _dent(Canvas canvas, Size size) {
    final v = depth.value;
    final c = at.value;
    if (v <= 0 || c == null) return;
    // How strong it looks comes quickly; its size keeps growing slowly while the finger stays, and never fills the button.
    final d = (v / .25).clamp(0.0, 1.0);
    final r = _radius(size, dragDepth() ?? v);
    final crater = Rect.fromCircle(center: c, radius: r);
    final rim = Rect.fromCircle(center: c, radius: r * 1.28);

    // The sand pushed up around it.
    canvas.drawCircle(
      c,
      rim.width / 2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: .22 * d),
            Colors.white.withValues(alpha: 0),
          ],
          stops: const [.76, 1],
        ).createShader(rim),
    );
    // Lit from above like the button: the upper wall is in soft shade, fading to the floor of the hollow.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5)
        ..shader = RadialGradient(
          center: const Alignment(0, .38),
          radius: 1.05,
          colors: [
            _shade.withValues(alpha: 0),
            _shade.withValues(alpha: .08 * d),
            _shade.withValues(alpha: .3 * d),
          ],
          stops: const [0, .5, 1],
        ).createShader(crater),
    );
    // The lower lip catches the light.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2)
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: .45 * d),
          ],
          stops: const [0, .55, 1],
        ).createShader(crater),
    );
    // Packed grains on its floor: the button's own, so they stay as the finger moves.
    final speck = Paint()..color = _shade.withValues(alpha: .25 * d);
    for (final (at, radius) in _field(size)) {
      if ((at - c).distance < r * .92) canvas.drawCircle(at, radius, speck);
    }
    if (depth.status == AnimationStatus.forward) {
      final kick = (v / .3).clamp(0.0, 1.0);
      // Where the finger came down: they don't follow it.
      final from = pressedAt() ?? c;
      final random = math.Random(from.dx.round() * 31 + from.dy.round());
      final grain = Paint()..color = Colors.white.withValues(alpha: .7 * math.sin(math.pi * kick));
      for (var i = 0; i < _grains; i++) {
        final angle = random.nextDouble() * 2 * math.pi;
        final reach = r * (1 + (.25 + random.nextDouble() * .6) * kick);
        canvas.drawCircle(from + Offset.fromDirection(angle, reach), .7 + random.nextDouble() * .7, grain);
      }
    }
  }

  @override
  bool shouldRepaint(_DentPainter old) => old.depth != depth || old.at != at || old.shape != shape || old.furrows != furrows || old.now != now;
}
