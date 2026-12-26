import 'package:collection/collection.dart';

import '../services/clean_backdrop_service.dart';
import 'aggregated_item.dart';

/// Whether an episode the server has no file for airs today or later, or
/// aired before today.
enum EpisodeGapKind { upcoming, missing }

/// An episode TMDB lists for a season that the server has no file for, as
/// BK's season rail shows it.
class EpisodeGap {
  final int season;
  final int number;
  final String? name;
  final String? overview;

  /// The air date at midnight UTC, so day counts never trip over a clock
  /// change.
  final DateTime airDate;
  final String? still;
  final EpisodeGapKind kind;

  const EpisodeGap({
    required this.season,
    required this.number,
    required this.name,
    required this.overview,
    required this.airDate,
    required this.still,
    required this.kind,
  });

  String get key => 'gap|$season|$number';

  bool get upcoming => kind == EpisodeGapKind.upcoming;

  /// Days from [today] (midnight UTC) until it airs.
  int daysFrom(DateTime today) => airDate.difference(today).inDays;

  /// Today's local date at midnight UTC, to compare air dates with.
  static DateTime today() {
    final now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day);
  }

  /// The dated episodes of [tmdb] (one season, by number) that no file in
  /// [onServer] covers, in episode order: airing today or later is upcoming,
  /// earlier is missing.
  static List<EpisodeGap> fromTmdb(
    int season,
    Map<int, TmdbEpisode> tmdb,
    Set<int> onServer,
    DateTime today,
  ) {
    final gaps = <EpisodeGap>[];
    for (final MapEntry(key: number, value: episode) in tmdb.entries) {
      if (onServer.contains(number)) continue;
      final aired = DateTime.tryParse(episode.airDate ?? '');
      if (aired == null) continue;
      final day = DateTime.utc(aired.year, aired.month, aired.day);
      gaps.add(
        EpisodeGap(
          season: season,
          number: number,
          name: episode.name,
          overview: episode.overview,
          airDate: day,
          still: episode.still,
          kind: day.isBefore(today)
              ? EpisodeGapKind.missing
              : EpisodeGapKind.upcoming,
        ),
      );
    }
    return gaps..sort((a, b) => a.number.compareTo(b.number));
  }
}

/// One card of a season's rail.
sealed class EpisodeRailEntry {
  const EpisodeRailEntry();

  /// Stays the same across reloads, folds and unfolds.
  String get key;
}

class EpisodeEntry extends EpisodeRailEntry {
  final AggregatedItem episode;
  const EpisodeEntry(this.episode);

  @override
  String get key => '${episode.serverId}|${episode.id}';
}

/// A single upcoming or missing episode.
class GapEntry extends EpisodeRailEntry {
  final EpisodeGap gap;
  const GapEntry(this.gap);

  @override
  String get key => gap.key;
}

/// A run of more than [EpisodeRail.stackThreshold] missing episodes with no
/// other card between them.
class MissingRun {
  final List<EpisodeGap> gaps;
  const MissingRun(this.gaps);

  /// Keyed by its first episode, so its unfold state survives reloads.
  String get key => 'run|${first.season}|${first.number}';
  EpisodeGap get first => gaps.first;
  EpisodeGap get last => gaps.last;
}

/// A folded run of missing episodes.
class StackEntry extends EpisodeRailEntry {
  final MissingRun run;
  const StackEntry(this.run);

  @override
  String get key => run.key;
}

/// The card at either end of an unfolded run that folds it back. The first
/// takes the stack's key, so focus holds as the run unfolds.
class FoldEntry extends EpisodeRailEntry {
  final MissingRun run;
  final bool atEnd;
  const FoldEntry(this.run, {required this.atEnd});

  @override
  String get key => atEnd ? '${run.key}|end' : run.key;
}

/// BK's season rail: the episodes on the server with the season's gaps placed
/// among them by number, and long missing runs folded into a stack.
abstract final class EpisodeRail {
  /// Runs longer than this many missing episodes fold into one stack card.
  static const stackThreshold = 3;

  /// [episodes] (one season, in order) with [gaps] placed by number. A run is
  /// broken only by another card between its episodes, not by gaps in the
  /// numbering. Runs whose key is in [unfolded] show every episode between
  /// two Fold cards. At equal numbers the episode on the server comes first.
  static List<EpisodeRailEntry> build(
    List<AggregatedItem> episodes,
    List<EpisodeGap> gaps,
    Set<String> unfolded,
  ) {
    if (gaps.isEmpty) return [for (final e in episodes) EpisodeEntry(e)];

    final shown = <int>[
      for (final e in episodes) ...[?e.indexNumber, ?e.indexNumberEnd],
      for (final gap in gaps)
        if (gap.upcoming) gap.number,
    ];
    final inserts = <(int, EpisodeRailEntry)>[
      for (final gap in gaps)
        if (gap.upcoming) (gap.number, GapEntry(gap)),
    ];
    for (final run in _missingRuns(gaps, shown)) {
      if (run.gaps.length <= stackThreshold) {
        for (final gap in run.gaps) {
          inserts.add((gap.number, GapEntry(gap)));
        }
      } else if (unfolded.contains(run.key)) {
        inserts.add((run.first.number, FoldEntry(run, atEnd: false)));
        for (final gap in run.gaps) {
          inserts.add((gap.number, GapEntry(gap)));
        }
        inserts.add((run.last.number, FoldEntry(run, atEnd: true)));
      } else {
        inserts.add((run.first.number, StackEntry(run)));
      }
    }
    // Stable, so the Fold cards keep to their run's ends.
    mergeSort(inserts, compare: (a, b) => a.$1.compareTo(b.$1));

    final merged = <EpisodeRailEntry>[];
    var next = 0;
    for (final episode in episodes) {
      final number = episode.indexNumber;
      while (number != null &&
          next < inserts.length &&
          inserts[next].$1 < number) {
        merged.add(inserts[next++].$2);
      }
      merged.add(EpisodeEntry(episode));
    }
    for (; next < inserts.length; next++) {
      merged.add(inserts[next].$2);
    }
    return merged;
  }

  static List<MissingRun> _missingRuns(List<EpisodeGap> gaps, List<int> shown) {
    final runs = <List<EpisodeGap>>[];
    for (final gap in gaps) {
      if (gap.upcoming) continue;
      final previous = runs.lastOrNull?.last;
      final broken =
          previous == null ||
          shown.any((n) => n > previous.number && n < gap.number);
      if (broken) {
        runs.add([gap]);
      } else {
        runs.last.add(gap);
      }
    }
    return [for (final run in runs) MissingRun(run)];
  }
}
