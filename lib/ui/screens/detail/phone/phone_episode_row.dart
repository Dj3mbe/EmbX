import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/models/episode_gap.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../util/playback_time_label.dart';
import '../../../widgets/offline_aware_image.dart';
import '../minimalist/widgets/episode_gap_card.dart';
import 'phone_detail_parts.dart';

/// One row of a season on a phone: the still, then the episode's number and
/// name over its length and date. The row of the episode up next is filled.
class PhoneEpisodeRow extends StatelessWidget {
  const PhoneEpisodeRow({
    super.key,
    required this.episode,
    required this.imageUrl,
    required this.isCurrent,
    required this.blurImage,
    required this.onTap,
    required this.onPlay,
    required this.onLongPress,
    this.title,
  });

  final AggregatedItem episode;

  /// In place of the episode's number and name, outside its own season.
  final String? title;
  final String? imageUrl;
  final bool isCurrent;
  final bool blurImage;
  final VoidCallback onTap;

  /// A tap on the still.
  final VoidCallback onPlay;
  final VoidCallback onLongPress;

  static const stillWidth = 132.0;

  static String _title(AggregatedItem episode) {
    final number = episode.indexNumber;
    return number == null ? episode.name : '$number. ${episode.name}';
  }

  static String _facts(AggregatedItem episode, AppLocalizations l10n) {
    final runtime = episode.runtime;
    final position = episode.playbackPosition ?? Duration.zero;
    final left = runtime == null ? Duration.zero : runtime - position;
    final date = episode.premiereDate;
    return [
      if (runtime != null && runtime > Duration.zero)
        formatRuntimeShort(runtime),
      if (!episode.isPlayed &&
          position > Duration.zero &&
          left.inMinutes > 0)
        l10n.timeRemaining(formatRuntimeShort(left))
      else if (date != null)
        DateFormat.yMMMd().format(date.toUtc()),
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final played = episode.playedPercentage ?? 0;
    return _Row(
      filled: isCurrent,
      title: title ?? _title(episode),
      facts: [
        Text(_facts(episode, AppLocalizations.of(context)), style: _Row.faint),
      ],
      onTap: onTap,
      onLongPress: onLongPress,
      still: GestureDetector(
        onTap: onPlay,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _Still(url: imageUrl, blur: blurImage),
            if (episode.isPlayed)
              const Positioned(top: 7, right: 7, child: PhoneWatchedMark()),
            if (!episode.isPlayed && played > 0)
              Positioned(
                left: 9,
                right: 9,
                bottom: 8,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: (played / 100).clamp(0.0, 1.0),
                    minHeight: 4,
                    color: Colors.white,
                    backgroundColor: const Color(0x66FFFFFF),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The row of an episode the server has no file for: one still to air or
/// missing, a folded run of missing ones, or the row that folds it again.
class PhoneGapRow extends StatelessWidget {
  const PhoneGapRow({
    super.key,
    required this.entry,
    required this.imageUrl,
    required this.onTap,
  });

  final EpisodeRailEntry entry;
  final String? imageUrl;

  /// Null for a single episode, which has nothing to open.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (title, kind, facts) = switch (entry) {
      GapEntry(:final gap) => (
        gap.name == null ? '${gap.number}.' : '${gap.number}. ${gap.name}',
        gap.kind,
        gapDate(gap.airDate),
      ),
      StackEntry(:final run) => (
        runCount(run, l10n),
        EpisodeGapKind.missing,
        l10n.gapShowAll,
      ),
      FoldEntry(:final run) => (
        l10n.gapFold,
        EpisodeGapKind.missing,
        runCount(run, l10n),
      ),
      EpisodeEntry() => ('', EpisodeGapKind.missing, ''),
    };
    return _Row(
      title: title,
      dim: true,
      facts: [
        EpisodeGapTag(kind: kind, fontSize: 10.5),
        Flexible(child: Text(facts, maxLines: 1, style: _Row.faint)),
      ],
      onTap: onTap,
      still: Opacity(opacity: 0.4, child: _Still(url: imageUrl)),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.facts,
    required this.still,
    required this.onTap,
    this.onLongPress,
    this.filled = false,
    this.dim = false,
  });

  final String title;
  final List<Widget> facts;
  final Widget still;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool filled;
  final bool dim;

  static TextStyle get faint =>
      TextStyle(color: PhoneDetail.faint, fontSize: 13, height: 1.3);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: filled ? AppColorScheme.selectedFill : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: filled
            ? BorderSide(color: PhoneDetail.hairline)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: PhoneEpisodeRow.stillWidth,
                  height: PhoneEpisodeRow.stillWidth * 9 / 16,
                  child: still,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: dim ? PhoneDetail.faint : PhoneDetail.text,
                        fontSize: 14.5,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Row(spacing: 7, children: facts),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Still extends StatelessWidget {
  const _Still({required this.url, this.blur = false});

  final String? url;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final blank = ColoredBox(color: AppColorScheme.surfaceVariant);
    final url = this.url;
    if (url == null || url.isEmpty) return blank;
    return OfflineAwareImage(
      imageUrl: url,
      fit: BoxFit.cover,
      // A few pixels stretched over the row, as the TV's cards hide a still.
      memCacheWidth: blur ? 16 : null,
      filterQuality: blur ? FilterQuality.medium : FilterQuality.low,
      placeholder: (_, _) => blank,
      errorWidget: (_, _, _) => blank,
    );
  }
}
