import 'package:flutter/material.dart';

/// The filled pill on the still of an episode the server has no file for: its
/// air date, or how many are missing.
class EpisodePill extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color color;
  final double scale;

  const EpisodePill({
    super.key,
    required this.text,
    required this.icon,
    required this.color,
    required this.scale,
  });

  /// The scale on an episode card [cardWidth] wide. BK draws the pill at a 250
  /// wide card; it runs larger here to be read from the couch.
  static double scaleFor(double cardWidth) => cardWidth / 250 * 1.25;

  @override
  Widget build(BuildContext context) {
    const ink = Colors.black;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10 * scale, vertical: 4 * scale),
      decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13 * scale, color: ink),
          SizedBox(width: 5 * scale),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: ink,
                fontSize: 12 * scale,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
