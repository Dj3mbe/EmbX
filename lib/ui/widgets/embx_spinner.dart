import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:embx_design/embx_design.dart'
    show AppColorScheme, rainbowSweep;

import '../../util/platform_detection.dart';

/// EmbX's one loading spinner, in the theme's accent: BK's, which is Compose
/// Material 3's CircularProgressIndicator. Takes its box's size, 36 where the
/// box leaves it free.
class EmbxSpinner extends StatefulWidget {
  const EmbxSpinner({
    super.key,
    this.color,
    this.strokeWidth = 4,
    this.period = cycle,
  });

  /// BK's timing for one [period]: three turns, with the arc growing and
  /// shrinking once.
  static const cycle = Duration(seconds: 6);

  /// Only for a spinner on a coloured button; the accent otherwise.
  final Color? color;
  final double strokeWidth;
  final Duration period;

  @override
  State<EmbxSpinner> createState() => _EmbxSpinnerState();
}

class _EmbxSpinnerState extends State<EmbxSpinner>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(
    vsync: this,
    duration: widget.period,
  );

  @override
  void initState() {
    super.initState();
    _progress.repeat();
  }

  @override
  void didUpdateWidget(EmbxSpinner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.period != widget.period) {
      _progress.duration = widget.period;
      _progress.repeat();
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      child: CustomPaint(
        painter: _SpinnerPainter(
          progress: _progress,
          color: widget.color ?? AppColorScheme.accent,
          rainbow: widget.color == null && AppColorScheme.accentIsRainbow,
          strokeWidth: widget.strokeWidth,
        ),
      ),
    ),
  );
}

/// The arc at [progress] through a cycle, in turns: a steady three turns, a
/// quick quarter turn at the start of each quarter, and a length that grows
/// evenly to the middle, then eases back.
({double start, double sweep}) spinnerArc(double progress) {
  const shortest = 0.1, longest = 0.87;
  const kick = 0.2;
  const shrink = Cubic(0.2, 0, 0, 1);

  final quarters = progress * 4;
  final kicks =
      quarters.floor() + math.min((quarters - quarters.floor()) / kick, 1.0);
  return (
    start: progress * 3 + kicks / 4,
    sweep: progress < 0.5
        ? lerpDouble(shortest, longest, progress * 2)!
        : lerpDouble(longest, shortest, shrink.transform(progress * 2 - 1))!,
  );
}

/// The spinner of a page that is still loading: on a TV the size of the
/// player's.
class PageSpinner extends StatelessWidget {
  const PageSpinner({super.key});

  @override
  Widget build(BuildContext context) {
    final tv = PlatformDetection.isTV;
    return Center(
      child: SizedBox.square(
        dimension: tv ? 77 : 40,
        child: EmbxSpinner(strokeWidth: tv ? 5 : 4),
      ),
    );
  }
}

/// Moves the arc by its angle instead of turning the canvas, inside a clip, so
/// what it draws covers the same square every frame. A square that changes
/// over a playing video moves everything drawn on top.
class _SpinnerPainter extends CustomPainter {
  _SpinnerPainter({
    required this.progress,
    required this.color,
    required this.rainbow,
    required this.strokeWidth,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;
  final bool rainbow;
  final double strokeWidth;

  Size? _shadedSize;
  Shader? _shader;

  /// Made once per size, not every frame.
  Shader? _shaderFor(Size size) {
    if (!rainbow) return null;
    if (_shadedSize != size) {
      _shadedSize = size;
      _shader = rainbowSweep.createShader(Offset.zero & size);
    }
    return _shader;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final radius = (side - strokeWidth) / 2;
    if (radius <= 0) return;
    final center = size.center(Offset.zero);
    final arc = spinnerArc(progress.value);
    canvas
      ..save()
      ..clipRect(Rect.fromCenter(center: center, width: side, height: side))
      ..drawArc(
        Rect.fromCircle(center: center, radius: radius),
        arc.start * 2 * math.pi,
        arc.sweep * 2 * math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..color = color
          ..shader = _shaderFor(size),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_SpinnerPainter old) =>
      old.color != color ||
      old.rainbow != rainbow ||
      old.strokeWidth != strokeWidth ||
      old.progress != progress;
}
