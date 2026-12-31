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
/// [content] is the part of the picture that isn't clear, in fractions of it:
/// that part is what gets sized and placed.
/// For an [Image]'s frameBuilder, whose child knows its shape once decoded.
class EvenLogo extends SingleChildRenderObjectWidget {
  const EvenLogo({
    super.key,
    required this.area,
    required this.max,
    this.content = const Rect.fromLTWH(0, 0, 1, 1),
    required super.child,
  });

  final double area;
  final Size max;
  final Rect content;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderEvenLogo(area, max, content);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderEvenLogo).update(area, max, content);
  }
}

class _RenderEvenLogo extends RenderShiftedBox {
  _RenderEvenLogo(this._area, this._max, this._content) : super(null);

  double _area;
  Size _max;
  Rect _content;

  void update(double area, Size max, Rect content) {
    if (area == _area && max == _max && content == _content) return;
    _area = area;
    _max = max;
    _content = content;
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
    final aspect =
        child.getMaxIntrinsicWidth(100) / 100 * _content.width / _content.height;
    final fitted = aspect > 0
        ? evenLogoSize(aspect, area: _area, max: size)
        : Size.zero;
    final whole = Size(
      fitted.width / _content.width,
      fitted.height / _content.height,
    );
    child.layout(BoxConstraints.tight(whole));
    (child.parentData! as BoxParentData).offset = Offset(
      -_content.left * whole.width,
      size.height - _content.bottom * whole.height,
    );
  }
}
