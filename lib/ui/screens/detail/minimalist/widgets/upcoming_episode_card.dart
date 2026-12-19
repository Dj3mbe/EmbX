import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:moonfin_design/moonfin_design.dart';

import '../../../../../data/services/clean_backdrop_service.dart';
import '../../../../widgets/offline_aware_image.dart';
import 'minimalist_episode_card.dart';

/// An episode TMDB lists for a season that hasn't aired and isn't on the
/// server yet.
class UpcomingEpisode {
  final int season;
  final int number;
  final String? name;

  /// The air date at midnight UTC, so day counts never trip over a clock
  /// change.
  final DateTime airDate;
  final String? still;

  const UpcomingEpisode({
    required this.season,
    required this.number,
    required this.name,
    required this.airDate,
    required this.still,
  });

  /// Days from [today] (midnight UTC) until it airs.
  int daysFrom(DateTime today) => airDate.difference(today).inDays;

  /// Today's local date at midnight UTC, to compare air dates with.
  static DateTime today() {
    final now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day);
  }

  /// The episodes of [tmdb] (one season, by number) that air today or later
  /// and that no file in [onServer] covers, in episode order. Undated ones are
  /// left out.
  static List<UpcomingEpisode> fromTmdb(
    int season,
    Map<int, TmdbEpisode> tmdb,
    Set<int> onServer,
    DateTime today,
  ) {
    final upcoming = <UpcomingEpisode>[];
    for (final MapEntry(key: number, value: episode) in tmdb.entries) {
      if (onServer.contains(number)) continue;
      final airDate = DateTime.tryParse(episode.airDate ?? '');
      if (airDate == null) continue;
      final day = DateTime.utc(airDate.year, airDate.month, airDate.day);
      if (day.isBefore(today)) continue;
      upcoming.add(
        UpcomingEpisode(
          season: season,
          number: number,
          name: episode.name,
          airDate: day,
          still: episode.still,
        ),
      );
    }
    return upcoming..sort((a, b) => a.number.compareTo(b.number));
  }
}

/// BK's card for an episode still to air, at an episode card's footprint:
/// the art faded to grey under faint hatching and a dashed outline, the air
/// date on a pill, and an italic title over an UPCOMING tag and the days left.
/// It plays nothing.
class UpcomingEpisodeCard extends StatelessWidget {
  final UpcomingEpisode episode;

  /// The episode's still, else the show's backdrop; null draws a calendar.
  final String? imageUrl;
  final double width;
  final bool isFocused;

  const UpcomingEpisodeCard({
    super.key,
    required this.episode,
    required this.imageUrl,
    required this.width,
    this.isFocused = false,
  });

  /// BK draws these at a 250 wide card and scales them with it.
  static const double _designWidth = 250;
  static const double _radius = 14;

