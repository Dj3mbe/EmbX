import 'package:flutter/material.dart';
import 'package:embx_design/embx_design.dart';
import 'package:server_core/server_core.dart';

class ServerTypeIcon extends StatelessWidget {
  final ServerType serverType;
  final double size;
  final Color? color;

  const ServerTypeIcon({
    super.key,
    required this.serverType,
    this.size = 24,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? AppColorScheme.onSurface;
    return CustomPaint(
      size: Size.square(size),
      painter: _EmbyLogoPainter(effectiveColor),
    );
  }
}

class _EmbyLogoPainter extends CustomPainter {
  final Color color;
  _EmbyLogoPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final scale = size.width / 712.601;
    canvas.scale(scale);
    canvas.translate(64, 64);
    canvas.scale(0.82);

    final path = Path()
      ..moveTo(327.065, 642.186)
      ..cubicTo(281.668, 596.326, 244.327, 558.818, 244.085, 558.834)
      ..cubicTo(243.842, 558.851, 236.852, 565.494, 228.55, 573.596)
      ..lineTo(213.456, 588.328)
      ..lineTo(173.32, 547.94)
      ..cubicTo(151.245, 525.727, 108.736, 482.865, 78.854, 452.692)
      ..lineTo(24.525, 397.831)
      ..lineTo(108.245, 314.923)
      ..lineTo(191.965, 232.015)
      ..lineTo(176.772, 216.811)
      ..lineTo(161.579, 201.607)
      ..lineTo(256.759, 107.314)
      ..cubicTo(309.108, 55.453, 352.117, 13.021, 352.336, 13.021)
      ..cubicTo(352.554, 13.021, 389.731, 50.379, 434.952, 96.038)
      ..cubicTo(480.173, 141.697, 517.49, 179.17, 517.879, 179.311)
      ..cubicTo(518.268, 179.452, 525.342, 172.816, 533.6, 164.565)
      ..lineTo(548.613, 149.563)
      ..lineTo(555.759, 156.762)
      ..cubicTo(629.711, 231.264, 737.265, 340.326, 737.126, 340.673)
      ..cubicTo(737.025, 340.924, 699.585, 378.114, 653.926, 423.318)
      ..cubicTo(608.267, 468.522, 570.818, 505.732, 570.707, 506.007)
      ..cubicTo(570.596, 506.282, 577.212, 513.355, 585.41, 521.725)
      ..lineTo(600.315, 536.944)
      ..lineTo(584.926, 552.233)
      ..cubicTo(563.83, 573.192, 421.974, 713.503, 415.13, 720.18)
      ..lineTo(409.605, 725.57)
      ..close()
      ..moveTo(416.917, 438.029)
      ..cubicTo(481.765, 400.495, 534.736, 369.481, 534.63, 369.108)
      ..cubicTo(534.471, 368.549, 301.08, 232.859, 298.359, 231.743)
      ..cubicTo(297.675, 231.462, 297.501, 259.199, 297.501, 369.083)
      ..cubicTo(297.501, 468.919, 297.708, 506.705, 298.256, 506.523)
      ..cubicTo(298.671, 506.385, 352.068, 475.562, 416.917, 438.029)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_EmbyLogoPainter old) => old.color != color;
}
