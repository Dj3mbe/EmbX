import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:server_core/server_core.dart';

import '../../preference/preference_constants.dart' show CalendarList;
import '../../util/lab_timer.dart';
import '../models/calendar_episode.dart';
import 'clean_backdrop_service.dart';
import 'library_scope_service.dart';

/// Air dates of one [CalendarList] of shows that are still running, for the
/// Calendar screen: those the account follows, its favourites and any it has
/// watched an episode of, or the week's trending ones that the server has.
///
/// The server is only asked which shows those are. The dates come from
/// embx-helper, are asked for once a day per show, and are kept on the device
/// so the screen opens on them. Nothing loads until the screen shows the list.
class EpisodeCalendar extends ChangeNotifier {
  EpisodeCalendar(this._client, this._libraries, this.list);

  static final _current = <CalendarList, EpisodeCalendar>{};

  /// The signed-in account's calendar of [list], kept between visits.
  static EpisodeCalendar of(
    MediaServerClient client,
    LibraryScopeService libraries,
    CalendarList list,
  ) {
    final kept = _current[list];
    if (kept != null &&
        identical(kept._client, client) &&
        kept._account == _accountOf(client)) {
      return kept;
    }
    return _current[list] = EpisodeCalendar(client, libraries, list);
  }

  static const _datesFor = Duration(hours: 24);
  static const _seriesFields = 'ProviderIds,Status';
  static const _seriesLimit = 500;

  /// Series named in one request, which keeps its address short.
  static const _idsPerRequest = 80;

  final MediaServerClient _client;
  final LibraryScopeService _libraries;
  final CalendarList list;
  late final String _account = _accountOf(_client);

  static String _accountOf(MediaServerClient client) =>
      '${client.baseUrl}|${client.userId}';

  /// The list's shows by TMDB id.
  var _shows = <String, CalendarShow>{};
  DateTime? _listedAt;
  Map<DateTime, List<CalendarCard>> _days = const {};
  Future<void>? _restored;
  Future<void>? _loading;

  /// The server's address, as the app's pages name it.
  String get serverId => _client.baseUrl;

