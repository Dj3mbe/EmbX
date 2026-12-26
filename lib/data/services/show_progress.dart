import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:server_core/server_core.dart';

import '../models/aggregated_item.dart';
import '../models/calendar_entry.dart';
import 'media_server_client_factory.dart';

/// Episodes left on a show's poster, given only for a show partly watched.
///
/// Lists don't say which shows were started without a count per show, which
/// would slow every page, so those are asked about together once their cards
/// are up, and remembered until a show's unwatched count changes.
class ShowProgress extends ChangeNotifier {
  ShowProgress(this._clientFor);

  static final instance = ShowProgress(
    (item) =>
        GetIt.instance<MediaServerClientFactory>().getClientIfExists(
          item.serverId,
        ) ??
        GetIt.instance<MediaServerClient>(),
  );

  /// Ids per request, to keep the address short.
  static const _batch = 100;

  /// Long enough to gather the cards a scroll brings in.
  static const _gather = Duration(milliseconds: 200);

  final MediaServerClient Function(AggregatedItem show) _clientFor;

  final _started = <String, bool>{};
  final _waiting = <String, AggregatedItem>{};
  final _asking = <String>{};
  Timer? _timer;

  /// Null for a show never started or with nothing left, and until the server
  /// has said which it is.
  int? episodesLeft(AggregatedItem show) {
    final left = show.unplayedItemCount;
    if (left == null || left <= 0) return null;
    if ((show.playedPercentage ?? 0) > 0 ||
        CalendarSeriesProgress.fromItem(show.rawData).started) {
      return left;
    }
    final key = _key(show);
    final started = _started[key];
    if (started != null) return started ? left : null;
    if (!_asking.contains(key)) {
      _waiting[key] = show;
      _timer ??= Timer(_gather, _ask);
    }
    return null;
  }

  String _key(AggregatedItem show) =>
      '${_clientFor(show).userId}:${show.serverId}:${show.id}:'
      '${show.unplayedItemCount}';

  Future<void> _ask() async {
    _timer = null;
    final byClient = <MediaServerClient, Map<String, String>>{};
    for (final MapEntry(key: key, value: show) in _waiting.entries) {
      (byClient[_clientFor(show)] ??= {})[show.id] = key;
    }
    _asking.addAll(_waiting.keys);
    _waiting.clear();
    var learned = false;
    for (final MapEntry(key: client, value: keys) in byClient.entries) {
      final ids = keys.keys.toList();
      for (var at = 0; at < ids.length; at += _batch) {
        final asked = ids.skip(at).take(_batch).toList();
        try {
          final data = await client.itemsApi.getItems(
            ids: asked,
            fields: 'RecursiveItemCount,UserData',
          );
          for (final show in (data['Items'] as List? ?? const []).whereType<Map>()) {
            final key = keys['${show['Id']}'];
            if (key == null) continue;
            _started[key] = CalendarSeriesProgress.fromItem(show).started;
            learned = true;
          }
        } catch (_) {
          // Left unknown, so the next card drawn asks again.
        }
        _asking.removeAll(asked.map((id) => keys[id]));
      }
    }
    if (learned) notifyListeners();
  }
}
