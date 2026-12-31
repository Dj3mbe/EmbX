import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:embx_design/embx_design.dart';

import '../../../../../data/models/aggregated_item.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../../../util/focus/input_mode_tracker.dart';
import '../../../../../util/platform_detection.dart';
import '../../../../../util/playback_time_label.dart';
import '../../../../widgets/media_badge.dart';
import '../../../../widgets/offline_aware_image.dart';
import 'episode_tag.dart';

/// One episode in the Minimalist rail: the still with its number, the title,
/// and when the style wants them, the runtime, progress and description.
///
/// The number sits on the artwork rather than in front of the title, so a
/// child who can't read the title still has something to count along.
class MinimalistEpisodeCard extends StatefulWidget {
  // The rail reserves the room the title needs before the card is built, so
  // both sides read these rather than each writing the numbers out.
  static const double titleGap = 8;
  static const double titleLineHeight = 1.25;
  static const int titleMaxLines = 2;

  /// The face steps down on a card too narrow to carry the larger one.
  static double titleFontSize(double width) => width >= 240 ? 15 : 13;

  static const double descriptionGap = 4;
  static const double descriptionLineHeight = 1.35;
  static const int descriptionMaxLines = 2;

  static double descriptionFontSize(double width) => width >= 240 ? 14 : 13;

  // EmbX's caption, the same on every card width: BK's dp sizes (11.5 on 14,
  // 10.5 on 13, gaps of 7 and 3) times 1.2.
  static const double embxTitleGap = 8.4;
  static const double embxTitleSize = 13.8;
  static const double embxTitleLineHeight = 14 / 11.5;
  static const double embxMetaGap = 3.6;
  static const double embxMetaSize = 12.6;
  static const double embxMetaLineHeight = 13 / 10.5;

  /// The room the rail keeps under the still, at the faces a card [width]
  /// wide draws.
  static double textHeight(
    TextScaler scaler,
    double width, {
    required bool description,
    bool embx = false,
  }) {
    // EmbX's card: one title line and the date line under it, which can hold a
    // tag, in whole pixels as text lays out, or the title is clipped.
    if (embx) {
      final title = scaler.scale(embxTitleSize) * embxTitleLineHeight;
      final meta = scaler.scale(embxMetaSize);
      return embxTitleGap +
          title.ceilToDouble() +
          embxMetaGap +
          math
              .max(meta * embxMetaLineHeight, EpisodeTag.heightBeside(meta))
              .ceilToDouble();
    }
    final title = scaler.scale(titleFontSize(width)) * titleLineHeight;
    final body =
        scaler.scale(descriptionFontSize(width)) * descriptionLineHeight;
    return titleGap +
        title * titleMaxLines +
        (description ? descriptionGap + body * descriptionMaxLines : 0);
  }

  final AggregatedItem episode;
  final String? imageUrl;

  /// The episode's score as shown under the card: TMDB's on a show's page.
  final double? score;
  final double width;
  final bool isFocused;
  final bool isCurrent;

  /// The description under the title, or null for none. The rail decides,
  /// from the viewer's Hide Description setting, so every card keeps the same
  /// room.
  final String? description;

  /// Whether the still carries the runtime and the progress bar.
  final bool showDetails;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// EmbX's card: the season and episode, the title and the date and runtime
  /// sit under the still, which carries only a small watched mark and the
  /// progress bar.
  final bool embx;

  /// Draws the still too soft to make out, for an episode not started yet
  /// with Settings' spoiler blur on.
  final bool blurImage;

  const MinimalistEpisodeCard({
    super.key,
    required this.episode,
    required this.imageUrl,
    this.score,
    required this.width,
    this.isFocused = false,
    this.isCurrent = false,
    this.description,
    this.showDetails = false,
    this.onTap,
    this.onLongPress,
    this.embx = false,
    this.blurImage = false,
  });

  @override
  State<MinimalistEpisodeCard> createState() => _MinimalistEpisodeCardState();
}

class _MinimalistEpisodeCardState extends State<MinimalistEpisodeCard> {
  bool _hovered = false;

  bool get _highlighted =>
      PlatformDetection.isPc && InputModeTracker.pointerIsLive(context)
      ? _hovered
      : widget.isFocused || _hovered;

