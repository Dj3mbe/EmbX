import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../preference/preference_constants.dart';
import '../embx_spinner.dart';

/// Extension helpers to map loading animation enums to layout properties.
extension LoadingAnimationSizeX on LoadingAnimationSize {
  double get pixelSize => switch (this) {
        LoadingAnimationSize.thumbnail => 36.0,
        LoadingAnimationSize.small => 64.0,
        LoadingAnimationSize.medium => 77.0,
        LoadingAnimationSize.large => 170.0,
      };

  double get labelSpacing => switch (this) {
        LoadingAnimationSize.thumbnail => 8.0,
        LoadingAnimationSize.small => 14.0,
        LoadingAnimationSize.medium => 24.0,
        LoadingAnimationSize.large => 40.0,
      };

  double get labelFontSize => switch (this) {
        LoadingAnimationSize.thumbnail => 10.0,
        LoadingAnimationSize.small => 12.0,
        LoadingAnimationSize.medium => 14.0,
        LoadingAnimationSize.large => 16.0,
      };

  double get labelLetterSpacing => switch (this) {
        LoadingAnimationSize.thumbnail => 1.5,
        LoadingAnimationSize.small => 2.5,
        LoadingAnimationSize.medium => 3.5,
        LoadingAnimationSize.large => 4.0,
      };
}

extension LoadingAnimationPositionX on LoadingAnimationPosition {
  Alignment get alignment => switch (this) {
        LoadingAnimationPosition.topLeft => Alignment.topLeft,
        LoadingAnimationPosition.topCenter => Alignment.topCenter,
        LoadingAnimationPosition.topRight => Alignment.topRight,
        LoadingAnimationPosition.middleLeft => Alignment.centerLeft,
        LoadingAnimationPosition.middle => Alignment.center,
        LoadingAnimationPosition.middleRight => Alignment.centerRight,
        LoadingAnimationPosition.bottomLeft => Alignment.bottomLeft,
        LoadingAnimationPosition.bottomCenter => Alignment.bottomCenter,
        LoadingAnimationPosition.bottomRight => Alignment.bottomRight,
        LoadingAnimationPosition.bouncing => Alignment.center,
      };

  EdgeInsets get safePadding => switch (this) {
        LoadingAnimationPosition.topLeft => const EdgeInsets.all(40.0),
        LoadingAnimationPosition.topCenter =>
          const EdgeInsets.only(top: 40.0, left: 24.0, right: 24.0),
        LoadingAnimationPosition.topRight => const EdgeInsets.all(40.0),
        LoadingAnimationPosition.middleLeft =>
          const EdgeInsets.only(left: 40.0, top: 24.0, bottom: 24.0),
        LoadingAnimationPosition.middle => EdgeInsets.zero,
        LoadingAnimationPosition.middleRight =>
          const EdgeInsets.only(right: 40.0, top: 24.0, bottom: 24.0),
        LoadingAnimationPosition.bottomLeft => const EdgeInsets.all(40.0),
        LoadingAnimationPosition.bottomCenter =>
          const EdgeInsets.only(bottom: 40.0, left: 24.0, right: 24.0),
        LoadingAnimationPosition.bottomRight => const EdgeInsets.all(40.0),
        LoadingAnimationPosition.bouncing => EdgeInsets.zero,
      };

  /// Whether a runner in this position should face left to run toward the center.
  bool get facesLeft =>
      this == LoadingAnimationPosition.topRight ||
      this == LoadingAnimationPosition.middleRight ||
      this == LoadingAnimationPosition.bottomRight;
}

extension LoadingAnimationSpeedX on LoadingAnimationSpeed {
  double get multiplier => switch (this) {
        LoadingAnimationSpeed.slow => 0.45,
        LoadingAnimationSpeed.moderate => 0.70,
        LoadingAnimationSpeed.fast => 1.0,
        LoadingAnimationSpeed.ultra => 1.60,
      };
}

/// DVD screensaver-style continuous bouncing container.
/// Moves its child around the available viewport and reflects off boundaries.
class BouncingPositionWrapper extends StatefulWidget {
  final Widget Function(BuildContext context, bool movingLeft) builder;
  final EdgeInsets safePadding;
  final LoadingAnimationSpeed speed;

  const BouncingPositionWrapper({
    super.key,
    required this.builder,
    this.safePadding = const EdgeInsets.all(24.0),
    this.speed = LoadingAnimationSpeed.fast,
  });

