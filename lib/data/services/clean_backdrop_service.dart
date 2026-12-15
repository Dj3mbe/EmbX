import 'package:dio/dio.dart';

/// A title's own backdrop from TMDB, the textless one, for places where the
/// server's copy has a third party's rating overlay stamped on it. Looked up
/// once per title and kept for the session, so a page asks at most once.
class CleanBackdropService {
  CleanBackdropService._();

  static final instance = CleanBackdropService._();

  static const _imageBase = 'https://image.tmdb.org/t/p/w1280';
  static const _kept = 200;

  final _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 2),
      receiveTimeout: const Duration(seconds: 2),
    ),
  );
  final _found = <String, Future<String?>>{};

  /// The backdrop's address, or null when TMDB has none or can't be reached.
  /// [type] is `movie` or `tv`.
  Future<String?> lookup({
    required String type,
    required String tmdbId,
    required String apiKey,
  }) {
    final key = '$type:$tmdbId';
    final cached = _found.remove(key);
    if (cached != null) return _found[key] = cached;
    if (_found.length >= _kept) _found.remove(_found.keys.first);
    return _found[key] = _fetch(type, tmdbId, apiKey).then((url) {
      // A failed call is tried again next time.
      if (url == null) _found.remove(key);
      return url;
    });
  }

  Future<String?> _fetch(String type, String tmdbId, String apiKey) async {
    try {
      final response = await _dio.get<Object?>(
        'https://api.themoviedb.org/3/$type/$tmdbId/images',
        queryParameters: {'api_key': apiKey, 'include_image_language': 'null'},
      );
      final data = response.data;
      final backdrops = data is Map ? data['backdrops'] : null;
      if (backdrops is! List) return null;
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
      return path == null ? null : '$_imageBase$path';
    } catch (_) {
      return null;
    }
  }
}
