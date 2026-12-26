import 'dart:async';

import 'package:get_it/get_it.dart';
import 'package:server_core/server_core.dart';

import '../../data/models/aggregated_item.dart';
import '../../data/services/media_server_client_factory.dart';
import '../../util/signed_in_server_features.dart';

class ItemPlaylistMembership {
  final String playlistId;
  final String playlistName;
  final String entryId;

  const ItemPlaylistMembership({
    required this.playlistId,
    required this.playlistName,
    required this.entryId,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ItemPlaylistMembership &&
          runtimeType == other.runtimeType &&
          playlistId == other.playlistId &&
          entryId == other.entryId;

  @override
  int get hashCode => playlistId.hashCode ^ entryId.hashCode;

  @override
  String toString() =>
      'ItemPlaylistMembership(playlistId: $playlistId, playlistName: $playlistName, entryId: $entryId)';
}

/// Discovers and caches whether an item belongs to any playlists on the server.
class ItemMembershipService {
  static final ItemMembershipService instance = ItemMembershipService._();
  ItemMembershipService._();
  factory ItemMembershipService() => instance;

  static const Duration _cacheTtl = Duration(minutes: 5);

  int _sessionGeneration = 0;

  // canonicalServerKey -> (playlistId -> list of (itemId, entryId))
  final Map<String, Map<String, List<({String itemId, String entryId})>>>
      _playlistItems = {};
  // canonicalServerKey -> (playlistId -> playlistName)
  final Map<String, Map<String, String>> _playlistNames = {};
  final Map<String, DateTime> _playlistLastFetched = {};
  final Map<String, Completer<void>> _playlistInFlight = {};
  final Map<String, int> _playlistMutationGenerations = {};

  String _canonicalServerKey(String? serverId) {
    if (serverId == null || serverId.isEmpty || serverId == 'seerr') {
      if (GetIt.instance.isRegistered<MediaServerClient>()) {
        final client = GetIt.instance<MediaServerClient>();
        if (GetIt.instance.isRegistered<MediaServerClientFactory>()) {
          final factory = GetIt.instance<MediaServerClientFactory>();
          return factory.serverIdOf(client);
        }
        return client.baseUrl;
      }
      return '';
    }
    if (GetIt.instance.isRegistered<MediaServerClientFactory>()) {
      final factory = GetIt.instance<MediaServerClientFactory>();
      final client = factory.getClientIfExists(serverId);
      if (client != null) {
        return factory.serverIdOf(client);
      }
    }
    return serverId;
  }

  static bool _isExternal(AggregatedItem item) =>
      item.serverId == 'seerr' || item.id.startsWith('tt');

  MediaServerClient _getClient(String? serverId) {
    if (GetIt.instance.isRegistered<MediaServerClientFactory>()) {
      final factory = GetIt.instance<MediaServerClientFactory>();
      if (serverId != null && serverId.isNotEmpty && serverId != 'seerr') {
        final client = factory.getClientIfExists(serverId);
        if (client != null) return client;
      }
    }
    return GetIt.instance<MediaServerClient>();
  }

  /// Immediately returns whatever playlist memberships are currently cached.
  List<ItemPlaylistMembership> getCachedPlaylistsContaining(
      AggregatedItem item) {
    if (_isExternal(item)) return const [];
    final serverKey = _canonicalServerKey(item.serverId);
    final pItems = _playlistItems[serverKey] ?? const {};
    final pNames = _playlistNames[serverKey] ?? const {};
    final result = <ItemPlaylistMembership>[];

    for (final entry in pItems.entries) {
      final playlistId = entry.key;
      final members = entry.value;
      for (final member in members) {
        if (member.itemId == item.id) {
          result.add(ItemPlaylistMembership(
            playlistId: playlistId,
            playlistName: pNames[playlistId] ?? '',
            entryId: member.entryId,
          ));
          break;
        }
      }
    }
    return result;
  }

  /// Returns all playlists containing [item] that the item can be removed from.
  Future<List<ItemPlaylistMembership>> getPlaylistsContaining(
    AggregatedItem item, {
    bool forceRefresh = false,
  }) async {
    if (_isExternal(item)) return const [];
    final serverKey = _canonicalServerKey(item.serverId);
    if (!itemServerSupports(item.serverId, (f) => f.supportsPlaylists)) {
      return const [];
    }

    final generation = _sessionGeneration;
    final isCached = _playlistLastFetched.containsKey(serverKey) &&
        DateTime.now().difference(_playlistLastFetched[serverKey]!) < _cacheTtl;

    if (forceRefresh || !isCached) {
      await _syncPlaylists(serverKey);
      if (generation != _sessionGeneration) return const [];
      if (!_playlistLastFetched.containsKey(serverKey)) {
        await _syncPlaylists(serverKey);
        if (generation != _sessionGeneration) return const [];
      }
    }

    return getCachedPlaylistsContaining(item);
  }

  // Scanning a large library at once would flood the server and the device.
  static const _maxConcurrent = 8;

  static Future<void> _inBatches<T>(
    List<T> items,
    bool Function() isStale,
    Future<void> Function(T item) fetch,
  ) async {
    for (var i = 0; i < items.length; i += _maxConcurrent) {
      if (isStale()) return;
      await Future.wait(items.skip(i).take(_maxConcurrent).map(fetch));
    }
  }

  Future<void> _syncPlaylists(String serverKey) async {
    if (_playlistInFlight.containsKey(serverKey)) {
      return _playlistInFlight[serverKey]!.future;
    }

    final generation = _sessionGeneration;
    final mutationGeneration = _playlistMutationGenerations[serverKey] ?? 0;
    bool isStale() =>
        generation != _sessionGeneration ||
        mutationGeneration != (_playlistMutationGenerations[serverKey] ?? 0);

    final completer = Completer<void>();
    _playlistInFlight[serverKey] = completer;

    try {
      final client = _getClient(serverKey);
      final data = await client.itemsApi.getPlaylists();
      if (isStale()) return;
      final items = (data['Items'] as List?) ?? const [];

      final previous = _playlistItems[serverKey] ?? const {};
      final nameMap = <String, String>{};
      final itemMap = <String, List<({String itemId, String entryId})>>{};

      final ids = <String>[];
      for (final raw in items.whereType<Map>()) {
        final pl = raw.cast<String, dynamic>();
        final id = pl['Id']?.toString();
        final name = pl['Name']?.toString();
        if (id == null || id.isEmpty || name == null) continue;
        nameMap[id] = name;
        ids.add(id);
      }

      await _inBatches(ids, isStale, (id) async {
        try {
          final res = await client.itemsApi.getPlaylistItems(
            id,
            fields: 'PlaylistItemId',
          );
          final memberList = (res['Items'] as List?) ?? const [];
          final members = <({String itemId, String entryId})>[];
          for (final m in memberList.whereType<Map>()) {
            final map = m.cast<String, dynamic>();
            final itemId = map['Id']?.toString();
            final entryId = map['PlaylistItemId']?.toString();
            if (itemId != null && entryId != null) {
              members.add((itemId: itemId, entryId: entryId));
            }
          }
          itemMap[id] = members;
        } catch (_) {
          final old = previous[id];
          if (old != null) itemMap[id] = old;
        }
      });
      if (isStale()) return;

      _playlistNames[serverKey] = nameMap;
      _playlistItems[serverKey] = itemMap;
      _playlistLastFetched[serverKey] = DateTime.now();
    } catch (_) {
    } finally {
      if (identical(_playlistInFlight[serverKey], completer)) {
        _playlistInFlight.remove(serverKey);
      }
      if (!completer.isCompleted) completer.complete();
    }
  }

  /// Updates cache when an item is added to a playlist. The server assigns the
  /// entry id a removal needs, so the next lookup fetches it.
  void notifyItemAddedToPlaylist(
    String serverId,
    String playlistId,
    List<String> itemIds,
  ) {
    final serverKey = _canonicalServerKey(serverId);
    _playlistMutationGenerations[serverKey] =
        (_playlistMutationGenerations[serverKey] ?? 0) + 1;
    _playlistLastFetched.remove(serverKey);
  }

  /// Updates cache when an item is removed from a playlist.
  void notifyItemRemovedFromPlaylist(
    String serverId,
    String playlistId,
    String itemId,
  ) {
    final serverKey = _canonicalServerKey(serverId);
    _playlistMutationGenerations[serverKey] =
        (_playlistMutationGenerations[serverKey] ?? 0) + 1;
    final serverPlaylists = _playlistItems[serverKey];
    if (serverPlaylists != null && serverPlaylists.containsKey(playlistId)) {
      serverPlaylists[playlistId]?.removeWhere((m) => m.itemId == itemId);
    }
    _playlistLastFetched.remove(serverKey);
  }

  /// Clears in-memory caches and invalidates any in-flight syncs (e.g. on account or server switch).
  void clearCache() {
    _sessionGeneration++;
    _playlistItems.clear();
    _playlistNames.clear();
    _playlistLastFetched.clear();
    _playlistMutationGenerations.clear();
    for (final c in _playlistInFlight.values) {
      if (!c.isCompleted) c.complete();
    }
    _playlistInFlight.clear();
  }
}
