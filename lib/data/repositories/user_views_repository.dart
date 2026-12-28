import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../preference/user_preferences.dart';
import '../models/aggregated_library.dart';

/// The user's own views. Anything hidden from My Media is left out unless
/// [includeHidden] is set, which callers that apply their own exclude
/// filtering pass so the list isn't filtered twice.
Future<List<AggregatedLibrary>> loadUserViews(
  MediaServerClient client, {
  bool includeHidden = false,
}) async => _parseUserViews(
  await client.userViewsApi.getUserViews(includeHidden: includeHidden),
);

List<AggregatedLibrary> _parseUserViews(Map<String, dynamic> response) {
  final items = response['Items'] as List? ?? [];

  return items.whereType<Map>().map((item) {
    final data = item.cast<String, dynamic>();
    return AggregatedLibrary(
      id: data['Id']?.toString() ?? '',
      name: data['Name']?.toString() ?? '',
      collectionType: data['CollectionType'] as String? ?? '',
      serverId: data['ServerId']?.toString() ?? '',
      primaryImageAspectRatio: (data['PrimaryImageAspectRatio'] as num?)
          ?.toDouble(),
      imageTags: data['ImageTags'] != null
          ? Map<String, dynamic>.from(data['ImageTags'] as Map)
          : null,
      backdropImageTags: (data['BackdropImageTags'] as List?)
          ?.map((e) => e.toString())
          .toList(),
    );
  }).toList();
}

/// The My Media exclude list, or null when it can't be read.
Future<Set<String>?> _excludesFrom(Future<UserConfiguration> config) async {
  try {
    return (await config).myMediaExcludes.toSet();
  } catch (_) {
    return null;
  }
}

/// The views response with anything hidden from My Media removed. The server
/// filters by the exclude list itself, so ask for the full list and apply it
/// here instead. If the list can't be read, let the server filter so hidden
/// libraries don't leak through.
Future<Map<String, dynamic>> loadVisibleUserViews(
  MediaServerClient client,
) async {
  final (response, excludes) = await (
    client.userViewsApi.getUserViews(includeHidden: true),
    _excludesFrom(client.usersApi.getUserConfiguration()),
  ).wait;

  if (excludes == null) return client.userViewsApi.getUserViews();
  return _filterExcludedViews(response, excludes);
}

Map<String, dynamic> _filterExcludedViews(
  Map<String, dynamic> response,
  Set<String> excludes,
) {
  if (excludes.isEmpty) return response;
  final items = (response['Items'] as List? ?? [])
      .where(
        (item) => !excludes.contains(
          (item as Map<String, dynamic>)['Id']?.toString() ?? '',
        ),
      )
      .toList();
  return {...response, 'Items': items};
}

class UserViewsRepository extends ChangeNotifier {
  final MediaServerClient _client;
  UserConfiguration? _cachedConfig;

  // Concurrent callers share one in-flight request, so home mounting with
  // several rows and the nav chrome all asking at once costs one round trip
  // instead of a socket each.
  Future<List<AggregatedLibrary>>? _inFlightViews;
  Future<Map<String, dynamic>>? _inFlightHiddenResponse;
  Future<UserConfiguration>? _inFlightConfig;

  UserViewsRepository(this._client, {DateTime Function() now = DateTime.now})
    : _now = now;

  final DateTime Function() _now;

  /// When [_cachedConfig] was last read from the server, or null once it has
  /// to be read again.
  DateTime? _configReadAt;

  /// How long a configuration just read stands for the next check. Sign in
  /// reads it moments before Home does.
  static const _configFreshFor = Duration(seconds: 10);

  Future<List<AggregatedLibrary>> getAllViews() =>
      _inFlightViews ??= loadUserViews(
        _client,
      ).whenComplete(() => _inFlightViews = null);

  // Kept for the session, since every screen's nav chrome asks for the views
  // when it mounts. [invalidateViews] and a configuration change drop it.
  Map<String, dynamic>? _hiddenResponseCache;

  Future<Map<String, dynamic>> _hiddenResponse() {
    final cached = _hiddenResponseCache;
    if (cached != null) return Future.value(cached);
    final key = _librariesKey;
    return _inFlightHiddenResponse ??= _client.userViewsApi
        .getUserViews(includeHidden: true)
        .then((response) {
          unawaited(_rememberLibraries(key, response));
          return _hiddenResponseCache = response;
        })
        .whenComplete(() => _inFlightHiddenResponse = null);
  }

  String get _librariesKey => 'libraries_${_client.userId}';

  Future<void> _rememberLibraries(
    String key,
    Map<String, dynamic> response,
  ) async {
    try {
      final kept = jsonEncode({
        'Items': [
          for (final item in response['Items'] as List? ?? const [])
            if (item is Map)
              {
                for (final field in const ['Id', 'Name', 'CollectionType'])
                  field: item[field],
              },
        ],
      });
      final store = await SharedPreferences.getInstance();
      if (store.getString(key) == kept) return;
      await store.setString(key, kept);
    } catch (_) {}
  }

  Future<AggregatedLibrary?> _rememberedLibrary(String id) async {
    try {
      final store = await SharedPreferences.getInstance();
      final kept = store.getString(_librariesKey);
      if (kept == null) return null;
      return _parseUserViews(
        jsonDecode(kept) as Map<String, dynamic>,
      ).where((library) => library.id == id).firstOrNull;
    } catch (_) {
      return null;
    }
  }

