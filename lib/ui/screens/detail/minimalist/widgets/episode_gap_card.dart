import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:moonfin_design/moonfin_design.dart';

import '../../../../../data/models/episode_gap.dart';
import '../../../../widgets/offline_aware_image.dart';
import 'minimalist_episode_card.dart';

/// BK's fixed amber for missing episodes (amber-500), the same on every theme.
const gapAmber = Color(0xFFF59E0B);

/// "Dec 25, 2026".
String gapDate(DateTime day) => DateFormat.yMMMd().format(day);

/// "S01E03".
String gapCode(int season, int number) =>
    'S${season.toString().padLeft(2, '0')}E${number.toString().padLeft(2, '0')}';

/// "S01E03 · Title", or the code alone when TMDB has no title.
String gapTitle(EpisodeGap gap) {
  final name = gap.name?.trim() ?? '';
  final code = gapCode(gap.season, gap.number);
  return name.isEmpty ? code : '$code · $name';
}

/// "S01E01–E06".
String runCode(MissingRun run) =>
    '${gapCode(run.first.season, run.first.number)}'
    '–E${run.last.number.toString().padLeft(2, '0')}';

/// "6 missing episodes".
String runCount(MissingRun run) {
  final count = run.gaps.length;
  return '$count missing ${count == 1 ? 'episode' : 'episodes'}';
}

/// "Aired Dec 1, 2025 – Dec 20, 2025".
String runAired(MissingRun run) =>
    'Aired ${gapDate(run.first.airDate)} – ${gapDate(run.last.airDate)}';

/// The pill: "Airs – Jan 17, 2027", "Airs today" or "Aired Oct 18, 2026".
String _pillText(EpisodeGap gap, DateTime today) {
  if (!gap.upcoming) return 'Aired ${gapDate(gap.airDate)}';
  if (gap.daysFrom(today) <= 0) return 'Airs today';
  return 'Airs – ${gapDate(gap.airDate)}';
}

/// "Tomorrow", "In 39 days"; null today and for missing episodes.
String? _relativeText(EpisodeGap gap, DateTime today) {
  if (!gap.upcoming) return null;
  final days = gap.daysFrom(today);
  if (days == 1) return 'Tomorrow';
  return days >= 2 ? 'In $days days' : null;
}

/// BK's card for an episode the server has no file for, at an episode card's
/// footprint: a single upcoming or missing episode, a stack folding a long
/// missing run, or the Fold card at either end of an unfolded run.
class EpisodeGapCard extends StatelessWidget {
  /// A [GapEntry], [StackEntry] or [FoldEntry].
  final EpisodeRailEntry entry;

  /// The art: the episode's still, else the show's backdrop; null for none.
  final String? imageUrl;
  final double width;
  final bool isFocused;

  const EpisodeGapCard({
    super.key,
    required this.entry,
    required this.imageUrl,
    required this.width,
    this.isFocused = false,
  });

  /// BK draws these at a 250 wide card and scales them with it.
  static const double _designWidth = 250;
  static const double _radius = 14;

  static const _shadows = [
    Shadow(blurRadius: 8, color: Color(0xEB000000)),
    Shadow(blurRadius: 3, color: Color(0xD9000000)),
  ];

  @override
  Widget build(BuildContext context) {
    final scale = width / _designWidth;
    final today = EpisodeGap.today();
    final stillHeight = width * 9 / 16;
    final focusBorder = BoxDecoration(
      borderRadius: AppRadius.circular(_radius),
      border: Border.all(
        color: isFocused ? AppColorScheme.accent : Colors.transparent,
        width: 3,
      ),
    );
    Widget still(Widget child) => SizedBox(
      width: width,
      height: stillHeight,
      // Painted over the still, as on the episode cards, so focus doesn't
      // change the card's width.
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: focusBorder,
        child: ClipRRect(
          borderRadius: AppRadius.circular(_radius),
          child: child,
        ),
      ),
    );

    final Widget artwork;
    final String title;
    final bool italic;
    final List<Widget> tags;
    var stillToCaption = MinimalistEpisodeCard.titleGap;