  @override
  State<BouncingPositionWrapper> createState() =>
      _BouncingPositionWrapperState();
}

class _BouncingPositionWrapperState extends State<BouncingPositionWrapper>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration? _lastElapsed;

  // Alignment coordinates (-1.0 to 1.0)
  double _alignX = -0.5;
  double _alignY = -0.3;

  // Speeds in alignment units per second (incommensurate ratio for classic DVD wandering)
  double _velX = 0.42;
  double _velY = 0.54;

  // The position changes every frame but the facing only flips at a wall, so
  // they are published separately. The child is the whole loading overlay,
  // which re-reads its preferences every time it builds.
  late final ValueNotifier<Alignment> _alignment =
      ValueNotifier<Alignment>(Alignment(_alignX, _alignY));
  late final ValueNotifier<bool> _movingLeft = ValueNotifier<bool>(_velX < 0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _alignment.dispose();
    _movingLeft.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    if (_lastElapsed == null) {
      _lastElapsed = elapsed;
      return;
    }
    final rawDt = (elapsed - _lastElapsed!).inMicroseconds / 1000000.0;
    _lastElapsed = elapsed;
    if (rawDt <= 0) return;
    final dt = rawDt.clamp(0.0, 0.05);
    final speedMult = widget.speed.multiplier;

    _alignX += _velX * dt * speedMult;
    _alignY += _velY * dt * speedMult;

    if (_alignX >= 1.0) {
      _alignX = 1.0;
      _velX = -_velX.abs();
    } else if (_alignX <= -1.0) {
      _alignX = -1.0;
      _velX = _velX.abs();
    }

    if (_alignY >= 1.0) {
      _alignY = 1.0;
      _velY = -_velY.abs();
    } else if (_alignY <= -1.0) {
      _alignY = -1.0;
      _velY = _velY.abs();
    }

    _alignment.value = Alignment(_alignX, _alignY);
    _movingLeft.value = _velX < 0;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: widget.safePadding,
      child: ValueListenableBuilder<bool>(
        valueListenable: _movingLeft,
        builder: (context, movingLeft, _) {
          return ValueListenableBuilder<Alignment>(
            valueListenable: _alignment,
            builder: (context, alignment, child) =>
                Align(alignment: alignment, child: child),
            child: widget.builder(context, movingLeft),
          );
        },
      ),
    );
  }
}

/// Renders the configured loading animation visual.
class LoadingAnimationWidget extends StatelessWidget {
  final LoadingAnimationImage image;
  final double size;
  final LoadingAnimationPosition? position;
  final bool? flipHorizontal;
  final LoadingAnimationSpeed speed;

  const LoadingAnimationWidget({
    super.key,
    required this.image,
    required this.size,
    this.position,
    this.flipHorizontal,
    this.speed = LoadingAnimationSpeed.fast,
  });

  @override
  Widget build(BuildContext context) {
    return switch (image) {
      LoadingAnimationImage.none => const SizedBox.shrink(),
      LoadingAnimationImage.moonfinLogo => EmbxLogoAnimation(
          size: size,
          speed: speed,
        ),
      LoadingAnimationImage.spinner => SizedBox.square(
          dimension: size,
          child: EmbxSpinner(
            strokeWidth: (size * 0.065).clamp(2.5, 8.0),
            period: EmbxSpinner.cycle * (1 / speed.multiplier),
          ),
        ),
      LoadingAnimationImage.runner => RunnerAnimation(
          size: size,
          position: position,
          flipHorizontal: flipHorizontal,
          speed: speed,
        ),
    };
  }
}

/// 3D Y-axis spinning gradient EmbX logo animation.
class EmbxLogoAnimation extends StatefulWidget {
  final double size;
  final LoadingAnimationSpeed speed;

  const EmbxLogoAnimation({
    super.key,
    required this.size,
    this.speed = LoadingAnimationSpeed.fast,
  });

  @override
  State<EmbxLogoAnimation> createState() => _EmbxLogoAnimationState();
}

class _EmbxLogoAnimationState extends State<EmbxLogoAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  Duration get _duration =>
      Duration(milliseconds: (8000 / widget.speed.multiplier).round());

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: _duration,
      vsync: this,
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant EmbxLogoAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.speed != widget.speed) {
      _controller.duration = _duration;
      if (_controller.isAnimating) {
        _controller.repeat();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001)
            ..rotateY(_controller.value * 2 * math.pi),
          child: child,
        );
      },
      child: SvgPicture.asset(
        'assets/icons/embx_logo.svg',
        width: widget.size,
        height: widget.size,
      ),
    );
  }
}

