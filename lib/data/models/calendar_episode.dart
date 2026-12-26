import '../services/clean_backdrop_service.dart' show TmdbSchedule;

/// Which first episode a calendar card marks.
enum CalendarPremiere { series, season }

/// A show the viewer follows, with its air dates once they are in.
class CalendarShow {
  const CalendarShow({
    required this.tmdbId,
    required this.seriesId,
    required this.name,
    this.airTime,
    this.poster,
    this.episodes = const [],
    this.datesAt,
  });

  final String tmdbId;

  /// The show on the server, the copy its page opens on.
  final String seriesId;
  final String name;

  /// Minutes after midnight, in the network's own time zone.
  final int? airTime;

  /// TMDB's path to the poster.
  final String? poster;
  final List<CalendarEpisode> episodes;

  /// When the air dates were asked for; null until they have been.
  final DateTime? datesAt;

  /// Null for a show with no TMDB id, which has no dates to look up, and for
  /// one that has ended.
  static CalendarShow? fromServer(Map<String, dynamic> raw, String? tmdbId) {
    final id = raw['Id']?.toString() ?? '';
    if (id.isEmpty || tmdbId == null || raw['Status'] == 'Ended') return null;
    return CalendarShow(
      tmdbId: tmdbId,
      seriesId: id,
      name: raw['Name']?.toString() ?? '',
      airTime: parseAirTime(raw['AirTime']?.toString()),
    );
  }

  /// This show with the dates [known] already had.
  CalendarShow withDatesOf(CalendarShow? known) => CalendarShow(
    tmdbId: tmdbId,
    seriesId: seriesId,
    name: name,
    airTime: airTime,
    poster: known?.poster,
    episodes: known?.episodes ?? const [],
    datesAt: known?.datesAt,
  );

  CalendarShow withSchedule(TmdbSchedule schedule, DateTime at) => CalendarShow(
    tmdbId: tmdbId,
    seriesId: seriesId,
    name: name,
    airTime: airTime,
    poster: schedule.poster,
    datesAt: at,
    episodes: [
      for (final episode in schedule.episodes)
        if (DateTime.tryParse(episode.airDate) case final aired?)
          CalendarEpisode(
            season: episode.season,
            number: episode.number,
            title: episode.name,
            day: DateTime.utc(aired.year, aired.month, aired.day),
          ),
    ],
  );

  factory CalendarShow.fromJson(Map<String, dynamic> json) => CalendarShow(
    tmdbId: json['tmdb'] as String,
    seriesId: json['series'] as String,
    name: json['name'] as String,
    airTime: json['airTime'] as int?,
    poster: json['poster'] as String?,
    datesAt: DateTime.tryParse(json['datesAt'] as String? ?? ''),
    episodes: [
      for (final episode in json['episodes'] as List)
        CalendarEpisode.fromJson((episode as Map).cast<String, dynamic>()),
    ],
  );

  Map<String, dynamic> toJson() => {
    'tmdb': tmdbId,
    'series': seriesId,
    'name': name,
    'airTime': ?airTime,
    'poster': ?poster,
    'datesAt': ?datesAt?.toIso8601String(),
    'episodes': [for (final episode in episodes) episode.toJson()],
  };

  static final _airTime = RegExp(
    r'^(\d{1,2})(?:[:.](\d{2}))?(?::\d{2})?\s*([ap])?\.?m?\.?$',
    caseSensitive: false,
  );

  /// "9:00 PM", "9pm" and "21:00" as minutes after midnight. Null for anything
  /// else, and for midnight, which stands for "not known".
  static int? parseAirTime(String? text) {
    final match = _airTime.firstMatch(text?.trim() ?? '');
    if (match == null) return null;
    var hour = int.parse(match[1]!);
    final minute = int.parse(match[2] ?? '0');
    final half = match[3]?.toLowerCase();
    if (half == null && match[2] == null) return null;
    if (half != null) {
      if (hour < 1 || hour > 12) return null;
      hour = hour % 12 + (half == 'p' ? 12 : 0);
    }
    if (hour > 23 || minute > 59) return null;
    final total = hour * 60 + minute;
    return total == 0 ? null : total;
  }
}

/// One episode of a followed show, aired or still to come.
class CalendarEpisode {
  const CalendarEpisode({
    required this.season,
    required this.number,
    required this.day,
    this.title,
  });

  final int season;
  final int number;
  final String? title;

  /// The air date at midnight UTC, so day counts never trip over a clock
  /// change.
  final DateTime day;

  CalendarPremiere? get premiere => number != 1 || season < 1
      ? null
      : season == 1
      ? CalendarPremiere.series
      : CalendarPremiere.season;

  factory CalendarEpisode.fromJson(Map<String, dynamic> json) =>
      CalendarEpisode(
        season: json['s'] as int,
        number: json['e'] as int,
        title: json['t'] as String?,
        day: DateTime.parse(json['d'] as String),
      );

  Map<String, dynamic> toJson() => {
    's': season,
    'e': number,
    't': ?title,
    'd': day.toIso8601String(),
  };
}

/// One poster of a day.
class CalendarCard {
  const CalendarCard(this.show, this.episode);

  final CalendarShow show;
  final CalendarEpisode episode;

  String get key => '${show.tmdbId}|${episode.season}|${episode.number}';
}

/// The episodes of [shows] by day, each day in air order: by time, those
/// without one last, then by show and episode.
Map<DateTime, List<CalendarCard>> calendarDays(Iterable<CalendarShow> shows) {
  final days = <DateTime, List<CalendarCard>>{};
  for (final show in shows) {
    for (final episode in show.episodes) {
      (days[episode.day] ??= []).add(CalendarCard(show, episode));
    }
  }
  int airTime(CalendarCard card) => card.show.airTime ?? 24 * 60;
  for (final cards in days.values) {
    cards.sort((a, b) {
      final byTime = airTime(a).compareTo(airTime(b));
      if (byTime != 0) return byTime;
      final byShow = a.show.name.toLowerCase().compareTo(
        b.show.name.toLowerCase(),
      );
      if (byShow != 0) return byShow;
      final bySeason = a.episode.season.compareTo(b.episode.season);
      return bySeason != 0
          ? bySeason
          : a.episode.number.compareTo(b.episode.number);
    });
  }
  return days;
}
