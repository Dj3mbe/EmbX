import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Which library item each outside chart title is, kept on the device, so a
/// chart row asks Emby for known items by id instead of searching the whole
/// library by provider id on every Home load.
///
/// A key is a provider key (`tmdb.Movie.603`, `imdb.tt0133093`). Its answer
/// is the ids of the title's items (4K and HD copies sit in separate
/// libraries), or none when the server doesn't have it. Answers
/// older than [freshFor] are still used, and the caller looks them up again
/// in the background.
class LibraryMatchStore {
  LibraryMatchStore._(this._storeKey);

  static final instance = LibraryMatchStore._('embx_chart_matches');

  /// The same titles' items that sit in a library the viewer hid.
  static final hidden = LibraryMatchStore._('embx_hidden_matches');

  static const freshFor = Duration(hours: 24);
  static const _kept = 1200;

  final String _storeKey;

  /// One account's answers at a time: another account or server starts over.
  String? _scope;
  final _known = <String, ({List<String> ids, int at})>{};
  Future<void>? _loading;
  Timer? _save;

  /// The answers for [keys] that are kept, and which of them are old.
  Future<({Map<String, List<String>> ids, Set<String> stale})> lookup(
    String scope,
    Iterable<String> keys,
  ) async {
    await _open(scope);
    final now = DateTime.now().millisecondsSinceEpoch;
    final ids = <String, List<String>>{};
    final stale = <String>{};
    for (final key in keys) {
      final entry = _known[key];
      if (entry == null) continue;
      ids[key] = entry.ids;
      if (now - entry.at > freshFor.inMilliseconds) stale.add(key);
    }
    return (ids: ids, stale: stale);
  }

  /// Keeps [ids] (key to its items' ids, none for not in the library).
  void remember(String scope, Map<String, List<String>> ids) {
    if (scope != _scope || ids.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final MapEntry(:key, :value) in ids.entries) {
      _known.remove(key);
      _known[key] = (ids: value, at: now);
    }
    while (_known.length > _kept) {
      _known.remove(_known.keys.first);
    }
    _scheduleSave();
  }

  /// Drops [keys] whose item is gone, so the next load looks them up again.
  void forget(String scope, Iterable<String> keys) {
    if (scope != _scope) return;
    var changed = false;
    for (final key in keys) {
      changed = _known.remove(key) != null || changed;
    }
    if (changed) _scheduleSave();
  }

  Future<void> _open(String scope) {
    if (_scope == scope) return _loading ?? Future.value();
    _scope = scope;
    _known.clear();
    return _loading = _read(scope);
  }

  Future<void> _read(String scope) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storeKey);
      if (raw == null) return;
      final stored = jsonDecode(raw);
      if (stored is! Map || stored['scope'] != scope) return;
      final entries = stored['matches'];
      if (entries is! Map || _scope != scope) return;
      entries.forEach((key, value) {
        if (value is List && value.length == 2 && value[1] is int) {
          final ids = value[0];
          if (ids is! List) return;
          _known[key.toString()] = (
            ids: [for (final id in ids) id.toString()],
            at: value[1] as int,
          );
        }
      });
    } catch (_) {}
  }

  void _scheduleSave() {
    _save?.cancel();
    _save = Timer(const Duration(seconds: 2), () async {
      final scope = _scope;
      if (scope == null) return;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _storeKey,
          jsonEncode({
            'scope': scope,
            'matches': {
              for (final MapEntry(:key, :value) in _known.entries)
                key: [value.ids, value.at],
            },
          }),
        );
      } catch (_) {}
    });
  }
}
