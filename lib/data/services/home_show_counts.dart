import 'package:flutter/foundation.dart';
import 'package:server_core/server_core.dart';

import '../models/aggregated_item.dart';
import '../models/home_row.dart';

/// Unwatched episode counts for the Next Up row: an episode not yet started
/// carries its show's count, asked for in one request after the rows are up.
/// Continue Watching never carries one, next episodes merged into it included.
class HomeShowCounts extends ChangeNotifier {
  HomeShowCounts(this._clientFor);

  final MediaServerClient? Function(AggregatedItem item) _clientFor;

  Map<String, int> _counts = const {};
  String _asked = '';
  int _request = 0;
  bool _disposed = false;

  static bool _upNext(HomeRow row, AggregatedItem item) =>
      // A merged Continue Watching row carries the next episodes too.
      (row.rowType == HomeRowType.nextUp ||
          row.rowType == HomeRowType.resume) &&
      item.seriesId != null &&
      (item.playbackPositionTicks ?? 0) == 0;

  /// The number for [item]'s card. A show's own card works its count out
  /// through ShowProgress.
  int? countFor(HomeRow row, AggregatedItem item) =>
      _upNext(row, item) ? _counts[item.seriesId] : null;

  /// Cheap to call on every build: only a changed set of episodes asks again.
  void refresh(List<HomeRow> rows) {
    final episodes = [
      for (final row in rows)
        for (final item in row.items)
          if (_upNext(row, item)) item,
    ];
    final asked = episodes.map((e) => '${e.id}:${e.isPlayed}').join(',');
    if (asked == _asked) return;
    _asked = asked;
    _load(episodes, ++_request);
  }

  Future<void> _load(List<AggregatedItem> episodes, int request) async {
    final shows = <MediaServerClient, Set<String>>{};
    for (final episode in episodes) {
      final client = _clientFor(episode);
      if (client != null) {
        (shows[client] ??= {}).add(episode.seriesId!);
      }
    }
    final counts = <String, int>{};
    try {
      for (final MapEntry(key: client, value: ids) in shows.entries) {
        final data = await client.itemsApi.getItems(ids: ids.toList());
        for (final show in (data['Items'] as List? ?? const []).whereType<Map>()) {
          final count = (show['UserData'] as Map?)?['UnplayedItemCount'];
          if (count is num) counts['${show['Id']}'] = count.toInt();
        }
      }
    } catch (_) {
      // The cards keep their last numbers, and the next build asks again.
      if (request == _request) _asked = '';
      return;
    }
    if (_disposed || request != _request || mapEquals(counts, _counts)) return;
    _counts = counts;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
