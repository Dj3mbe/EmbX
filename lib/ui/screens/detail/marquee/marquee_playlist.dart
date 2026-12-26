import '../../../../data/models/aggregated_item.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../util/playback_time_label.dart';
import 'marquee_series.dart';

/// The ticket's stub on a playlist page: how many items it holds. Null until
/// there is something to count.
String? marqueePlaylistStub(
  List<AggregatedItem> items,
  AppLocalizations l10n,
) => items.isEmpty ? null : l10n.marqueeItemCount(items.length);

/// What a playlist holds, by kind: "1 film", "2 episodes", in that order.
/// Other kinds are left out.
List<String> marqueePlaylistKinds(
  List<AggregatedItem> items,
  AppLocalizations l10n,
) {
  int count(bool Function(AggregatedItem) test) => items.where(test).length;
  final films = count((i) => i.type == 'Movie');
  final episodes = count((i) => i.type == 'Episode');
  return [
    if (films > 0) l10n.marqueeFilmCount(films),
    if (episodes > 0) l10n.episodeCount(episodes),
  ];
}

/// The line under a playlist entry's title: a film's year, an episode's
/// show and number.
String? marqueeEntryLine(AggregatedItem item, AppLocalizations l10n) {
  final parts = switch (item.type) {
    'Movie' => [l10n.movie, if (item.productionYear case final y?) '$y'],
    'Episode' => [
      ?item.seriesName,
      ?(marqueeEpisodeCode(item, l10n) ??
          switch (item.indexNumber) {
            final e? => l10n.marqueeEpisodeNumber(e),
            null => null,
          }),
    ],
    _ => [if (item.productionYear case final y?) '$y'],
  };
  return parts.isEmpty ? null : parts.join(' · ');
}

/// An entry's length as a clock reads it ("1:54:34"), or null.
String? marqueeEntryLength(AggregatedItem item, String Function(Duration) at) {
  final runtime = item.runtime;
  return runtime == null || runtime <= Duration.zero ? null : at(runtime);
}

/// The total of [items] in short form ("1h 14m"), or null when unknown.
String? marqueeTotalLabel(Iterable<AggregatedItem> items) {
  final total = items.fold(
    Duration.zero,
    (sum, i) => sum + (i.runtime ?? Duration.zero),
  );
  return total > Duration.zero ? formatRuntimeShort(total) : null;
}
