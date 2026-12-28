import 'package:flutter/foundation.dart';

/// The full items Home's hero just read, handed to the title page opened from
/// the same card, so the page doesn't wait for the server to say it again.
abstract final class TitleHandover {
  /// Past this a title may have been watched somewhere else since.
  static const freshFor = Duration(minutes: 1);
  static const _limit = 12;

  static final _given = <String, ({Map<String, dynamic> raw, DateTime at})>{};

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  static String _key(String? userId, String serverId, String itemId) =>
      '$userId|$serverId|$itemId';

  static void give({
    required String? userId,
    required String serverId,
    required String itemId,
    required Map<String, dynamic> raw,
  }) {
    final key = _key(userId, serverId, itemId);
    _given.remove(key);
    if (_given.length >= _limit) _given.remove(_given.keys.first);
    _given[key] = (raw: {...raw}, at: clock());
  }

  /// The item, once, while it's fresh.
  static Map<String, dynamic>? take({
    required String? userId,
    required String serverId,
    required String itemId,
  }) {
    final given = _given.remove(_key(userId, serverId, itemId));
    if (given == null || clock().difference(given.at) > freshFor) return null;
    return given.raw;
  }

  @visibleForTesting
  static void clear() => _given.clear();
}