/// Dynamic stylized athletic stick figure sprinting animation.
/// Automatically faces toward the center of the screen based on [position].
class RunnerAnimation extends StatefulWidget {
  final double size;
  final LoadingAnimationPosition? position;
  final bool? flipHorizontal;
  final LoadingAnimationSpeed speed;

  const RunnerAnimation({
    super.key,
    required this.size,
    this.position,
    this.flipHorizontal,
    this.speed = LoadingAnimationSpeed.fast,
  });

  @override
  State<RunnerAnimation> createState() => _RunnerAnimationState();
}

class _RunnerAnimationState extends State<RunnerAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  Duration get _duration =>
      Duration(milliseconds: (620 / widget.speed.multiplier).round());

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: _duration,
      vsync: this,
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant RunnerAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.speed != widget.speed) {
      _controller.duration = _duration;
      if (_controller.isAnimating) {
        _controller.repeat();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shouldFaceLeft = widget.flipHorizontal ??
        (widget.position?.facesLeft ?? false);

    Widget runner = SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: RunnerPainter(strideProgress: _controller.value),
          );
        },
      ),
    );

    if (shouldFaceLeft) {
      runner = Transform.flip(
        flipX: true,
        child: runner,
      );
    }

    return runner;
  }
}

/// Also draws the After Hours runner, where [slide] swaps the stride for a
/// slide and [time] in seconds drives that pose's wobble.
class RunnerPainter extends CustomPainter {
  final double strideProgress;
  final bool slide;
  final double time;

  static final _dust = Paint()..color = const Color(0x59CFC9F0);

