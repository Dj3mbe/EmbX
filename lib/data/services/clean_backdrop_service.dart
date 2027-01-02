import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../preference/user_preferences.dart';
import '../../util/device_performance.dart';
import '../models/aggregated_item.dart';
import 'media_server_client_factory.dart';

/// What TMDB has for a title: its textless backdrop, its English (or
/// language-free) logo and its TMDB score.
typedef TmdbArt = ({String? backdrop, String? logo, double? score});

typedef ArtLookup = Future<TmdbArt?> Function(
  String type,
  String tmdbId,
  String apiKey,
);

/// An episode as TMDB has it: its still, TMDB score, title, description and
/// air date (`YYYY-MM-DD`).
typedef TmdbEpisode = ({
  String? still,
  double? score,
  String? name,
  String? overview,
  String? airDate,
});

/// One dated episode of a show, for the Calendar.
typedef TmdbDatedEpisode = ({
  int season,
  int number,
  String? name,
  String airDate,
});

/// A show's poster path and the episodes of the seasons it is in: the last to
/// air and the next.
typedef TmdbSchedule = ({String? poster, List<TmdbDatedEpisode> episodes});

/// A title's own backdrop, the textless one, for places where the server's
/// copy has a third party's rating overlay stamped on it, with its logo and
/// TMDB score. Asked of embx-helper first (fanart.tv, then TMDB, cached at the
/// edge), then of TMDB directly; callers fall back to the server's art. An
/// answer is kept on the device for [_keptFor], so a title shows its art at
/// once after a restart too.
class CleanBackdropService {
  CleanBackdropService({ArtLookup? lookup}) {
    _ask = lookup ?? _fetchArt;
  }

  static final instance = CleanBackdropService();

  static const _imageBase = 'https://image.tmdb.org/t/p/';
  static const _storeKey = 'embx_backdrops';
  static const _keptFor = Duration(days: 30);
  static const _kept = 300;

  static const _helperKey = String.fromEnvironment('EMBX_HELPER_KEY');

  /// How long the helper is skipped after it fails, so a helper that is down
  /// costs one timeout a minute rather than one per title.
  static const _helperRest = Duration(minutes: 1);

