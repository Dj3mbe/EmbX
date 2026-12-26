import '../models/calendar_entry.dart';
import '../repositories/calendar_repository.dart';
import 'sample_catalog.dart';

/// The calendar for the sample server: the sample series' episodes airing
/// one a day through the coming week, and its movies coming out digitally.
class SampleCalendarRepository extends CalendarRepository {
  SampleCalendarRepository(super.client, this._catalog);

  final SampleCatalog _catalog;

  @override
  Future<CalendarResult> load({
    required DateTime start,
    required DateTime end,
    bool unmonitored = false,
    bool refresh = false,
  }) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 20);
    final entries = <CalendarEntry>[];
    var day = 0;
    for (final entry in _catalog.entries) {
      if (entry.type == 'Episode') {
        final series = _catalog.byId(entry.row.seriesId ?? '');
        entries.add(
          CalendarEntry(
            key: 'sample:${entry.id}',
            kind: CalendarEntryKind.episode,
            release: CalendarRelease.airing,
            date: today.add(Duration(days: day++ - 1)),
            hasTime: true,
            title: entry.row.seriesName ?? series?.row.name ?? '',
            episodeTitle: entry.row.name,
            seasonNumber: entry.row.parentIndexNumber,
            episodeNumber: entry.row.indexNumber,
            overview: entry.metadata['Overview'] as String?,
            posterUrl: series?.row.posterPath,
            backdropUrl: series?.row.backdropPath,
            stillUrl: entry.row.thumbPath ?? entry.row.posterPath,
            network: 'EmbX',
            runtimeMinutes: 25,
            itemId: entry.row.seriesId,
          ),
        );
      } else if (entry.type == 'Movie' && day < 12) {
        entries.add(
          CalendarEntry(
            key: 'sample:${entry.id}',
            kind: CalendarEntryKind.movie,
            release: CalendarRelease.digital,
            date: DateTime(now.year, now.month, now.day + day++),
            hasTime: false,
            title: entry.row.name,
            overview: entry.metadata['Overview'] as String?,
            posterUrl: entry.row.posterPath,
            backdropUrl: entry.row.backdropPath,
            year: entry.metadata['ProductionYear'] as int?,
          ),
        );
      }
    }
    entries.sort((a, b) => a.date.compareTo(b.date));
    return CalendarResult([
      for (final entry in entries)
        if (!entry.day.isBefore(start) && entry.day.isBefore(end)) entry,
    ]);
  }

  @override
  Future<Map<String, CalendarSeriesProgress>> seriesProgress(
    Set<String> seriesIds,
  ) async => const {};

  @override
  Future<Set<String>> reminderKeys({bool refresh = false}) async => const {};

  @override
  Future<bool> setReminder(CalendarEntry entry, bool on) async => false;
}
