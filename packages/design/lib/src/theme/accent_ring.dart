import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'app_color_scheme.dart';

const rainbowColors = [
  Color(0xFFFF3B30),
  Color(0xFFFF9500),
  Color(0xFFFFD60A),
  Color(0xFF30D158),
  Color(0xFF0A84FF),
  Color(0xFFAF52DE),
];

/// Where red is on a round rainbow, in turns from the right: the lower left.
const _rainbowStart = 0.375;

/// The rainbow once around, meeting itself unseen.
final rainbowSweep = SweepGradient(
  colors: [...rainbowColors, rainbowColors.first],
  transform: const GradientRotation(_rainbowStart * 2 * math.pi),
);

/// The color [rainbowSweep] has at [turn], in turns from the right.
Color rainbowAt(double turn) {
  final place = (turn - _rainbowStart) % 1 * rainbowColors.length;
  final index = place.floor() % rainbowColors.length;
  return Color.lerp(
    rainbowColors[index],
    rainbowColors[(index + 1) % rainbowColors.length],
    place - place.floor(),
  )!;
}

/// The upper and the lower half of an outline, from left to right. They hold
/// the colors of [rainbowSweep] and meet at the sides.
final _upperHalf = LinearGradient(
  colors: [for (var i = 0; i <= 8; i++) rainbowAt(0.5 + i / 16)],
);
final _lowerHalf = LinearGradient(
  colors: [for (var i = 0; i <= 8; i++) rainbowAt(0.5 - i / 16)],
);

/// An outline that is a rainbow. [all] and [of] give one for the accent while
/// the viewer's accent is the rainbow, and a plain [Border] otherwise.
class AccentRing extends Border {
  const AccentRing._(super.side) : super.fromBorderSide();

  static Border all({
    Color color = const Color(0xFF000000),
    double width = 1,
    double strokeAlign = BorderSide.strokeAlignInside,
  }) => of(BorderSide(color: color, width: width, strokeAlign: strokeAlign));

  static Border of(BorderSide side) =>
      AppColorScheme.accentIsRainbow && side.color == AppColorScheme.accent
      ? AccentRing._(side)
      : Border.fromBorderSide(side);

  @override
  AccentRing scale(double t) => AccentRing._(top.scale(t));

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    TextDirection? textDirection,
    BoxShape shape = BoxShape.rectangle,
    BorderRadius? borderRadius,
  }) {
    if (top.style == BorderStyle.none || top.width == 0) return;
    final outline = switch (shape) {
      BoxShape.circle => RRect.fromRectAndRadius(
        Rect.fromCircle(center: rect.center, radius: rect.shortestSide / 2),
        Radius.circular(rect.shortestSide / 2),
      ),
      BoxShape.rectangle => (borderRadius ?? BorderRadius.zero).toRRect(rect),
    };
    final outer = outline.inflate(top.strokeOutset);
    final inner = outline.deflate(top.strokeInset);
    final bounds = outer.outerRect;
    final middle = bounds.center.dy.roundToDouble();
    for (final (half, colors) in [
      (Rect.fromLTRB(bounds.left, bounds.top, bounds.right, middle), _upperHalf),
      (Rect.fromLTRB(bounds.left, middle, bounds.right, bounds.bottom), _lowerHalf),
    ]) {
      canvas
        ..save()
        ..clipRect(half, doAntiAlias: false)
        ..drawDRRect(outer, inner, Paint()..shader = colors.createShader(bounds))
        ..restore();
    }
  }
}