  RunnerPainter({
    required this.strideProgress,
    this.slide = false,
    this.time = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 100.0;
    final strokeW = (6.5 * scale).clamp(3.0, 9.5);

    // EmbX signature brand colors: Cyan lead limbs & torso, Purple trail limbs, White head
    const moonfinCyan = Color(0xFF00A4DC);
    const embxPurple = Color(0xFFAA5CC3);
    const headColor = Colors.white;

    final leadLimbPaint = Paint()
      ..color = moonfinCyan
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = strokeW;

    final trailLimbPaint = Paint()
      ..color = embxPurple
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = strokeW * 0.92;

    final torsoPaint = Paint()
      ..color = moonfinCyan
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = strokeW * 1.05;

    final headPaint = Paint()
      ..color = headColor
      ..style = PaintingStyle.fill;

    if (slide) {
      _paintSlide(canvas, size, scale, strokeW, leadLimbPaint, trailLimbPaint,
          headPaint);
      return;
    }

    // Stride phase angle (0 to 2*pi)
    final phi = strideProgress * 2 * math.pi;

    // Dynamic running bounce (two vertical oscillations per full stride)
    final bounce = math.sin(phi * 2) * 2.8 * scale;

    // Forward sprint lean anchor points
    final hip = Offset(42.0 * scale, (52.0 * scale) + bounce);
    final shoulder = Offset(hip.dx + (16.0 * scale), (28.0 * scale) + bounce);
    final headCenter = Offset(shoulder.dx + (5.0 * scale), shoulder.dy - (12.0 * scale));
    final headRadius = 7.5 * scale;

    // Phase difference between lead and trail limbs is pi
    final phaseLead = phi;
    final phaseTrail = phi + math.pi;

    // Back leg & back arm (purple, drawn behind torso first)
    _drawSprintLeg(canvas, hip, phaseTrail, trailLimbPaint, scale);
    _drawSprintArm(canvas, shoulder, phaseLead, trailLimbPaint, scale);

    // Torso (EmbX cyan)
    canvas.drawLine(hip, shoulder, torsoPaint);

    // Head (pure white circle)
    canvas.drawCircle(headCenter, headRadius, headPaint);

    // Front leg & front arm (EmbX cyan, drawn on top)
    _drawSprintLeg(canvas, hip, phaseLead, leadLimbPaint, scale);
    _drawSprintArm(canvas, shoulder, phaseTrail, leadLimbPaint, scale);
  }

  void _drawSprintLeg(
    Canvas canvas,
    Offset hip,
    double phase,
    Paint paint,
    double scale,
  ) {
    final s = math.sin(phase);
    final c = math.cos(phase);

    final thighLen = 18.0 * scale;
    final calfLen = 17.0 * scale;

    // Thigh angle: high-knee forward when s > 0, extends back when s < 0
    final thighAngle = (0.75 * s - 0.15); // in radians

    final kneeX = hip.dx + (thighLen * math.sin(thighAngle));
    final kneeY = hip.dy + (thighLen * math.cos(thighAngle));
    final knee = Offset(kneeX, kneeY);

    // Dynamic knee flexion:
    // Knee flexes deeply (~95 deg) on push-off/back-recovery so heel kicks up high toward glutes,
    // and extends forward naturally on the forward stride for foot strike.
    final kneeFlex = 0.85 - (0.75 * s) + (0.35 * c);
    final calfAngle = thighAngle - kneeFlex;

    final footX = knee.dx + (calfLen * math.sin(calfAngle));
    final footY = knee.dy + (calfLen * math.cos(calfAngle));
    final foot = Offset(footX, footY);

    canvas.drawLine(hip, knee, paint);
    canvas.drawLine(knee, foot, paint);
  }

  void _drawSprintArm(
    Canvas canvas,
    Offset shoulder,
    double phase,
    Paint paint,
    double scale,
  ) {
    // Arms pump in opposition to legs: phase + pi
    final armPhase = phase + math.pi;
    final s = math.sin(armPhase);

    // Anatomical limb lengths (strictly constant, eliminating pendulum stretching)
    final upperArmLen = 14.0 * scale;
    final foreArmLen = 13.0 * scale;

    // Upper arm angle: swings forward when s > 0, pulls high-back when s < 0
    final alpha = (0.80 * s - 0.10); // in radians

    final elbowX = shoulder.dx + (upperArmLen * math.sin(alpha));
    final elbowY = shoulder.dy + (upperArmLen * math.cos(alpha));
    final elbow = Offset(elbowX, elbowY);

    // Elbow stays bent at ~80-92 degrees throughout the entire cycle (athletic L-shape).
    // Forward pump (s > 0): elbow punches forward at waist level, hand drives up to chest level.
    // Backward drive (s < 0): elbow punches high and backward, hand stays tucked near the hip.
    final beta = 1.48 - (0.12 * s); // ~78 to 92 degrees
    final foreArmAngle = alpha + beta;

    final handX = elbow.dx + (foreArmLen * math.sin(foreArmAngle));
    final handY = elbow.dy + (foreArmLen * math.cos(foreArmAngle));
    final hand = Offset(handX, handY);

    canvas.drawLine(shoulder, elbow, paint);
    canvas.drawLine(elbow, hand, paint);
  }

  /// Feet first, leaning back with one hand on the floor, in the stride's
  /// colors and line weights. Drawn in a 54 unit frame with the feet at
  /// (27, 47), where the stride's feet land.
  void _paintSlide(
    Canvas canvas,
    Size size,
    double scale,
    double strokeW,
    Paint lead,
    Paint trail,
    Paint head,
  ) {
    final k = size.width / 54;
    canvas.save();
    canvas.scale(k);
    canvas.translate(27, 47);
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(
        Offset(-19 - i * 6 - (time * 40 % 6), -1.5 - i),
        2.4 - i * .5,
        _dust,
      );
    }
    lead.strokeWidth = strokeW / k;
    trail.strokeWidth = strokeW * 0.92 / k;
    void limb(Paint paint, List<Offset> points) {
      for (var i = 1; i < points.length; i++) {
        canvas.drawLine(points[i - 1], points[i], paint);
      }
    }

    final w = math.sin(time * 18) * 1.2;
    limb(trail, const [Offset(-9, -15), Offset(-14, -9), Offset(-17, -1.5)]);
    limb(trail, const [Offset(-3, -5), Offset(4, -1.5), Offset(-1, -.5)]);
    limb(lead, const [Offset(-3, -5), Offset(7, -3), Offset(17, -1.5)]);
    limb(lead, const [Offset(-3, -5), Offset(-9, -15)]);
    limb(lead, [const Offset(-9, -15), Offset(-3, -17 + w), Offset(3, -19 + w)]);
    canvas.drawCircle(const Offset(-12, -21), 7.5 * scale / k, head);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant RunnerPainter oldDelegate) =>
      oldDelegate.strideProgress != strideProgress ||
      oldDelegate.slide != slide ||
      oldDelegate.time != time;
}
