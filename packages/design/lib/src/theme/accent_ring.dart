import 'dart:math' as math;
import 'dart:ui' show VertexMode, Vertices;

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

/// The color at [turn] of a rainbow once around, in turns from the right.
Color rainbowAt(double turn) {
  final place = (turn - _rainbowStart) % 1 * rainbowColors.length;
  final index = place.floor() % rainbowColors.length;
  return Color.lerp(
    rainbowColors[index],
    rainbowColors[(index + 1) % rainbowColors.length],
    place - place.floor(),
  )!;
}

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
    final box = Offset.zero & rect.size;
    final outline = switch (shape) {
      BoxShape.circle => RRect.fromRectAndRadius(
        Rect.fromCircle(center: box.center, radius: box.shortestSide / 2),
        Radius.circular(box.shortestSide / 2),
      ),
      BoxShape.rectangle => (borderRadius ?? BorderRadius.zero).toRRect(box),
    };
    final middle = outline.inflate((top.strokeOutset - top.strokeInset) / 2);
    canvas
      ..save()
      ..translate(rect.left, rect.top)
      ..drawVertices(_RingMesh.of(middle, top.width), BlendMode.dst, Paint())
      ..restore();
  }
}

/// A rainbow ring as one mesh with its colors at the points. A gradient here,
/// drawn again beside something that moves, brought graphics drivers down.
abstract final class _RingMesh {
  static const _step = 3.0;
  static const _soft = 0.3;
  static const _kept = 24;
  static final _meshes = <(RRect, double), Vertices>{};

  /// The ring of [width] along [middle], kept for the next time it is drawn.
  static Vertices of(RRect middle, double width) {
    final key = (middle, width);
    final mesh = _meshes.remove(key) ?? _make(middle, width);
    _meshes[key] = mesh;
    if (_meshes.length > _kept) _meshes.remove(_meshes.keys.first);
    return mesh;
  }

  static Vertices _make(RRect middle, double width) {
    final center = middle.center;
    final edge = width / 2;
    // Clear, full, full, clear: the edges fade over less than a pixel.
    final across = [-edge - _soft, _soft - edge, edge - _soft, edge + _soft];
    final points = <Offset>[];
    final colors = <Color>[];
    final indices = <int>[];
    for (final metric in (Path()..addRRect(middle)).computeMetrics()) {
      final count = math.max(12, (metric.length / _step).ceil());
      for (var i = 0; i <= count; i++) {
        final tangent = metric.getTangentForOffset(metric.length * i / count)!;
        final at = tangent.position;
        final normal = Offset(-tangent.vector.dy, tangent.vector.dx);
        final color = rainbowAt((at - center).direction / (2 * math.pi));
        for (final (lane, distance) in across.indexed) {
          points.add(at + normal * distance);
          colors.add(lane == 1 || lane == 2 ? color : color.withValues(alpha: 0));
        }
        if (i == count) continue;
        for (var lane = 0; lane < 3; lane++) {
          final a = i * 4 + lane;
          indices.addAll([a, a + 1, a + 4, a + 1, a + 5, a + 4]);
        }
      }
    }
    return Vertices(
      VertexMode.triangles,
      points,
      colors: colors,
      indices: indices,
    );
  }
}