  @override
  Widget build(BuildContext context) {
    final thumbHeight = widget.width * 9 / 16;
    final episode = widget.episode;
    // "3-4" for a multi-episode file
    final number = episode.episodeNumberText;
    final runtime = widget.showDetails ? episode.runtime : null;
    final played = widget.showDetails ? episode.playedPercentage ?? 0 : 0.0;
    final description = widget.description ?? '';
    // The episode Resume or Play would start.
    final upNext = widget.embx && widget.isCurrent && !episode.isPlayed;
    final meta = _embxMeta(episode, widget.score, short: upNext);
    // The rail sits straight on the artwork, with no scrim under it, so the
    // text carries its own separation.
    const shadows = [
      Shadow(blurRadius: 8, color: Color(0xEB000000)),
      Shadow(blurRadius: 3, color: Color(0xD9000000)),
    ];

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: SizedBox(
          width: widget.width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // The border is painted over the artwork rather than around it.
              // Drawn around, it would make the focused card wider than its
              // neighbours and knock the rail's scrolling out of step.
              SizedBox(
                width: widget.width,
                height: thumbHeight,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: AppRadius.circular(14),
                    border: Border.all(
                      color: _highlighted
                          ? (widget.embx
                                ? AppColorScheme.accent
                                : AppColorScheme.onSurface)
                          // EmbX marks the current episode with its Up next
                          // tag, so the focus ring is the only outline.
                          : widget.isCurrent && !widget.embx
                              ? (AppColorScheme.edgeGlow
                                    ? AppColorScheme.accentSecondary
                                    : AppColorScheme.accent
                                          .withValues(alpha: 0.7))
                              : Colors.transparent,
                      width: 3,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: AppRadius.circular(14),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _buildImage(),
                        if (number != null && !widget.embx)
                          Positioned(
                            left: 8,
                            bottom: 8,
                            child: _StillBadge(label: number, fontSize: 17),
                          ),
                        if (runtime != null && runtime > Duration.zero && !widget.embx)
                          Positioned(
                            right: 8,
                            bottom: 8,
                            child: _StillBadge(
                              label: formatRuntimeShort(runtime),
                              fontSize: 13,
                            ),
                          ),
                        if (episode.isPlayed && widget.embx) ...[
                          const ColoredBox(color: Color(0x59000000)),
                          Positioned(
                            right: _WatchedCheck.inset(thumbHeight),
                            top: _WatchedCheck.inset(thumbHeight),
                            child: _WatchedCheck(
                              diameter: _WatchedCheck.diameterFor(thumbHeight),
                            ),
                          ),
                        ]
                        else if (episode.isPlayed)
                          const Positioned(
                            right: 8,
                            top: 8,
                            child: MediaWatchedBadge(size: 22),
                          ),
                        if (!episode.isPlayed && played > 0 && played.isFinite)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: LinearProgressIndicator(
                              value: (played / 100).clamp(0.0, 1.0),
                              minHeight: 4,
                              backgroundColor: AppColors.black.withValues(
                                alpha: 0.45,
                              ),
                              color: AppColorScheme.accent,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: widget.embx
                    ? MinimalistEpisodeCard.embxTitleGap
                    : MinimalistEpisodeCard.titleGap,
              ),
              // The rail reserves two lines at the font's nominal height, and
              // a two line title can lay out a pixel taller than that.
              Flexible(
                child: Text(
                  widget.embx ? _embxTitle(episode) : episode.name,
                  maxLines: widget.embx ? 1 : MinimalistEpisodeCard.titleMaxLines,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _highlighted
                        ? AppColorScheme.onSurface
                        : AppColorScheme.onSurface.withValues(
                            alpha: widget.embx ? 0.92 : 0.78,
                          ),
                    fontWeight: FontWeight.w600,
                    fontSize: widget.embx
                        ? MinimalistEpisodeCard.embxTitleSize
                        : MinimalistEpisodeCard.titleFontSize(widget.width),
                    height: widget.embx
                        ? MinimalistEpisodeCard.embxTitleLineHeight
                        : MinimalistEpisodeCard.titleLineHeight,
                    shadows: shadows,
                  ),
                ),
              ),
              if (widget.embx && (upNext || meta.isNotEmpty)) ...[
                const SizedBox(height: MinimalistEpisodeCard.embxMetaGap),
                Row(
                  children: [
                    if (upNext) ...[
                      EpisodeTag(
                        text: AppLocalizations.of(context).upNext.toUpperCase(),
                        color: AppColorScheme.onSurface,
                        fontSize: EpisodeTag.sizeBeside(
                          MinimalistEpisodeCard.embxMetaSize,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColorScheme.onSurface.withValues(
                            alpha: 0.7,
                          ),
                          fontWeight: FontWeight.w500,
                          fontSize: MinimalistEpisodeCard.embxMetaSize,
                          height: MinimalistEpisodeCard.embxMetaLineHeight,
                          shadows: shadows,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (description.isNotEmpty) ...[
                const SizedBox(height: MinimalistEpisodeCard.descriptionGap),
                Flexible(
                  child: Text(
                    description,
                    maxLines: MinimalistEpisodeCard.descriptionMaxLines,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColorScheme.onSurface.withValues(alpha: 0.75),
                      fontSize: MinimalistEpisodeCard.descriptionFontSize(
                        widget.width,
                      ),
                      height: MinimalistEpisodeCard.descriptionLineHeight,
                      shadows: shadows,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// "S02E01 · Redemption", or just the title for a special with no numbers.
  static String _embxTitle(AggregatedItem episode) {
    final season = episode.parentIndexNumber;
    final number = episode.indexNumber;
    if (season == null || number == null) return episode.name;
    final code =
        'S${season.toString().padLeft(2, '0')}E${number.toString().padLeft(2, '0')}';
    return '$code · ${episode.name}';
  }

  /// "Sep 24, 2009 · 43m · ★ 8.1", or [short] beside the tag: "Sep 24 · 43m".
  static String _embxMeta(
    AggregatedItem episode,
    double? score, {
    required bool short,
  }) {
    final date = episode.premiereDate;
    final runtime = episode.runtime;
    return [
      if (date != null)
        (short ? DateFormat.MMMd() : DateFormat.yMMMd()).format(date.toUtc()),
      if (runtime != null && runtime > Duration.zero)
        formatRuntimeShort(runtime),
      if (!short && score != null && score > 0)
        '★ ${score.toStringAsFixed(1)}',
    ].join(' · ');
  }

  Widget _buildImage() {
    final url = widget.imageUrl;
    if (url == null || url.isEmpty) return _placeholder();
    // A few pixels across, stretched over the card, blurs at no cost
    // where a blur filter would redraw every frame.
    return OfflineAwareImage(
      imageUrl: url,
      fit: BoxFit.cover,
      memCacheWidth: widget.blurImage ? 16 : null,
      filterQuality: widget.blurImage ? FilterQuality.medium : FilterQuality.low,
      placeholder: (_, _) => _placeholder(),
      errorWidget: (_, _, _) => _placeholder(),
    );
  }

  /// A flat tile rather than a stretched poster. A special with no still of
  /// its own should read as artwork that's missing, not as the wrong shape.
  Widget _placeholder() => ColoredBox(
    color: AppColorScheme.surfaceVariant,
    child: Center(
      child: Icon(
        Icons.movie_outlined,
        size: 28,
        color: AppColorScheme.onSurface.withValues(alpha: 0.35),
      ),
    ),
  );
}

/// BK's watched mark on an episode still: a green disc with a black check
/// over a dimmed still. BK sizes it from the still's height (a quarter of it,
/// 12 to 15 dp) and insets it by 4.5% of the still; BK's dp times 1.2 here.
class _WatchedCheck extends StatelessWidget {
  const _WatchedCheck({required this.diameter});

  final double diameter;

  static const _scale = 1.2;

  static double diameterFor(double stillHeight) =>
      (stillHeight / _scale * 0.25).round().clamp(24, 30) / 2 * _scale;

  static double inset(double stillHeight) =>
      (stillHeight / _scale * 0.09).round().clamp(8, 12) / 2 * _scale;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: diameter,
      child: const CustomPaint(painter: _WatchedCheckPainter()),
    );
  }
}

class _WatchedCheckPainter extends CustomPainter {
  const _WatchedCheckPainter();

  static const _disc = Color(0xFF00BC7D);

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2;
    final center = Offset(radius, radius);
    canvas.drawCircle(
      center.translate(0, 1),
      radius,
      Paint()
        ..color = const Color(0x66000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawCircle(center, radius, Paint()..color = _disc);
    // Lucide's Check (M20 6 9 17l-5-5) at 70% of the disc.
    final box = size.width * 0.70;
    final grid = box / 24;
    final origin = center - Offset(box / 2, box / 2);
    canvas.drawPath(
      Path()
        ..moveTo(origin.dx + 20 * grid, origin.dy + 6 * grid)
        ..lineTo(origin.dx + 9 * grid, origin.dy + 17 * grid)
        ..lineTo(origin.dx + 4 * grid, origin.dy + 12 * grid),
      Paint()
        ..color = Colors.black
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.25 * grid
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_WatchedCheckPainter oldDelegate) => false;
}

class _StillBadge extends StatelessWidget {
  final String label;
  final double fontSize;

  const _StillBadge({required this.label, required this.fontSize});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 1),
      decoration: BoxDecoration(
        color: AppColors.black.withValues(alpha: 0.78),
        borderRadius: AppRadius.circular(14),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: AppColorScheme.onSurface,
          fontWeight: FontWeight.w700,
          fontSize: fontSize,
        ),
      ),
    );
  }
}