  /// What [read] makes of the library [id], or null when the user has no such
  /// library.
  ///
  /// A library this device already knows is read at once, while the server's
  /// list is checked beside it: a library gone since is dropped, and one
  /// renamed or of another kind is read again.
  Future<T?> readLibrary<T>(
    String id,
    Future<T> Function(AggregatedLibrary library) read,
  ) async {
    final libraries = getAllViewsIncludingHidden()..ignore();
    final known = _hiddenResponseCache == null
        ? await _rememberedLibrary(id)
        : null;
    final early = known == null ? null : (read(known)..ignore());

    final AggregatedLibrary? library;
    try {
      library = (await libraries).where((l) => l.id == id).firstOrNull;
    } catch (_) {
      if (early == null) rethrow;
      return early;
    }
    if (library == null) return null;
    final unchanged =
        library.name == known?.name &&
        library.collectionType == known?.collectionType;
    return early != null && unchanged ? early : read(library);
  }

  /// Has the next read ask the server again, and tells the nav chrome to
  /// reload its libraries.
  void invalidateViews() {
    _hiddenResponseCache = null;
    _configReadAt = null;
    notifyListeners();
  }

  Future<List<AggregatedLibrary>> getAllViewsIncludingHidden() async =>
      _parseUserViews(await _hiddenResponse());

  /// The raw views response with anything hidden from My Media removed, for
  /// callers that build rows straight from the server shape.
  Future<Map<String, dynamic>> getVisibleViewsResponse() async {
    final (response, excludes) = await (
      _hiddenResponse(),
      _excludesFrom(cachedUserConfiguration()),
    ).wait;
    if (excludes == null) return _client.userViewsApi.getUserViews();
    return _filterExcludedViews(response, excludes);
  }

  Future<List<AggregatedLibrary>> getUserViews() async {
    final excludes = await _excludesFrom(cachedUserConfiguration());
    if (excludes == null) return getAllViews();

    final views = await getAllViewsIncludingHidden();
    if (excludes.isEmpty) return views;
    return views.where((v) => !excludes.contains(v.id)).toList();
  }

  /// The configuration as last read, fetching it once when nothing is cached.
  Future<UserConfiguration> cachedUserConfiguration() => _cachedConfig != null
      ? Future.value(_cachedConfig)
      : getUserConfiguration();

  /// What the user hid from My Media, read from the cached configuration so a
  /// caller can ask on every row without a round trip each time. When it can't
  /// be read, the list as this device last knew it.
  Future<Set<String>> getMyMediaExcludes() async =>
      await _excludesFrom(cachedUserConfiguration()) ??
      await _rememberedExcludes();

  /// Reads the configuration again when one is cached, since another TV on the
  /// account may have hidden a library, and tells the nav chrome when it did.
  /// A failed or slow read keeps the one there is, and one read moments ago
  /// isn't read again.
  Future<void> refreshConfiguration() async {
    final before = _cachedConfig?.myMediaExcludes.toSet();
    if (before == null || _configIsFresh) return;
    try {
      final config = await getUserConfiguration().timeout(_refreshLimit);
      if (!setEquals(before, config.myMediaExcludes.toSet())) {
        invalidateViews();
      }
    } catch (_) {}
  }

  bool get _configIsFresh {
    final readAt = _configReadAt;
    if (readAt == null) return false;
    // A clock set back since then says nothing about the age.
    final age = _now().difference(readAt);
    return !age.isNegative && age < _configFreshFor;
  }

  static const _refreshLimit = Duration(seconds: 3);

  /// Counts configuration writes, so a read that started before one can't put
  /// the old configuration back.
  int _configWrites = 0;

  String get _excludesKey => 'hidden_libraries_${_client.userId}';

  Future<Set<String>> _rememberedExcludes() async {
    try {
      final store = await SharedPreferences.getInstance();
      return store.getStringList(_excludesKey)?.toSet() ?? const {};
    } catch (_) {
      return const {};
    }
  }

  Future<void> _rememberExcludes(UserConfiguration config) async {
    try {
      final store = await SharedPreferences.getInstance();
      final known = store.getStringList(_excludesKey);
      if (listEquals(known, config.myMediaExcludes)) return;
      await store.setStringList(_excludesKey, config.myMediaExcludes);
    } catch (_) {}
  }

  Future<UserConfiguration> getUserConfiguration() {
    final initiatingProfileScope =
        GetIt.instance.isRegistered<UserPreferences>()
            ? GetIt.instance<UserPreferences>().activeProfileScopeSuffix()
            : null;
    final writes = _configWrites;
    return _inFlightConfig ??= _client.usersApi
        .getUserConfiguration()
        .then((config) {
          if (writes == _configWrites) {
            _cachedConfig = config;
            _configReadAt = _now();
            unawaited(_rememberExcludes(config));
          }
          if (GetIt.instance.isRegistered<UserPreferences>()) {
            final prefs = GetIt.instance<UserPreferences>();
            if (!prefs.containsPreference(
                  UserPreferences.hideWatchedInRecentRows,
                  scopedOnly: true,
                ) &&
                config.hidePlayedInLatest) {
              prefs.seedHideWatchedFromServer(
                config,
                expectedProfileScope: initiatingProfileScope,
              );
            }
          }
          return config;
        })
        .whenComplete(() => _inFlightConfig = null);
  }

  Future<void> updateUserConfiguration(UserConfiguration config) async {
    await _client.usersApi.updateUserConfiguration(config);
    _configWrites++;
    _cachedConfig = config;
    unawaited(_rememberExcludes(config));
    // The server orders the views by this configuration.
    invalidateViews();
  }

  void invalidateConfigCache() => _cachedConfig = null;
}
