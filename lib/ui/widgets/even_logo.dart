import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The size for artwork [aspect] times as wide as it is tall, so that every
/// shape covers about [area] as far as [max] allows.
Size evenLogoSize(double aspect, {required double area, required Size max}) {
  final height = math.min(
    math.sqrt(area / aspect),
    math.min(max.height, max.width / aspect),
  );
  return Size(height * aspect, height);
}

/// Sizes the artwork in it with [evenLogoSize], at the bottom left of [max].
/// For an [Image]'s frameBuilder, whose child knows its shape once decoded.
class EvenLogo extends SingleChildRenderObjectWidget {
  const EvenLogo({
    super.key,
    required this.area,
    required this.max,
    required super.child,
  });

  final double area;
  final Size max;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderEvenLogo(area, max);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderEvenLogo).update(area, max);
  }
}

class _RenderEvenLogo extends RenderShiftedBox {
  _RenderEvenLogo(this._area, this._max) : super(null);

  double _area;
  Size _max;

  void update(double area, Size max) {
    if (area == _area && max == _max) return;
    _area = area;
    _max = max;
    markNeedsLayout();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_max);

  @override
  void performLayout() {
    size = constraints.constrain(_max);
    final child = this.child;
    if (child == null) return;
    final aspect = child.getMaxIntrinsicWidth(100) / 100;
    final fitted = aspect > 0
        ? evenLogoSize(aspect, area: _area, max: size)
        : Size.zero;
    child.layout(BoxConstraints.tight(fitted));
    (child.parentData! as BoxParentData).offset = Offset(
      0,
      size.height - fitted.height,
    );
  }
}