  /// Today at midnight UTC, as [CalendarEpisode.day] has days.
  static DateTime get today {
    final now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day);
  }

  /// The cards of [day], in air order.
  List<CalendarCard> on(DateTime day) => _days[day] ?? const [];

  /// The first card airing after [day], from the dates already held.
  CalendarCard? firstAfter(DateTime day) {
    DateTime? next;
    for (final date in _days.keys) {
      if (date.isAfter(day) && (next == null || date.isBefore(next))) {
        next = date;
      }
    }
    return next == null ? null : _days[next]!.first;
  }

  /// Whether a show's dates are still to come for the first time.
  bool get isLoading =>
      _loading != null &&
      (_listedAt == null || _shows.values.any((show) => show.datesAt == null));

  /// Whether nothing could be loaded, now or before.
  bool get failed =>
      _loading == null &&
      (_listedAt == null ||
          (_shows.isNotEmpty &&
              _shows.values.every((show) => show.datesAt == null)));

  /// Whether the list has no running show.
  bool get hasNoShows => _listedAt != null && _shows.isEmpty;

  /// How long the list of shows stands before it is asked for again.
  Duration get _listedFor => switch (list) {
    CalendarList.following => const Duration(hours: 1),
    CalendarList.trending => const Duration(hours: 24),
  };

  /// Brings the calendar up to date, asking only for what is missing or old.
  Future<void> load(String tmdbApiKey) =>
      _loading ??= _load(tmdbApiKey).whenComplete(() {
        _loading = null;
        notifyListeners();
      });

  Future<void> _load(String tmdbApiKey) async {
    LabTimer.start('calendar');
    await (_restored ??= _restore());
    var changed = false;
    if (!_isFresh(_listedAt, _listedFor)) {
      try {
        final listed = await switch (list) {
          CalendarList.following => _askFollowed(),
          CalendarList.trending => _askTrending(tmdbApiKey),
        };
        _shows = {
          for (final show in await _visibleShows(listed))
            show.tmdbId: show.withDatesOf(_shows[show.tmdbId]),
        };
        _listedAt = DateTime.now();
        changed = true;
        LabTimer.lap('calendar', 'Calendar, ${_shows.length} ${list.name} shows');
        _arrange();
      } catch (e) {
        debugPrint('[Calendar] ${list.name} shows: $e');
      }
    }
    final due = [
      for (final show in _shows.values)
        if (!_isFresh(show.datesAt, _datesFor)) show.tmdbId,
    ];
    const size = CleanBackdropService.schedulesPerRequest;
    // Four requests at a time, so a long list doesn't crowd out the pictures.
    for (var i = 0; i < due.length; i += size * 4) {
      final found = await Future.wait([
        for (var from = i; from < due.length && from < i + size * 4; from += size)
          CleanBackdropService.instance.schedules(
            due.skip(from).take(size).toList(),
            tmdbApiKey,
          ),
      ]);
      final now = DateTime.now();
      for (final MapEntry(key: id, value: schedule)
          in found.expand((batch) => batch.entries)) {
        if (_shows[id] case final show?) {
          _shows[id] = show.withSchedule(schedule, now);
          changed = true;
        }
      }
      _arrange();
    }
    if (!changed) return;
    LabTimer.stop('calendar', 'Calendar, dates for ${due.length} shows');
    await _save();
  }

  static bool _isFresh(DateTime? at, Duration life) =>
      at != null && DateTime.now().difference(at) < life;

  /// Favourites, shows watched to the last episode there is, and shows with a
  /// next episode waiting. Between them that is every show the account has
  /// started, for three requests, and a fourth to name the last kind.
  Future<Map<String, Map<String, dynamic>>> _askFollowed() async {
    final items = _client.itemsApi;
    final (favorites, watched, nextUp) = await (
      _askSeries((fields) => items.getItems(
        includeItemTypes: const ['Series'],
        recursive: true,
        isFavorite: true,
        seriesStatus: const ['Continuing'],
        limit: _seriesLimit,
        fields: fields,
        enableUserData: false,
        enableTotalRecordCount: false,
      )),
      _askSeries((fields) => items.getItems(
        includeItemTypes: const ['Series'],
        recursive: true,
        filters: const ['IsPlayed'],
        seriesStatus: const ['Continuing'],
        limit: _seriesLimit,
        fields: fields,
        enableUserData: false,
        enableTotalRecordCount: false,
      )),
      items.getNextUp(limit: 200, fields: 'SeriesId'),
    ).wait;

    final series = {
      for (final raw in [...favorites, ...watched]) '${raw['Id']}': raw,
    };
    final started = {
      for (final raw in _itemsOf(nextUp))
        if (raw['SeriesId'] != null) '${raw['SeriesId']}',
    }.difference(series.keys.toSet()).toList();
    for (var i = 0; i < started.length; i += _idsPerRequest) {
      final ids = started.skip(i).take(_idsPerRequest).toList();
      for (final raw in await _askSeries((fields) => _named(ids, fields))) {
        series['${raw['Id']}'] = raw;
      }
    }
    return series;
  }

  /// The week's trending shows that the server has, for one request to it.
  Future<Map<String, Map<String, dynamic>>> _askTrending(
    String tmdbApiKey,
  ) async {
    final trending = await CleanBackdropService.instance.trendingShows(
      tmdbApiKey,
    );
    if (trending.isEmpty) return const {};
    final found = await _askSeries((fields) => _client.itemsApi.getItems(
      includeItemTypes: const ['Series'],
      recursive: true,
      anyProviderIdEquals: [for (final id in trending) 'tmdb.$id'].join(','),
      // Room for a 4K and an HD copy of each, and a bound on the answer of a
      // server that ignores the filter.
      limit: trending.length * 3,
      fields: fields,
      enableUserData: false,
      enableTotalRecordCount: false,
    ));
    final wanted = trending.toSet();
    return {
      for (final raw in found)
        if (wanted.contains(CleanBackdropService.tmdbIdOf(raw)))
          '${raw['Id']}': raw,
    };
  }

  /// The running shows among [listed], a server's series by id, without those
  /// in a library the viewer has hidden.
  Future<List<CalendarShow>> _visibleShows(
    Map<String, Map<String, dynamic>> listed,
  ) async {
    final series = {...listed};
    for (final library in await _libraries.hiddenLibraryIds(const ['Series'])) {
      final ids = series.keys.toList();
      for (var i = 0; i < ids.length; i += _idsPerRequest) {
        final hidden = await _named(
          ids.skip(i).take(_idsPerRequest).toList(),
          null,
          library: library,
        );
        for (final raw in _itemsOf(hidden)) {
          series.remove('${raw['Id']}');
        }
      }
    }

    // A show's 4K and HD copies share a TMDB id, so one of them stands for it.
    final shows = <String, CalendarShow>{};
    for (final raw in series.values) {
      final show = CalendarShow.fromServer(
        raw,
        CleanBackdropService.tmdbIdOf(raw),
      );
      if (show != null) shows.putIfAbsent(show.tmdbId, () => show);
    }
    return shows.values.toList();
  }

  Future<Map<String, dynamic>> _named(
    List<String> ids,
    String? fields, {
    String? library,
  }) => _client.itemsApi.getItems(
    ids: ids,
    parentId: library,
    recursive: library == null ? null : true,
    fields: fields,
    enableUserData: false,
    enableTotalRecordCount: false,
  );

  /// [ask]s for series with their air times, or without them from a server
  /// that turns that field down.
  static Future<List<Map<String, dynamic>>> _askSeries(
    Future<Map<String, dynamic>> Function(String fields) ask,
  ) async {
    try {
      return _itemsOf(await ask('$_seriesFields,AirTime'));
    } on DioException catch (e) {
      if (e.response?.statusCode != 400) rethrow;
      return _itemsOf(await ask(_seriesFields));
    }
  }

  static List<Map<String, dynamic>> _itemsOf(Map<String, dynamic> answer) => [
    for (final raw in answer['Items'] as List? ?? const [])
      (raw as Map).cast<String, dynamic>(),
  ];

  void _arrange() {
    _days = calendarDays(_shows.values);
    notifyListeners();
  }

  // Saved on the device, best effort.

  Future<String> _path() async {
    final name = switch (list) {
      CalendarList.following => 'episode_calendar',
      CalendarList.trending => 'trending_calendar',
    };
    return '${(await getApplicationSupportDirectory()).path}/$name.json';
  }

  // Off the UI thread, since a long list takes a weak stick a few frames.
  static Future<Object?> _read(String path) =>
      Isolate.run(() => jsonDecode(File(path).readAsStringSync()));

  static Future<void> _write(String path, Map<String, dynamic> calendar) =>
      Isolate.run(() => File(path).writeAsStringSync(jsonEncode(calendar)));

  Future<void> _restore() async {
    try {
      final saved = await _read(await _path());
      if (saved is! Map || saved['account'] != _account) return;
      final shows = [
        for (final json in saved['shows'] as List)
          CalendarShow.fromJson((json as Map).cast<String, dynamic>()),
      ];
      _shows = {for (final show in shows) show.tmdbId: show};
      _listedAt = DateTime.tryParse(saved['followedAt'] as String? ?? '');
      LabTimer.lap('calendar', 'Calendar, saved list');
      _arrange();
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      await _write(await _path(), {
        'account': _account,
        'followedAt': _listedAt?.toIso8601String(),
        'shows': [for (final show in _shows.values) show.toJson()],
      });
    } catch (_) {}
  }
}
