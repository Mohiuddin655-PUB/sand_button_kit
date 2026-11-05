import 'package:flutter/material.dart';

import 'sand_dent.dart';
import 'sand_grain.dart';

/// What a sand button does under the finger, in place of the [SandDent]: it goes between the grain and the label, around [child].
typedef SandEffect = Widget Function(BuildContext context, bool down, Widget child);

/// What every sand button below it does as a tap lands, before its own `onTap`: the app's tap haptic, which follows the person's settings.
/// Without one a tap is silent.
class SandButtonScope extends InheritedWidget {
  const SandButtonScope({super.key, this.onTap, required super.child});

  final VoidCallback? onTap;

  static VoidCallback? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SandButtonScope>()?.onTap;

  @override
  bool updateShouldNotify(SandButtonScope old) => old.onTap != onTap;
}

/// The sand button: every button with the sand on it is this. A fill of [color] or [gradient] in [shape], the grain over it ([SandGrainPainter]) and
/// the press animation under the label, the [SandDent] unless [effect] gives another. With [onTap] null it is disabled, with no dent, and drawn at
/// [disabledOpacity], or plainly in [disabledColor], with no grain either. While pressed it shrinks to [scale], darkens by [brightness] and its fill
/// switches to [pressedColor]. The colours are drawn as given: a theme that remaps them in dark passes them remapped.
class SandButton extends StatelessWidget {
  const SandButton({
    super.key,
    required this.onTap,
    required this.child,
    this.color = coral,
    this.gradient,
    this.pressedColor,
    this.disabledColor,
    this.disabledOpacity = 1,
    this.scale = .95,
    this.brightness = 1,
    this.curve = Curves.linear,
    this.shape = const StadiumBorder(),
    this.shadows,
    this.width,
    this.height,
    this.padding,
    this.label,
    this.effect,
  });

  /// The coral the grain is made for.
  static const coral = Color(0xFFFF704D);

  final VoidCallback? onTap;
  final Color color;
  final Gradient? gradient;
  final Color? pressedColor;
  final Color? disabledColor;
  final double disabledOpacity;
  final double scale;
  final double brightness;
  final Curve curve;
  final ShapeBorder shape;
  final List<BoxShadow>? shadows;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final String? label;
  final SandEffect? effect;
  final Widget child;

  @override
  Widget build(BuildContext context) => _SandPress(
    onTap: onTap,
    scale: scale,
    brightness: brightness,
    curve: curve,
    disabledOpacity: disabledOpacity,
    label: label,
    builder: (context, down) => SandFill(
      down: down,
      enabled: onTap != null,
      color: color,
      gradient: gradient,
      pressedColor: pressedColor,
      disabledColor: disabledColor,
      curve: curve,
      shape: shape,
      shadows: shadows,
      width: width,
      height: height,
      padding: padding,
      effect: effect,
      child: child,
    ),
  );
}

/// A [SandButton] without its own tap: for a part of something bigger that is the button, like the price on a Shop pack. The padding and alignment
/// are inside the grain, so it reaches the fill's edges.
class SandFill extends StatelessWidget {
  const SandFill({
    super.key,
    required this.child,
    this.down = false,
    this.enabled = true,
    this.color = SandButton.coral,
    this.gradient,
    this.pressedColor,
    this.disabledColor,
    this.curve = Curves.linear,
    this.shape = const StadiumBorder(),
    this.shadows,
    this.width,
    this.height,
    this.padding,
    this.effect,
  });

  final bool down;
  final bool enabled;
  final Color color;
  final Gradient? gradient;
  final Color? pressedColor;
  final Color? disabledColor;
  final Curve curve;
  final ShapeBorder shape;
  final List<BoxShadow>? shadows;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final SandEffect? effect;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final plain = !enabled && disabledColor != null;
    final content = Container(padding: padding, alignment: width != null || height != null ? Alignment.center : null, child: child);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      curve: curve,
      width: width,
      height: height,
      decoration: ShapeDecoration(
        color: plain ? disabledColor : (gradient != null ? null : (down ? (pressedColor ?? color) : color)),
        gradient: plain ? null : gradient,
        shape: shape,
        shadows: shadows,
      ),
      child: CustomPaint(
        painter: plain ? null : SandGrainPainter(shape: shape),
        child: effect?.call(context, down, content) ?? SandDent(shape: shape, enabled: enabled, child: content),
      ),
    );
  }
}

/// The press: while down it scales to [scale] and darkens by [brightness]; disabled it is drawn at [disabledOpacity]. A button to the screen reader.
class _SandPress extends StatefulWidget {
  const _SandPress({
    required this.onTap,
    required this.scale,
    required this.brightness,
    required this.curve,
    required this.disabledOpacity,
    required this.label,
    required this.builder,
  });

  final VoidCallback? onTap;
  final double scale;
  final double brightness;
  final Curve curve;
  final double disabledOpacity;
  final String? label;
  final Widget Function(BuildContext context, bool down) builder;

  @override
  State<_SandPress> createState() => _SandPressState();
}

class _SandPressState extends State<_SandPress> {
  static const _duration = Duration(milliseconds: 150);

  bool _down = false;

  void _set(bool v) {
    if (mounted && _down != v) setState(() => _down = v);
  }

  static List<double> _brightness(double b) => [b, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, 1, 0];

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final onTap = w.onTap;
    final enabled = onTap != null;
    final down = enabled && _down;
    final feedback = SandButtonScope.of(context);
    var child = w.builder(context, down);
    if (w.brightness != 1) child = ColorFiltered(colorFilter: ColorFilter.matrix(_brightness(down ? w.brightness : 1)), child: child);
    if (w.scale != 1) child = AnimatedScale(scale: down ? w.scale : 1, duration: _duration, curve: w.curve, child: child);
    if (w.disabledOpacity != 1) child = AnimatedOpacity(opacity: enabled ? 1 : w.disabledOpacity, duration: _duration, curve: w.curve, child: child);
    child = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapCancel: () => _set(false),
      onTapUp: (_) => _set(false),
      onTap: enabled && feedback != null
          ? () {
              feedback();
              onTap();
            }
          : onTap,
      child: child,
    );
    return Semantics(button: true, enabled: enabled, label: w.label, child: child);
  }
}
