import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/viewmodels/item_detail_view_model.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../preference/detail_metadata_layout.dart';
import '../../../../preference/user_preferences.dart';
import '../../../../util/playback_time_label.dart';
import '../../../widgets/status_pill.dart';
import '../detail_metadata_parts.dart';
import '../item_detail_screen.dart';
import '../upcoming_episode_badge.dart';
import 'marquee_layout.dart';
import 'marquee_playlist.dart';
import 'marquee_theme.dart';

/// Whether [entry] draws as a pill rather than as text.
bool marqueeInfoIsPill(DetailMetadataItem entry) => switch (entry) {
  DetailMetadataItem.status || DetailMetadataItem.upcomingEpisodeDate => true,
  _ => false,
};

/// The user's info line entries split into text first and pills after, each
/// group in the user's order.
({List<DetailMetadataItem> text, List<DetailMetadataItem> pills})
marqueeInfoGroups(Iterable<DetailMetadataItem> ordered) => (
  text: [
    for (final e in ordered)
      if (!marqueeInfoIsPill(e)) e,
  ],
  pills: [
    for (final e in ordered)
      if (marqueeInfoIsPill(e)) e,
  ],
);

/// Which of the info line's entries a [MarqueeInfoLine] draws.
enum MarqueeInfoParts { all, text, pills }

/// The info line under the title: the text entries joined by "·", then the
/// pills side by side. On the phone the pills go on a second line.
class MarqueeInfoLine extends StatelessWidget {
  final AggregatedItem item;
  final ItemDetailViewModel vm;

  /// The version picked for [item], whose runtime the line shows.
  final String? selectedMediaSourceId;
  final MarqueeMetrics metrics;

  /// A show's Series tab draws its pills after the Seasons title, and a
  /// title not in the library beside the strip.
  final MarqueeInfoParts parts;

  /// Room after the pills, only when there are some (pills only).
  final double endGap;

  const MarqueeInfoLine({
    super.key,
    required this.item,
    required this.vm,
    this.selectedMediaSourceId,
    required this.metrics,
    this.parts = MarqueeInfoParts.all,
    this.endGap = 0,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = GetIt.instance<UserPreferences>();
    final hidden = detailMetadataLayout.hidden(prefs);
    final ordered = [
      for (final e in detailMetadataLayout.ordered(
        DetailMetadataItem.values,
        (e) => e.id,
        prefs,
      ))
        if (!hidden.contains(e.id)) e,
    ];
    final groups = marqueeInfoGroups(ordered);
    final data = detailMetadataParts(
      item,
      prefs: prefs,
      locale: Localizations.localeOf(context).toString(),
      mediaSource: selectedMediaSourceForItem(item, selectedMediaSourceId),
      upcoming: vm.upcomingEpisode,
    );

    final textEntries = parts == MarqueeInfoParts.pills
        ? const <DetailMetadataItem>[]
        : groups.text;
    final texts = [
      for (final e in textEntries) ..._textOf(e, data, context, l10n, prefs),
    ];
    final pills = parts == MarqueeInfoParts.text
        ? const <Widget>[]
        : [for (final e in groups.pills) ?_pillOf(e, data, context, l10n)];
    if (texts.isEmpty && pills.isEmpty) return const SizedBox.shrink();
    final m = metrics;
    if (parts == MarqueeInfoParts.pills) {
      return Padding(
        padding: EdgeInsetsDirectional.only(end: endGap),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8 * m.scale,
          runSpacing: 4,
          children: pills,
        ),
      );
    }

    final style = TextStyle(
      fontSize: m.infoFont,
      fontWeight: FontWeight.w600,
      color: MarqueeTheme.muted,
    );
    final line = texts.isEmpty
        ? null
        : Text(
            texts.join(' · '),
            maxLines: m.isPhone ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            textAlign: m.isPhone ? TextAlign.center : TextAlign.start,
            style: style,
          );
    if (m.isPhone) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          ?line,
          if (pills.isNotEmpty)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: pills,
            ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8 * m.scale,
      children: [
        if (line != null) Flexible(child: line),
        ...pills,
      ],
    );
  }

  List<String> _textOf(
    DetailMetadataItem entry,
    List<DetailMetadataPart> data,
    BuildContext context,
    AppLocalizations l10n,
    UserPreferences prefs,
  ) {
    switch (entry) {
      case DetailMetadataItem.year when item.type == 'BoxSet':
        return [?marqueeYearSpan(vm.collectionItems)];
      case DetailMetadataItem.runtimeAndSeasons when item.type == 'BoxSet':
        // How many films, then their total time.
        final films = vm.collectionItems;
        if (films.isEmpty) return const [];
        return [
          l10n.marqueeFilmCount(films.length),
          ?marqueeTotalLabel(films),
        ];
      case DetailMetadataItem.year:
        return [for (final p in data.whereType<ReleaseDatePart>()) p.text];
      case DetailMetadataItem.parentalRating:
        return [for (final p in data.whereType<RatingPart>()) p.rating];
      case DetailMetadataItem.runtimeAndSeasons:
        if (item.type == 'Series') {
          return [
            for (final p in data.whereType<SeasonCountPart>())
              l10n.seasonCount(p.count),
          ];
        }
        // A playlist counts what it holds, then its total time, with no
        // "Ends at": "13 items · 21h 14m".
        if (item.type == 'Playlist') {
          final items = vm.tracks;
          if (items.isEmpty) return const [];
          return [
            l10n.marqueeItemCount(items.length),
            ?marqueeTotalLabel(items),
          ];
        }
        final part = data.whereType<RuntimePart>().firstOrNull;
        if (part == null) return const [];
        final runtime = part.runtime;
        if (part.endsAt == null) return [formatRuntimeShort(runtime)];
        final ends = formatPlaybackEndsAt(
          context,
          position: item.playbackPosition ?? Duration.zero,
          duration: runtime,
          use24Hour: prefs.get(UserPreferences.use24HourClock),
        );
        return [formatRuntimeShort(runtime), if (ends.isNotEmpty) ends];
      case DetailMetadataItem.genres:
        return [for (final p in data.whereType<GenresPart>()) p.genres.join(', ')];
      default:
        return const [];
    }
  }

  Widget? _pillOf(
    DetailMetadataItem entry,
    List<DetailMetadataPart> data,
    BuildContext context,
    AppLocalizations l10n,
  ) {
    switch (entry) {
      case DetailMetadataItem.status:
        final status = data.whereType<SeriesStatusPart>().firstOrNull?.status;
        if (status == null) return null;
        return SeriesStatusPill(
          status: status,
          fontSize: StatusPill.size * metrics.scale,
        );
      case DetailMetadataItem.upcomingEpisodeDate:
        final upcoming = data.whereType<UpcomingEpisodePart>().firstOrNull;
        if (upcoming == null) return null;
        return UpcomingEpisodeBadge(
          text: upcoming.info.format(context),
          fontSize: StatusPill.size * metrics.scale,
        );
      default:
        return null;
    }
  }
}

/// "2001–2003" from the titles' years, one year when they agree, null with
/// none.
String? marqueeYearSpan(List<AggregatedItem> items) {
  final years = [for (final i in items) ?i.productionYear];
  if (years.isEmpty) return null;
  years.sort();
  return years.first == years.last
      ? '${years.first}'
      : '${years.first}–${years.last}';
}

