import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import '../models/aggregated_item.dart';
import 'media_server_client_factory.dart';

/// What TMDB has for a title: its textless backdrop, its English (or
/// language-free) logo and its TMDB score.
typedef TmdbArt = ({String? backdrop, String? logo, double? score});

/// An episode as TMDB has it: its still, TMDB score, title, description and
/// air date (`YYYY-MM-DD`).
typedef TmdbEpisode = ({
  String? still,
  double? score,
  String? name,
  String? overview,
  String? airDate,
});

/// A title's own backdrop, the textless one, for places where the server's
/// copy has a third party's rating overlay stamped on it, with its logo and
/// TMDB score. Asked of embx-helper first (fanart.tv, then TMDB, cached at the
/// edge), then of TMDB directly; callers fall back to the server's art. Looked
/// up once per title and kept for the session, so a page asks at most once.
class CleanBackdropService {
  CleanBackdropService._();

  static final instance = CleanBackdropService._();

  static const _imageBase = 'https://image.tmdb.org/t/p/';
  static const _kept = 200;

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
  DateTime _helperBackAt = DateTime(0);
  final _found = <String, Future<TmdbArt?>>{};
  final _answered = <String, TmdbArt>{};
  final _showRefs = <String, Future<({String type, String id})?>>{};

  /// Why the last lookup came back empty, for the Lab info line.
  String lastFailure = '';

  /// What TMDB already answered for a title, for a page's first frame.
  TmdbArt? answered({required String type, required String tmdbId}) =>
      _answered['$type:$tmdbId'];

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
      if (own != null) return (type: type, id: own);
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
      return id == null ? null : (type: type, id: id);
    } catch (_) {
      // Unreachable is not the same as no id: ask again next time.
      _showRefs.remove(showId);
      return null;
    }
  }

  /// Null when TMDB can't be reached. [type] is `movie` or `tv`.
  Future<TmdbArt?> lookup({
    required String type,
    required String tmdbId,
    required String apiKey,
  }) {
    final key = '$type:$tmdbId';
    final cached = _found.remove(key);
    if (cached != null) return _found[key] = cached;
    if (_found.length >= _kept) _found.remove(_found.keys.first);
    return _found[key] = _fetchArt(type, tmdbId, apiKey).then((art) {
      // A failed call is tried again next time.
      if (art == null) {
        _found.remove(key);
      } else {
        if (_answered.length >= _kept) _answered.remove(_answered.keys.first);
        _answered[key] = art;
      }
      return art;
    });
  }

  /// The helper's answer, or null when it is off, resting or fails.
  Future<Map?> _askHelper(String path, [Map<String, Object>? query]) async {
    if (_helperKey.isEmpty || DateTime.now().isBefore(_helperBackAt)) {
      return null;
    }
    try {
      final response = await _helper.get<Object?>(path, queryParameters: query);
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
    final art = await _askHelper('/art/$type/$tmdbId');
    if (art != null) {
      return (
        backdrop: _text(art['backdrop']),
        logo: _text(art['logo']),
        score: (art['tmdbScore'] as num?)?.toDouble(),
      );
    }
    return _fetch(type, tmdbId, apiKey);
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
          if (!_isToken(apiKey)) 'api_key': apiKey,
          'append_to_response': 'images',
          // Textless backdrops have no language; logos are English.
          'include_image_language': 'null,en',
        },
        options: _isToken(apiKey)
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
        queryParameters: {if (!_isToken(apiKey)) 'api_key': apiKey},
        options: _isToken(apiKey)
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

  /// TMDB's long read-access token, sent as a header rather than a key.
  static bool _isToken(String key) => key.length > 40;
}