  /// Greyscale at a quarter strength, in one filter.
  static const _faded = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 0.25, 0,
  ]);

  static const _shadows = [
    Shadow(blurRadius: 8, color: Color(0xEB000000)),
    Shadow(blurRadius: 3, color: Color(0xD9000000)),
  ];

  @override
  Widget build(BuildContext context) {
    final scale = width / _designWidth;
    final days = episode.daysFrom(UpcomingEpisode.today());
    final date = DateFormat.yMMMd().format(episode.airDate);
    final caption = AppColorScheme.onSurface.withValues(alpha: 0.6);
    final metaSize = MinimalistEpisodeCard.descriptionFontSize(width);
    final code =
        'S${episode.season.toString().padLeft(2, '0')}'
        'E${episode.number.toString().padLeft(2, '0')}';
    final name = episode.name?.trim() ?? '';

    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: width,
            height: width * 9 / 16,
            child: DecoratedBox(
              // Painted over the still, as on the episode cards, so focus
              // doesn't change the card's width.
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: AppRadius.circular(_radius),
                border: Border.all(
                  color: isFocused ? AppColorScheme.accent : Colors.transparent,
                  width: 3,
                ),
              ),
              child: ClipRRect(
                borderRadius: AppRadius.circular(_radius),
                child: ColoredBox(
                  color: AppColorScheme.surfaceVariant,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _art(context, scale),
                      CustomPaint(painter: _HatchPainter(scale)),
                      Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8 * scale),
                          child: _AirsPill(
                            text: days <= 0 ? 'Airs today' : 'Airs – $date',
                            scale: scale,
                          ),
                        ),
                      ),
                      CustomPaint(painter: _DashedOutlinePainter(scale, _radius)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: MinimalistEpisodeCard.titleGap),
          Text(
            name.isEmpty ? code : '$code · $name',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: caption,
              fontWeight: FontWeight.w700,
              fontStyle: FontStyle.italic,
              fontSize: MinimalistEpisodeCard.titleFontSize(width),
              height: MinimalistEpisodeCard.titleLineHeight,
              shadows: _shadows,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              _UpcomingTag(fontSize: metaSize * 0.9),
              if (days >= 1) ...[
                SizedBox(width: 6 * scale),
                Flexible(
                  child: Text(
                    days == 1 ? 'Tomorrow' : 'In $days days',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: caption,
                      fontWeight: FontWeight.w500,
                      fontSize: metaSize,
                      shadows: _shadows,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _art(BuildContext context, double scale) {
    final url = imageUrl;
    final blank = Center(
      child: Padding(
        padding: EdgeInsets.only(bottom: 48 * scale),
        child: Icon(
          Icons.calendar_month_outlined,
          size: 30 * scale,
          color: AppColorScheme.onSurface.withValues(alpha: 0.18),
        ),
      ),
    );
    if (url == null || url.isEmpty) return blank;
    return OfflineAwareImage(
      imageUrl: url,
      // Decoded at the card's size: a full-size still or backdrop never costs
      // more memory than the card shows.
      memCacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).round(),
      // The filter goes on the image's own paint, so fading it costs no
      // extra layer.
      imageBuilder: (_, image) => DecoratedBox(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: image,
            fit: BoxFit.cover,
            colorFilter: _faded,
            filterQuality: FilterQuality.low,
          ),
        ),
      ),
      placeholder: (_, _) => const SizedBox.shrink(),
      errorWidget: (_, _, _) => blank,
    );
  }
}

class _AirsPill extends StatelessWidget {
  final String text;
  final double scale;

  const _AirsPill({required this.text, required this.scale});

  @override
  Widget build(BuildContext context) {
    final ink = AppColorScheme.background;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10 * scale, vertical: 4 * scale),
      decoration: ShapeDecoration(
        color: AppColorScheme.onSurface,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.calendar_month_outlined, size: 13 * scale, color: ink),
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

class _UpcomingTag extends StatelessWidget {
  final double fontSize;

  const _UpcomingTag({required this.fontSize});

  @override
  Widget build(BuildContext context) {
    final color = AppColorScheme.onSurface;
    final unit = fontSize / 9.5;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 5 * unit, vertical: 1 * unit),
      decoration: BoxDecoration(
        border: Border.all(color: color, width: unit),
        borderRadius: BorderRadius.circular(4 * unit),
      ),
      child: Text(
        'UPCOMING',
        maxLines: 1,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6 * unit,
          height: 1.2,
        ),
      ),
    );
  }
}

/// Faint diagonal stripes over the art.
class _HatchPainter extends CustomPainter {
  final double scale;

  const _HatchPainter(this.scale);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = scale;
    final spacing = 9 * scale;
    for (var x = -size.height; x < size.width; x += spacing) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_HatchPainter old) => old.scale != scale;
}

/// The dashed outline, drawn inside the card's edge.
class _DashedOutlinePainter extends CustomPainter {
  final double scale;
  final double radius;

  const _DashedOutlinePainter(this.scale, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = 1.5 * scale;
    final inset = stroke / 2;
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(inset, inset, size.width - stroke, size.height - stroke),
          Radius.circular(radius - inset),
        ),
      );
    final dash = 6 * scale;
    final gap = 4 * scale;
    final dashes = Path();
    for (final metric in outline.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        dashes.addPath(metric.extractPath(d, d + dash), Offset.zero);
      }
    }
    canvas.drawPath(
      dashes,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = Colors.white.withValues(alpha: 0.35),
    );
  }

  @override
  bool shouldRepaint(_DashedOutlinePainter old) =>
      old.scale != scale || old.radius != radius;
}