    switch (entry) {
      case GapEntry(:final gap):
        artwork = still(
          _GapStill(
            gap: gap,
            imageUrl: imageUrl,
            pill: _pillText(gap, today),
            outline: gap.upcoming ? _GapOutline.upcoming : _GapOutline.missing,
            scale: scale,
            width: width,
          ),
        );
        title = gapTitle(gap);
        italic = gap.upcoming;
        tags = [
          EpisodeGapTag(kind: gap.kind, fontSize: _tagSize),
          if (_relativeText(gap, today) case final note?) _note(note),
        ];
      case StackEntry(:final run):
        // The edges under the front card take the gap above the caption, so
        // the card keeps the episode cards' height.
        stillToCaption = 0;
        artwork = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            still(
              _GapStill(
                gap: run.first,
                imageUrl: imageUrl,
                pill: runCount(run),
                pillSubtext: runAired(run),
                outline: isFocused ? null : _GapOutline.stack,
                scale: scale,
                width: width,
              ),
            ),
            _StackEdges(
              width: width,
              edgeHeight: MinimalistEpisodeCard.titleGap / 2,
              radius: _radius,
              scale: scale,
            ),
          ],
        );
        title = runCode(run);
        italic = false;
        tags = [
          EpisodeGapTag(kind: EpisodeGapKind.missing, fontSize: _tagSize),
          _note('Show all'),
        ];
      case FoldEntry(:final run):
        artwork = still(
          _FoldStill(run: run, focused: isFocused, scale: scale),
        );
        title = '';
        italic = false;
        tags = const [];
      case EpisodeEntry():
        return const SizedBox.shrink();
    }

    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          artwork,
          SizedBox(height: stillToCaption),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _captionColor,
              fontWeight: FontWeight.w700,
              fontStyle: italic ? FontStyle.italic : FontStyle.normal,
              fontSize: MinimalistEpisodeCard.titleFontSize(width),
              height: MinimalistEpisodeCard.titleLineHeight,
              shadows: _shadows,
            ),
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 2),
            Row(
              children: [
                for (var i = 0; i < tags.length; i++) ...[
                  if (i > 0) SizedBox(width: 6 * scale),
                  i == 0 ? tags[i] : Flexible(child: tags[i]),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Color get _captionColor => AppColorScheme.onSurface.withValues(alpha: 0.6);

  double get _metaSize => MinimalistEpisodeCard.descriptionFontSize(width);

  /// BK's tag is 9.5 beside its 10.5 caption.
  double get _tagSize => _metaSize * 9.5 / 10.5;

  Widget _note(String text) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: _captionColor,
      fontWeight: FontWeight.w500,
      fontSize: _metaSize,
      shadows: _shadows,
    ),
  );
}

enum _GapOutline { upcoming, missing, stack }

/// The art faded to grey (hatched for upcoming), the centred pill and the
/// kind's outline.
class _GapStill extends StatelessWidget {
  final EpisodeGap gap;
  final String? imageUrl;
  final String pill;
  final String? pillSubtext;

  /// Null draws none, for a focused stack, whose focus ring takes its place.
  final _GapOutline? outline;
  final double scale;
  final double width;

  const _GapStill({
    required this.gap,
    required this.imageUrl,
    required this.pill,
    this.pillSubtext,
    required this.outline,
    required this.scale,
    required this.width,
  });

  /// Greyscale at the given strength, as one filter on the image's own paint.
  static ColorFilter _faded(double alpha) => ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, alpha, 0,
  ]);

  static final _upcomingFade = _faded(0.25);
  static final _missingFade = _faded(0.4);

  @override
  Widget build(BuildContext context) {
    final upcoming = gap.upcoming;
    final ink = upcoming ? AppColorScheme.onSurface : gapAmber;
    return ColoredBox(
      color: AppColorScheme.surfaceVariant,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _art(context),
          if (upcoming) CustomPaint(painter: _HatchPainter(scale)),
          Center(
            child: Padding(
              // A long date ellipsizes clear of the outline.
              padding: EdgeInsets.symmetric(horizontal: 8 * scale),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _GapPill(
                    text: pill,
                    icon: upcoming
                        ? Icons.calendar_month_outlined
                        : Icons.error_outline,
                    color: ink,
                    scale: scale,
                  ),
                  if (pillSubtext case final subtext?) ...[
                    SizedBox(height: 5 * scale),
                    Text(
                      subtext,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 10.5 * scale,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (outline case final kind?)
            CustomPaint(
              painter: _OutlinePainter(
                color: kind == _GapOutline.upcoming
                    ? Colors.white.withValues(alpha: 0.35)
                    : gapAmber.withValues(alpha: 0.6),
                dashed: kind == _GapOutline.upcoming,
                dash: 6,
                gap: 4,
                radius: EpisodeGapCard._radius,
                scale: scale,
              ),
            ),
        ],
      ),
    );
  }

  Widget _art(BuildContext context) {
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
      imageBuilder: (_, image) => DecoratedBox(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: image,
            fit: BoxFit.cover,
            colorFilter: gap.upcoming ? _upcomingFade : _missingFade,
            filterQuality: FilterQuality.low,
          ),
        ),
      ),
      placeholder: (_, _) => const SizedBox.shrink(),
      errorWidget: (_, _, _) => blank,
    );
  }
}

class _GapPill extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color color;
  final double scale;

  const _GapPill({
    required this.text,
    required this.icon,
    required this.color,
    required this.scale,
  });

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

/// The outlined UPCOMING or MISSING tag.
class EpisodeGapTag extends StatelessWidget {
  final EpisodeGapKind kind;
  final double fontSize;

  const EpisodeGapTag({super.key, required this.kind, required this.fontSize});