  final _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 2),
      receiveTimeout: const Duration(seconds: 2),
    ),
  );
  final _helper = Dio(
    BaseOptions(
      baseUrl: 'https://embx-helper.dddrumzzz.workers.dev',
      connectTimeout: const Duration(seconds: 2),
      receiveTimeout: const Duration(seconds: 3),
      headers: {'X-EmbX-Key': _helperKey},
    ),
  );
  late final ArtLookup _ask;
  DateTime _helperBackAt = DateTime(0);
  final _asking = <String, Future<TmdbArt?>>{};

  /// Every answer, as it came, by `type:id`, the last used at the end. [keep]
  /// is when it was given, or null for one that is only for this session.
  final _answered = <String, ({TmdbArt art, DateTime? keep})>{};
  Future<void>? _loading;
  Timer? _save;
  final _showRefs = <String, Future<({String type, String id})?>>{};

  /// The TMDB ids [_showRefs] has found, by show id, for a show's page drawn
  /// from one of its episodes before the show itself has loaded.
  final _showTmdbIds = <String, String>{};

  String? knownShowTmdbId(String showId) => _showTmdbIds[showId];

  void _rememberShow(String showId, String tmdbId) {
    if (_showTmdbIds.length >= 500) _showTmdbIds.remove(_showTmdbIds.keys.first);
    _showTmdbIds[showId] = tmdbId;
  }

  /// Why the last lookup came back empty, for the Lab info line.
  String lastFailure = '';

  /// Reads what earlier sessions found. Cheap, and safe to call again.
  Future<void> load() => _loading ??= _read();

  Future<void> _read() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_storeKey);
      if (raw == null) return;
      final oldest = DateTime.now().subtract(_keptFor);
      final stored = jsonDecode(raw) as Map;
      for (final MapEntry(:key, :value) in stored.entries) {
        final [backdrop, logo, score, keep] = value as List;
        final given = DateTime.fromMillisecondsSinceEpoch(keep as int);
        if (given.isBefore(oldest)) continue;
        _answered['$key'] = (
          art: (
            backdrop: backdrop as String?,
            logo: logo as String?,
            score: (score as num?)?.toDouble(),
          ),
          keep: given,
        );
      }
    } catch (_) {}
  }

  void _saveSoon() {
    _save?.cancel();
    _save = Timer(const Duration(seconds: 2), () async {
      try {
        await (await SharedPreferences.getInstance()).setString(
          _storeKey,
          jsonEncode({
            for (final MapEntry(:key, value: (:art, :keep))
                in _answered.entries)
              if (keep != null)
                key: [
                  art.backdrop,
                  art.logo,
                  art.score,
                  keep.millisecondsSinceEpoch,
                ],
          }),
        );
      } catch (_) {}
    });
  }

  /// What TMDB already answered for a title, for a page's first frame.
  TmdbArt? answered({required String type, required String tmdbId}) =>
      _sized(_answered['$type:$tmdbId']?.art);

  /// The art for a card: a film's own, or its show's for a show, season or
  /// episode. An episode's show is asked of the server once and remembered.
  Future<TmdbArt?> forItem(AggregatedItem item, String apiKey) async {
    final ref = await refFor(item);
    if (ref == null) return null;
    return lookup(type: ref.type, tmdbId: ref.id, apiKey: apiKey);
  }

  /// The TMDB id in an item's provider ids, whatever case the server uses.
  static String? tmdbIdOf(Map raw) {
    final ids = raw['ProviderIds'];
    if (ids is! Map) return null;
    for (final MapEntry(:key, :value) in ids.entries) {
      if (key.toString().toLowerCase() == 'tmdb') {
        final id = value?.toString() ?? '';
        return id.isEmpty ? null : id;
      }
    }
    return null;
  }

  Future<({String type, String id})?> refFor(AggregatedItem item) async {
    final type = item.type == 'Movie' ? 'movie' : 'tv';
    final showId = switch (item.type) {
      'Movie' || 'Series' => item.id,
      'Episode' || 'Season' => item.seriesId,
      _ => null,
    };
    if (showId == null) return null;
    if (item.type == 'Movie' || item.type == 'Series') {
      final own = tmdbIdOf(item.rawData);
      if (own != null) {
        if (item.type == 'Series') _rememberShow(showId, own);
        return (type: type, id: own);
      }
    }
    if (_showRefs.length >= 500) _showRefs.remove(_showRefs.keys.first);
    return _showRefs[showId] ??= _askServer(item.serverId, showId, type);
  }

  Future<({String type, String id})?> _askServer(
    String serverId,
    String showId,
    String type,
  ) async {
    try {
      final raw = await GetIt.instance<MediaServerClientFactory>()
          .clientForServerOrActive(serverId)
          .itemsApi
          .getItem(showId, fields: 'ProviderIds');
      final id = tmdbIdOf(raw);
      if (id == null) return null;
      _rememberShow(showId, id);
      return (type: type, id: id);
    } catch (_) {
      // Unreachable is not the same as no id: ask again next time.
      _showRefs.remove(showId);
      return null;
    }
  }

  /// Null when TMDB can't be reached. [type] is `movie`, `tv` or
  /// `collection`.
  Future<TmdbArt?> lookup({
    required String type,
    required String tmdbId,
    required String apiKey,
  }) async {
    await load();
    final key = '$type:$tmdbId';
    final known = _answered.remove(key);
    if (known != null) return _sized((_answered[key] = known).art);
    // A failed call is tried again next time.
    final art = await (_asking[key] ??= _ask(type, tmdbId, apiKey));
    _asking.remove(key);
    if (art == null) return null;
    if (!_answered.containsKey(key)) _remember(key, art);
    return _sized(art);
  }

  void _remember(String key, TmdbArt art) {
    if (_answered.length >= _kept) _answered.remove(_answered.keys.first);
    // A title with no picture yet may get one, and TMDB only stands in while
    // the helper is down, so neither is kept past this session.
    final keeps = art.backdrop != null && !_helperRests;
    _answered[key] = (art: art, keep: keeps ? DateTime.now() : null);
    if (keeps) _saveSoon();
  }

  bool get _helperRests => DateTime.now().isBefore(_helperBackAt);

  /// The helper's answer, or null when it is off, resting or fails.
  Future<Map?> _askHelper(
    String path, [
    Map<String, Object>? query,
    Duration? wait,
  ]) async {
    if (_helperKey.isEmpty || _helperRests) {
      return null;
    }
    try {
      final response = await _helper.get<Object?>(
        path,
        queryParameters: query,
        options: wait == null ? null : Options(receiveTimeout: wait),
      );
      final data = response.data;
      if (data is Map) return data;
      lastFailure = 'helper: bad answer';
    } on DioException catch (e) {
      lastFailure = 'helper: ${e.response?.statusCode ?? e.type.name}';
    } catch (_) {
      lastFailure = 'helper: error';
    }
    _helperBackAt = DateTime.now().add(_helperRest);
    return null;
  }

  static String? _text(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  Future<TmdbArt?> _fetchArt(String type, String tmdbId, String apiKey) async {
    // The helper only knows films and shows.
    final art = type == 'collection'
        ? null
        : await _askHelper('/art/$type/$tmdbId');
    if (art != null) {
      return (
        backdrop: _text(art['backdrop']),
        logo: _text(art['logo']),
        score: (art['tmdbScore'] as num?)?.toDouble(),
      );
    }
    return _fetch(type, tmdbId, apiKey);
  }

  static bool get _isReduced {
    final getIt = GetIt.instance;
    return getIt.isRegistered<UserPreferences>() &&
        getIt<UserPreferences>().resolveDevicePerformanceTier() ==
            DevicePerformanceTier.reduced;
  }

  /// The still an episode card asks for on a screen [width] pixels wide.
  /// TMDB has nothing between its small one, enough for a card at 720p, and
  /// the full one, so only a device short on memory keeps the small one on a
  /// wider screen.
  static String stillSize(double width) =>
      width >= 1900 && !_isReduced ? 'original' : 'w300';

  /// [art] with TMDB's 1280 wide backdrop on a device short on memory, where
  /// two full size ones take half of what it can hold.
  static TmdbArt? _sized(TmdbArt? art) {
    final backdrop = art?.backdrop;
    if (art == null || backdrop == null || !_isReduced) return art;
    return (
      backdrop: backdrop.replaceFirst(
        '${_imageBase}original/',
        '${_imageBase}w1280/',
      ),
      logo: art.logo,
      score: art.score,
    );
  }

  /// The best voted English logo, else one with no language. PNG only: some
  /// are SVG, which the image decoder can't draw.
  static String? _logo(Object? logos) {
    if (logos is! List) return null;
    Map? best;
    int rank(Map entry) => entry['iso_639_1'] == 'en' ? 1 : 0;
    for (final entry in logos) {
      if (entry is! Map) continue;
      final path = entry['file_path'];
      if (path is! String || !path.endsWith('.png')) continue;
      final votes = (entry['vote_average'] as num?) ?? 0;
      if (best == null ||
          rank(entry) > rank(best) ||
          (rank(entry) == rank(best) &&
              votes > ((best['vote_average'] as num?) ?? 0))) {
        best = entry;
      }
    }
    final path = best?['file_path'] as String?;
    return path == null ? null : '${_imageBase}w500$path';
  }

  Future<TmdbArt?> _fetch(String type, String tmdbId, String apiKey) async {
    try {
      final response = await _dio.get<Object?>(
        'https://api.themoviedb.org/3/$type/$tmdbId',
        queryParameters: {
          if (!isTmdbToken(apiKey)) 'api_key': apiKey,
          'append_to_response': 'images',
          // Textless backdrops have no language; logos are English.
          'include_image_language': 'null,en',
        },
        options: isTmdbToken(apiKey)
            ? Options(headers: {'Authorization': 'Bearer $apiKey'})
            : null,
      );
      final data = response.data;
      if (data is! Map) {
        lastFailure = 'bad answer';
        return null;
      }
      final votes = (data['vote_count'] as num?) ?? 0;
      final average = (data['vote_average'] as num?)?.toDouble();
      final score = votes > 0 && average != null && average > 0 ? average : null;
      final images = data['images'];
      final logo = images is Map ? _logo(images['logos']) : null;
      final backdrops = images is Map ? images['backdrops'] : null;
      if (backdrops is! List) return (backdrop: null, logo: logo, score: score);
      // A 1920 wide one fits a 1080p screen pixel for pixel at a light
      // download, so it wins; then bigger ones, then smaller. Votes break ties.
      int fit(Map entry) => switch ((entry['width'] as num?) ?? 0) {
        1920 => 2,
        > 1920 => 1,
        _ => 0,
      };
      Map? best;
      for (final entry in backdrops) {
        if (entry is! Map || entry['file_path'] is! String) continue;
        // An English one has the title written on it.
        if (entry['iso_639_1'] != null) continue;
        final score = (entry['vote_average'] as num?) ?? 0;
        final bestScore = (best?['vote_average'] as num?) ?? -1;
        if (best == null ||
            fit(entry) > fit(best) ||
            (fit(entry) == fit(best) && score > bestScore)) {
          best = entry;
        }
      }
      final path = best?['file_path'] as String?;
      // The original, shrunk to the screen as it's decoded: a 4K one costs a
      // bigger first download, never more memory.
      return (
        backdrop: path == null ? null : '${_imageBase}original$path',
        logo: logo,
        score: score,
      );
    } on DioException catch (e) {
      lastFailure = e.response?.statusCode?.toString() ?? e.type.name;
      return null;
    } catch (_) {
      lastFailure = 'error';
      return null;
    }
  }

  /// The path of TMDB's main poster for a film or show: empty when it has none
  /// or doesn't know the title, null when it can't be reached.
  Future<String?> posterPath(String type, String tmdbId, String apiKey) async {
    try {
      final response = await _dio.get<Object?>(
        'https://api.themoviedb.org/3/$type/$tmdbId',
        queryParameters: {if (!isTmdbToken(apiKey)) 'api_key': apiKey},
        options: isTmdbToken(apiKey)
            ? Options(headers: {'Authorization': 'Bearer $apiKey'})
            : null,
      );
      final data = response.data;
      return data is Map ? _text(data['poster_path']) ?? '' : null;
    } on DioException catch (e) {
      return e.response?.statusCode == 404 ? '' : null;
    } catch (_) {
      return null;
    }
  }

  final _stills = <String, Future<Map<int, TmdbEpisode>?>>{};

  /// A season's episodes by number, their stills at TMDB's [size] (`w300` or
  /// `original`), scores, titles, descriptions and air dates: one lookup per
  /// season for the session.
  Future<Map<int, TmdbEpisode>?> seasonEpisodes({
    required String tmdbId,
    required int season,
    required String apiKey,
    required String size,
  }) {
    final key = '$tmdbId:$season:$size';
    final known = _stills[key];
    if (known != null) return known;
    if (_stills.length >= _kept) _stills.remove(_stills.keys.first);
    return _stills[key] = _fetchSeason(tmdbId, season, apiKey, size).then((
      stills,
    ) {
      if (stills == null) _stills.remove(key);
      return stills;
    });
  }

  /// The helper's season when it carries the episodes' titles and air dates
  /// (the gap cards need them), else TMDB's.
  Future<Map<int, TmdbEpisode>?> _fetchSeason(
    String tmdbId,
    int season,
    String apiKey,
    String size,
  ) async {
    final answer = await _askHelper('/season/$tmdbId/$season', {'size': size});
    final episodes = answer?['episodes'];
    if (episodes is Map &&
        (episodes.isEmpty ||
            episodes.values.every((e) => e is Map && e.containsKey('airDate')))) {
      return {
        for (final MapEntry(:key, :value) in episodes.entries)
          if (int.tryParse('$key') case final number? when value is Map)
            number: (
              still: _text(value['still']),
              score: (value['score'] as num?)?.toDouble(),
              name: _text(value['name']),
              overview: _text(value['overview']),
              airDate: _text(value['airDate']),
            ),
      };
    }
    return _fetchStills(tmdbId, season, apiKey, size);
  }

  Future<Map<int, TmdbEpisode>?> _fetchStills(
    String tmdbId,
    int season,
    String apiKey,
    String size,
  ) async {
    try {
      final response = await _dio.get<Object?>(
        'https://api.themoviedb.org/3/tv/$tmdbId/season/$season',
        queryParameters: {if (!isTmdbToken(apiKey)) 'api_key': apiKey},
        options: isTmdbToken(apiKey)
            ? Options(headers: {'Authorization': 'Bearer $apiKey'})
            : null,
      );
      final episodes = response.data is Map
          ? (response.data as Map)['episodes']
          : null;
      if (episodes is! List) return const {};
      return {
        for (final e in episodes)
          if (e is Map && e['episode_number'] is num)
            (e['episode_number'] as num).toInt(): (
              still: e['still_path'] is String
                  ? '$_imageBase$size${e['still_path']}'
                  : null,
              score:
                  ((e['vote_count'] as num?) ?? 0) > 0 &&
                      ((e['vote_average'] as num?) ?? 0) > 0
                  ? (e['vote_average'] as num).toDouble()
                  : null,
              name: e['name'] as String?,
              overview: e['overview'] as String?,
              airDate: e['air_date'] as String?,
            ),
      };
    } catch (_) {
      return null;
    }
  }

  /// How many shows [schedules] takes at once, the most the helper looks up in
  /// one request.
  static const schedulesPerRequest = 5;

  /// The poster and air dates of up to [schedulesPerRequest] shows, by TMDB
  /// id: one request to the helper, else each show from TMDB. A show that
  /// couldn't be looked up is left out.
  Future<Map<String, TmdbSchedule>> schedules(
    List<String> tmdbIds,
    String apiKey,
  ) async {
    final answer = await _askHelper('/schedule', {
      'ids': tmdbIds.join(','),
    }, const Duration(seconds: 12));
    final shows = answer?['shows'];
    if (shows is Map) {
      return {
        for (final MapEntry(:key, :value) in shows.entries)
          if (value is Map)
            '$key': (
              poster: _text(value['poster']),
              episodes: [
                for (final e in value['episodes'] as List? ?? const [])
                  if (e is Map)
                    ?_dated(e['season'], e['number'], e['name'], e['airDate']),
              ],
            ),
      };
    }
    final found = <String, TmdbSchedule>{};
    // Four at a time, well inside TMDB's limit.
    for (var i = 0; i < tmdbIds.length; i += 4) {
      final ids = tmdbIds.skip(i).take(4);
      await Future.wait([
        for (final id in ids)
          _fetchSchedule(id, apiKey).then((schedule) {
            if (schedule != null) found[id] = schedule;
          }),
      ]);
    }
    return found;
  }

  static TmdbDatedEpisode? _dated(
    Object? season,
    Object? number,
    Object? name,
    Object? airDate,
  ) => season is num && number is num && airDate is String && airDate.isNotEmpty
      ? (
          season: season.toInt(),
          number: number.toInt(),
          name: _text(name),
          airDate: airDate,
        )
      : null;

  /// The TMDB ids of the week's trending shows, most watched first. Throws
  /// when TMDB can't be reached.
  Future<List<String>> trendingShows(String apiKey) async {
    final pages = await Future.wait([
      for (var page = 1; page <= _trendingPages; page++)
        _askTmdb('trending/tv/week', apiKey, {'page': page}),
    ]);
    return {
      for (final page in pages)
        for (final show in page['results'] as List? ?? const [])
          if (show case {'id': final num id}) '${id.toInt()}',
    }.toList();
  }

  /// Twenty shows to a page.
  static const _trendingPages = 3;

  Future<Map> _askTmdb(
    String path,
    String apiKey, [
    Map<String, Object> query = const {},
  ]) async {
    final response = await _dio.get<Object?>(
      'https://api.themoviedb.org/3/$path',
      queryParameters: {...query, if (!isTmdbToken(apiKey)) 'api_key': apiKey},
      options: isTmdbToken(apiKey)
          ? Options(headers: {'Authorization': 'Bearer $apiKey'})
          : null,
    );
    return response.data as Map;
  }

  Future<TmdbSchedule?> _fetchSchedule(String tmdbId, String apiKey) async {
    Future<Map> ask(String path) => _askTmdb('tv/$path', apiKey);

    try {
      final show = await ask(tmdbId);
      final seasons = {
        for (final key in const ['last_episode_to_air', 'next_episode_to_air'])
          if (show[key] case {'season_number': final num season})
            season.toInt(),
      };
      final answers = await Future.wait([
        for (final season in seasons) ask('$tmdbId/season/$season'),
      ]);
      return (
        poster: _text(show['poster_path']),
        episodes: [
          for (final answer in answers)
            for (final e in answer['episodes'] as List? ?? const [])
              if (e is Map)
                ?_dated(
                  e['season_number'],
                  e['episode_number'],
                  e['name'],
                  e['air_date'],
                ),
        ],
      );
    } catch (_) {
      return null;
    }
  }

  /// TMDB's long read-access token, sent as a header rather than a key.
  static bool isTmdbToken(String key) => key.length > 40;
}
