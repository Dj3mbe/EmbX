import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../util/platform_detection.dart';

/// Round buttons over the ends of a sideways row in a window on Windows, since
/// a mouse wheel only scrolls up and down. Each one shows while there's more
/// that way, and a press moves the row most of its width.
class PcRowArrows extends StatefulWidget {
  const PcRowArrows({
    super.key,
    this.edge = 0,
    this.below = 0,
    this.outset = 0,
    this.size = 44,
    this.clear = false,
    required this.child,
  });

  /// [child] with its arrows on Windows, and as it is everywhere else.
  static Widget wrap(
    Widget child, {
    double edge = 0,
    double below = 0,
    double outset = 0,
    double size = 44,
    bool clear = false,
  }) => PlatformDetection.isPc
      ? PcRowArrows(
          edge: edge,
          below: below,
          outset: outset,
          size: size,
          clear: clear,
          child: child,
        )
      : child;

  /// Room between the last button and the right edge.
  final double edge;

  /// Room under the pictures for their names, which the buttons stay above.
  final double below;

  /// How far the row draws past its right end, which the last button moves
  /// out by.
  final double outset;

  /// How wide and tall each button is.
  final double size;

  /// Fades the row out before each button, so none stands on a picture.
  final bool clear;

  final Widget child;

  @override
  State<PcRowArrows> createState() => _PcRowArrowsState();
}

class _PcRowArrowsState extends State<PcRowArrows> {
  ScrollPosition? _position;
  bool _back = false;
  bool _forward = false;

  bool _follow(BuildContext? context, ScrollMetrics metrics, int depth) {
    if (depth != 0 || metrics.axis != Axis.horizontal) return false;
    if (context != null) _position = Scrollable.maybeOf(context)?.position;
    final back = metrics.extentBefore > 1;
    final forward = metrics.extentAfter > 1;
    if (back == _back && forward == _forward) return false;
    _back = back;
    _forward = forward;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else if (mounted) {
      setState(() {});
    }
    return false;
  }

  void _page(int direction) {
    final position = _position;
    if (position == null || !position.hasContentDimensions) return;
    position.animateTo(
      (position.pixels + direction * position.viewportDimension * 0.8).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeInOut,
    );
  }

  Widget _arrow(IconData icon, int direction) => Center(
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _page(direction),
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xB30B0B0E),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.28),
              width: 1.5,
            ),
          ),
          child: Icon(icon, color: Colors.white, size: widget.size * 0.64),
        ),
      ),
    ),
  );

  static const _fade = 40.0;

  Widget _faded(Widget row) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (bounds) {
      final start = _back ? widget.size + 6 : 0.0;
      final end =
          bounds.width - (_forward ? widget.edge + widget.size + 6 : 0.0);
      final width = math.max(bounds.width, 1.0);
      const gone = Color(0x00FFFFFF);
      const shown = Color(0xFFFFFFFF);
      return LinearGradient(
        colors: [
          _back ? gone : shown,
          _back ? gone : shown,
          shown,
          shown,
          _forward ? gone : shown,
          _forward ? gone : shown,
        ],
        stops: [
          0,
          start / width,
          (start + (_back ? _fade : 0)) / width,
          (end - (_forward ? _fade : 0)) / width,
          end / width,
          1,
        ],
      ).createShader(bounds);
    },
    // The mask stops at the row's box, and the row draws past it.
    child: ClipRect(clipper: _PastEnds(left: !_back), child: row),
  );

  @override
  Widget build(BuildContext context) {
    final child = widget.outset > 0
        ? Padding(
            padding: EdgeInsets.only(right: widget.outset),
            child: widget.child,
          )
        : widget.child;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _follow(n.context, n.metrics, n.depth),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _follow(n.context, n.metrics, n.depth),
        child: Stack(
          fit: StackFit.passthrough,
          // Some rows draw past their box on purpose.
          clipBehavior: Clip.none,
          children: [
            if (widget.clear) _faded(child) else child,
            if (_back)
              Positioned(
                left: 0,
                top: 0,
                bottom: widget.below,
                child: _arrow(Icons.chevron_left, -1),
              ),
            if (_forward)
              Positioned(
                right: widget.edge,
                top: 0,
                bottom: widget.below,
                child: _arrow(Icons.chevron_right, 1),
              ),
          ],
        ),
      ),
    );
  }
}

/// Leaves a row what it draws past its box, but for its left side once it has
/// moved.
class _PastEnds extends CustomClipper<Rect> {
  const _PastEnds({required this.left});

  final bool left;

  static const _far = 10000.0;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    left ? -_far : 0,
    -_far,
    size.width + _far,
    size.height + _far,
  );

  @override
  bool shouldReclip(_PastEnds old) => old.left != left;
}
