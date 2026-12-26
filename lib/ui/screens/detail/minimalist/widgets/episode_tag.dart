import 'package:flutter/material.dart';

/// BK's outlined tag under an episode's still: UPCOMING, MISSING or UP NEXT.
class EpisodeTag extends StatelessWidget {
  final String text;
  final Color color;
  final double fontSize;

  const EpisodeTag({
    super.key,
    required this.text,
    required this.color,
    required this.fontSize,
  });

  static const double _lineHeight = 1.2;

  /// BK's tag is 9.5 beside its 10.5 caption.
  static double sizeBeside(double captionSize) => captionSize * 9.5 / 10.5;

  /// How tall the tag stands beside a caption of [captionSize]: its line, and
  /// a unit of padding and of border on both sides.
  static double heightBeside(double captionSize) {
    final size = sizeBeside(captionSize);
    return size * _lineHeight + 4 * size / 9.5;
  }

  @override
  Widget build(BuildContext context) {
    final unit = fontSize / 9.5;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 5 * unit, vertical: unit),
      decoration: BoxDecoration(
        border: Border.all(color: color, width: unit),
        borderRadius: BorderRadius.circular(4 * unit),
      ),
      child: Text(
        text,
        maxLines: 1,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6 * unit,
          height: _lineHeight,
        ),
      ),
    );
  }
}
