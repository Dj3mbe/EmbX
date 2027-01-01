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

/// The rainbow once around, red at the lower left, meeting itself unseen.
final rainbowSweep = SweepGradient(
  colors: [...rainbowColors, rainbowColors.first],
  transform: const GradientRotation(math.pi * 0.75),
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
    canvas.drawDRRect(
      outline.inflate(top.strokeOutset),
      outline.deflate(top.strokeInset),
      Paint()..shader = rainbowSweep.createShader(rect),
    );
  }
}
