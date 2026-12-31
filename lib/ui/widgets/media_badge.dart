import 'package:flutter/material.dart';
import 'package:embx_design/embx_design.dart';

import '../theme/app_theme_controller.dart';

/// Common drop shadow applied to card-corner badges to guarantee contrast
/// separation across arbitrary light, dark, or saturated poster artwork.
const List<BoxShadow> kMediaBadgeShadow = [
  BoxShadow(
    color: Color(0x99000000), // Colors.black with alpha 0.60
    blurRadius: 4,
    offset: Offset(0, 1.5),
  ),
];

/// Subscribes the caller to theme changes.
///
/// Badge colours come from [AppColorScheme], which reads the active theme off
/// the registry rather than from anything handed down the tree, so without
/// this a badge keeps its old colours until something else rebuilds it.
void _watchTheme(BuildContext context) {
  context.dependOnInheritedWidgetOfExactType<AppThemeScope>();
}

/// The circular checkmark badge indicating an item has been watched/finished.
class MediaWatchedBadge extends StatelessWidget {
  final double size;
  final Color? color;
  final Color? iconColor;

  const MediaWatchedBadge({
    super.key,
    this.size = 24.0,
    this.color,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    _watchTheme(context);
    final bg = color ?? Colors.black.withValues(alpha: 0.65);
    final fg = iconColor ?? Colors.white;
    final ring = iconColor ?? Colors.white.withValues(alpha: 0.2);
    final iconSize = (size * 0.62).clamp(12.0, 24.0);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: Border.all(color: ring, width: 1.5),
        boxShadow: kMediaBadgeShadow,
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.check_rounded,
        color: fg,
        size: iconSize,
      ),
    );
  }
}

/// BK's unwatched count: a dark pill as tall as the watched check.
class MediaUnplayedBadge extends StatelessWidget {
  final int count;
  final double height;

  const MediaUnplayedBadge({
    super.key,
    required this.count,
    this.height = 22.0,
  });

  @override
  Widget build(BuildContext context) {
    _watchTheme(context);
    return Container(
      height: height,
      constraints: BoxConstraints(minWidth: height),
      padding: const EdgeInsets.symmetric(horizontal: 5.5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        // Through AppRadius so the pixel theme keeps its square corners.
        borderRadius: AppRadius.circular(height / 2),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        boxShadow: kMediaBadgeShadow,
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          '$count',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
            fontFeatures: [FontFeature.tabularFigures()],
            height: 1,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

/// The episodes left on a show already started, on a corner of its card cut in
/// the theme's colour. Goes flush in the card's top right, which rounds it.
class MediaEpisodesLeftCorner extends StatelessWidget {
  static const size = 48.0;

  final int count;

  /// What a screen reader says, such as "5 left".
  final String label;

  const MediaEpisodesLeftCorner({
    super.key,
    required this.count,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    _watchTheme(context);
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: CustomPaint(
        painter: _CornerPainter(AppColorScheme.accent),
        child: SizedBox.square(
          dimension: size,
          child: Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 5, right: 6),
              child: SizedBox(
                width: 24,
                height: 17,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topRight,
                  child: Text(
                    '$count',
                    style: TextStyle(
                      color: AppColorScheme.onAccent,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      height: 1,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  const _CornerPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..close(),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_CornerPainter old) => old.color != color;
}

/// The circular favorite badge indicating an item has been added to favorites.
class MediaFavoriteBadge extends StatelessWidget {
  final double size;
  final Color? color;
  final Color? heartColor;

  const MediaFavoriteBadge({
    super.key,
    this.size = 24.0,
    this.color,
    this.heartColor,
  });

  @override
  Widget build(BuildContext context) {
    _watchTheme(context);
    final bg = color ?? AppColorScheme.recordingActive;
    final fg = heartColor ?? Colors.white;
    final iconSize = (size * 0.58).clamp(12.0, 22.0);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: Border.all(
          color: fg,
          width: 1.5,
        ),
        boxShadow: kMediaBadgeShadow,
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.favorite_rounded,
        color: fg,
        size: iconSize,
      ),
    );
  }
}
