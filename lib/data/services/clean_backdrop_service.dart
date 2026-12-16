import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import '../models/aggregated_item.dart';
import 'media_server_client_factory.dart';

/// What TMDB has for a title: its textless backdrop and its TMDB score.
typedef TmdbArt = ({String? backdrop, double? score});

/// A title's own backdrop from TMDB, the textless one, for places where the
/// server's copy has a third party's rating overlay stamped on it, and the
/// TMDB score from the same answer. Looked up once per title and kept for the
/// session, so a page asks at most once.
class CleanBackdropService {
  CleanBackdropService._();

  static final instance = CleanBackdropService._();

  static const _imageBase = 'https://image.tmdb.org/t/p/';
  static const _kept = 200;

  final _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 2),
      receiveTimeout: const Duration(seconds: 2),
    ),
  );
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
    final ref = await _refFor(item);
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

  Future<({String type, String id})?> _refFor(AggregatedItem item) async {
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
    return _found[key] = _fetch(type, tmdbId, apiKey).then((art) {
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

  Future<TmdbArt?> _fetch(String type, String tmdbId, String apiKey) async {
    try {
      final response = await _dio.get<Object?>(
        'https://api.themoviedb.org/3/$type/$tmdbId',
        queryParameters: {
          if (!_isToken(apiKey)) 'api_key': apiKey,
          'append_to_response': 'images',
          'include_image_language': 'null',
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
      final backdrops = images is Map ? images['backdrops'] : null;
      if (backdrops is! List) return (backdrop: null, score: score);
      Map? best;
      for (final entry in backdrops) {
        if (entry is! Map || entry['file_path'] is! String) continue;
        final wide = ((entry['width'] as num?) ?? 0) >= 1920;
        final bestWide = best != null && ((best['width'] as num?) ?? 0) >= 1920;
        final score = (entry['vote_average'] as num?) ?? 0;
        final bestScore = (best?['vote_average'] as num?) ?? -1;
        if (best == null ||
            (wide && !bestWide) ||
            (wide == bestWide && score > bestScore)) {
          best = entry;
        }
      }
      final path = best?['file_path'] as String?;
      if (path == null) return (backdrop: null, score: score);
      // A 1920 wide original is a pixel-for-pixel fit on a 1080p screen;
      // bigger ones are 4K files, too heavy for older boxes, so those come
      // at 1280.
      final width = (best?['width'] as num?) ?? 0;
      final size = width > 0 && width <= 1920 ? 'original' : 'w1280';
      return (backdrop: '$_imageBase$size$path', score: score);
    } on DioException catch (e) {
      lastFailure = e.response?.statusCode?.toString() ?? e.type.name;
      return null;
    } catch (_) {
      lastFailure = 'error';
      return null;
    }
  }

  final _stills = <String, Future<Map<int, String>?>>{};

  /// A season's episode stills by episode number, one lookup per season for
  /// the session. Sized for the episode cards.
  Future<Map<int, String>?> seasonStills({
    required String tmdbId,
    required int season,
    required String apiKey,
  }) {
    final key = '$tmdbId:$season';
    final known = _stills[key];
    if (known != null) return known;
    if (_stills.length >= _kept) _stills.remove(_stills.keys.first);
    return _stills[key] = _fetchStills(tmdbId, season, apiKey).then((stills) {
      if (stills == null) _stills.remove(key);
      return stills;
    });
  }

  Future<Map<int, String>?> _fetchStills(
    String tmdbId,
    int season,
    String apiKey,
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
          if (e is Map &&
              e['episode_number'] is num &&
              e['still_path'] is String)
            (e['episode_number'] as num).toInt():
                '${_imageBase}w300${e['still_path']}',
      };
    } catch (_) {
      return null;
    }
  }

  /// TMDB's long read-access token, sent as a header rather than a key.
  static bool _isToken(String key) => key.length > 40;
}
