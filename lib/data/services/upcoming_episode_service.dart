import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';

import '../../preference/user_preferences.dart';
import '../models/aggregated_item.dart';
import '../models/calendar_entry.dart';
import '../models/upcoming_episode_info.dart';
import 'clean_backdrop_service.dart';

/// The calendar reminder for [info], the next episode of [series]. Null when
/// the series has no TVDB id, since the server matches episode reminders by it.
CalendarEntry? upcomingEpisodeReminder(
  AggregatedItem series,
  UpcomingEpisodeInfo info,
) {
  final ids = series.providerIds;
  final tvdbId = int.tryParse(ids['Tvdb'] ?? ids['tvdb'] ?? ids['TVDB'] ?? '');
  if (tvdbId == null || tvdbId <= 0) return null;
  return CalendarEntry(
    key: 'episode:$tvdbId:${info.seasonNumber}:${info.episodeNumber}',
    kind: CalendarEntryKind.episode,
    release: CalendarRelease.airing,
    date: info.airDate.toLocal(),
    hasTime: false,
    title: series.name,
    episodeTitle: info.title == 'TBA' ? null : info.title,
    seasonNumber: info.seasonNumber,
    episodeNumber: info.episodeNumber,
    tvdbId: tvdbId,
    tmdbId: int.tryParse(series.tmdbId ?? ''),
    imdbId: series.imdbId,
  );
}

/// Service that resolves upcoming episode air dates for a TV series,
/// from TMDB.
class UpcomingEpisodeService {
  UpcomingEpisodeService({@visibleForTesting Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 10),
            ),
          );

  final Dio _dio;

  final Map<String, ({UpcomingEpisodeInfo? info, DateTime at})> _seriesCache =
      {};

  // Two screens can ask at once, and they should share one answer rather than
  // both going to the network.
  final Map<String, Future<UpcomingEpisodeInfo?>> _inFlight = {};

  // TvdbId -> Earliest UpcomingEpisodeInfo
  static const _cacheDuration = Duration(minutes: 30);

  UserPreferences get _prefs => GetIt.instance<UserPreferences>();

  /// What a show's page may show at once. Like the page's own lookup, nothing
  /// without a TMDB key of the viewer's.
  UpcomingEpisodeInfo? getCached(String seriesId) {
    if (_prefs.get(UserPreferences.tmdbApiKey).isEmpty) return null;
    final entry = _seriesCache[seriesId];
    return _stillHolds(entry) ? entry!.info : null;
  }

  /// An answer holds until it ages out, and an episode that has since aired
  /// stops counting as one so the badge gives up on it.
  bool _stillHolds(({UpcomingEpisodeInfo? info, DateTime at})? entry) {
    if (entry == null) return false;
    if (DateTime.now().difference(entry.at) >= _cacheDuration) return false;
    return !(entry.info?.hasAired ?? false);
  }

  /// Resolves the upcoming episode for the given series, with the viewer's own
  /// TMDB key, or with [builtInKey] also the one EmbX comes with.
  Future<UpcomingEpisodeInfo?> resolveUpcomingEpisode({
    required String seriesId,
    required Map<String, String?> providerIds,
    bool builtInKey = false,
  }) {
    final apiKey = builtInKey
        ? _prefs.effectiveTmdbApiKey
        : _prefs.get(UserPreferences.tmdbApiKey);
    // Not remembered, or a show's page would answer for the player.
    if (apiKey.isEmpty) return Future.value();

    final entry = _seriesCache[seriesId];
    if (_stillHolds(entry)) return Future.value(entry!.info);

    final running = _inFlight[seriesId];
    if (running != null) return running;

    final future = _resolve(seriesId, providerIds, apiKey);
    _inFlight[seriesId] = future;
    return future.whenComplete(() => _inFlight.remove(seriesId));
  }

  Future<UpcomingEpisodeInfo?> _resolve(
    String seriesId,
    Map<String, String?> providerIds,
    String apiKey,
  ) async {
    final now = DateTime.now();

    final tmdbIdStr = providerIds['Tmdb'] ?? providerIds['tmdb'];
    if (tmdbIdStr != null && tmdbIdStr.isNotEmpty) {
      try {
        final info = await _fetchTmdbNextEpisode(tmdbIdStr, apiKey);
        if (info != null) {
          _seriesCache[seriesId] = (info: info, at: now);
          return info;
        }
      } catch (e) {
        debugPrint('[UpcomingEpisodeService] TMDB lookup failed: $e');
      }
    }

    // Cache negative result to avoid hammering APIs repeatedly
    _seriesCache[seriesId] = (info: null, at: now);
    return null;
  }

  Future<UpcomingEpisodeInfo?> _fetchTmdbNextEpisode(
    String tmdbId,
    String apiKey,
  ) async {
    final token = CleanBackdropService.isTmdbToken(apiKey);
    final response = await _dio.get(
      'https://api.themoviedb.org/3/tv/$tmdbId',
      queryParameters: {if (!token) 'api_key': apiKey},
      options: token
          ? Options(headers: {'Authorization': 'Bearer $apiKey'})
          : null,
    );
    final data = response.data;
    final next = data is Map ? data['next_episode_to_air'] : null;
    if (next is! Map) return null;
    final airDate = DateTime.tryParse(next['air_date'] as String? ?? '');
    if (airDate == null) return null;
    return UpcomingEpisodeInfo(
      seasonNumber: (next['season_number'] as num?)?.toInt() ?? 1,
      episodeNumber: (next['episode_number'] as num?)?.toInt() ?? 1,
      airDate: airDate,
      title: next['name'] as String?,
    );
  }

  void clearCache() {
    _seriesCache.clear();
  }

  void dispose() {
    clearCache();
    _inFlight.clear();
    _dio.close(force: true);
  }
}