  @override
  Widget build(BuildContext context) {
    final color = kind == EpisodeGapKind.upcoming
        ? AppColorScheme.onSurface
        : gapAmber;
    final unit = fontSize / 9.5;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 5 * unit, vertical: unit),
      decoration: BoxDecoration(
        border: Border.all(color: color, width: unit),
        borderRadius: BorderRadius.circular(4 * unit),
      ),
      child: Text(
        kind == EpisodeGapKind.upcoming ? 'UPCOMING' : 'MISSING',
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

/// The card at either end of an unfolded run: a fold icon, "Fold" and the
/// run's size. Focused, it fills with amber.
class _FoldStill extends StatelessWidget {
  final MissingRun run;
  final bool focused;
  final double scale;

  const _FoldStill({
    required this.run,
    required this.focused,
    required this.scale,
  });

  @override
  Widget build(BuildContext context) {
    final content = focused ? Colors.black : gapAmber;
    return ColoredBox(
      color: focused ? gapAmber : gapAmber.withValues(alpha: 0.08),
      child: CustomPaint(
        foregroundPainter: _OutlinePainter(
          color: gapAmber.withValues(alpha: 0.7),
          dashed: true,
          dash: 5,
          gap: 4,
          radius: EpisodeGapCard._radius,
          scale: scale,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 6 * scale),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.unfold_less, size: 22 * scale, color: content),
              SizedBox(height: 5 * scale),
              Text(
                'Fold',
                maxLines: 1,
                style: TextStyle(
                  color: content,
                  fontSize: 13 * scale,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 5 * scale),
              Text(
                runCount(run),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: focused
                      ? Colors.black.withValues(alpha: 0.75)
                      : Colors.white.withValues(alpha: 0.6),
                  fontSize: 11 * scale,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The two edges peeking out under a folded run's front card, like a pile:
/// 92% then 84% of its width, each the bottom of a card tucked behind the
/// one above.
class _StackEdges extends StatelessWidget {
  final double width;
  final double edgeHeight;
  final double radius;
  final double scale;

  const _StackEdges({
    required this.width,
    required this.edgeHeight,
    required this.radius,
    required this.scale,
  });

  @override
  Widget build(BuildContext context) {
    Widget edge(double fraction, double fill, double border) => CustomPaint(
      size: Size(width * fraction, edgeHeight),
      painter: _StackEdgePainter(
        fill: AppColorScheme.surfaceVariant.withValues(alpha: fill),
        border: gapAmber.withValues(alpha: border),
        radius: radius,
        stroke: 1.5 * scale,
      ),
    );
    return SizedBox(
      width: width,
      child: Column(
        children: [edge(0.92, 0.9, 0.45), edge(0.84, 0.7, 0.25)],
      ),
    );
  }
}

class _StackEdgePainter extends CustomPainter {
  final Color fill;
  final Color border;
  final double radius;
  final double stroke;

  const _StackEdgePainter({
    required this.fill,
    required this.border,
    required this.radius,
    required this.stroke,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final r = radius < size.width / 2 ? radius : size.width / 2;
    // A whole rounded card whose top sits above the strip: only its bottom
    // shows, with no top line.
    final top = -2 * r;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, top, size.width, size.height - top),
        Radius.circular(r),
      ),
      Paint()..color = fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          stroke / 2,
          top,
          size.width - stroke,
          size.height - top - stroke / 2,
        ),
        Radius.circular(r),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = border,
    );
  }

  @override
  bool shouldRepaint(_StackEdgePainter old) =>
      old.fill != fill ||
      old.border != border ||
      old.radius != radius ||
      old.stroke != stroke;
}

/// Faint diagonal stripes over an upcoming card's art.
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

/// A card's outline, solid or dashed, drawn inside its edge.
class _OutlinePainter extends CustomPainter {
  final Color color;
  final bool dashed;
  final double dash;
  final double gap;
  final double radius;
  final double scale;

  const _OutlinePainter({
    required this.color,
    required this.dashed,
    required this.dash,
    required this.gap,
    required this.radius,
    required this.scale,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = 1.5 * scale;
    final inset = stroke / 2;
    final outline = RRect.fromRectAndRadius(
      Rect.fromLTWH(inset, inset, size.width - stroke, size.height - stroke),
      Radius.circular(radius - inset),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = color;
    if (!dashed) {
      canvas.drawRRect(outline, paint);
      return;
    }
    final on = dash * scale;
    final off = gap * scale;
    final dashes = Path();
    for (final metric in (Path()..addRRect(outline)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += on + off) {
        dashes.addPath(metric.extractPath(d, d + on), Offset.zero);
      }
    }
    canvas.drawPath(dashes, paint);
  }

  @override
  bool shouldRepaint(_OutlinePainter old) =>
      old.color != color ||
      old.dashed != dashed ||
      old.dash != dash ||
      old.gap != gap ||
      old.radius != radius ||
      old.scale != scale;
}
