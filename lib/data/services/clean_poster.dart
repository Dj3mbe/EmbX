import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/aggregated_item.dart';
import 'clean_backdrop_service.dart';

/// Looks a poster path up on TMDB: empty when it has none, null when it can't
/// be reached.
typedef PosterLookup = Future<String?> Function(
  String type,
  String tmdbId,
  String apiKey,
);

/// TMDB's own posters for Home's film and show cards, in place of the server's,
/// which carry a third party's signs and ratings. A title costs one lookup
/// ever: its path is kept on the device, under its TMDB id, so the 4K and HD
/// copies share it.
class CleanPoster extends ChangeNotifier {
  CleanPoster({PosterLookup? lookup})
    : _lookup = lookup ?? CleanBackdropService.instance.posterPath;

  static final instance = CleanPoster();

  static const _storeKey = 'embx_posters';
  static const _kept = 1500;
  static const _atOnce = 4;

  /// How long TMDB is left alone after it can't be reached, so Home draws the
  /// server's posters at once rather than one timeout at a time.
  static const _rest = Duration(minutes: 1);

  final PosterLookup _lookup;

  /// Poster path by `type:id`; empty when TMDB has none.
  final _known = <String, String>{};
  final _asking = <String>{};

  /// Unreachable this session, so a card that shows the server's poster
  /// doesn't go blank to ask again.
  final _failed = <String>{};
  final _waiting = Queue<({String key, String apiKey})>();
  int _running = 0;
  DateTime _backAt = DateTime(0);
  bool _loaded = false;
  Timer? _notify;
  Timer? _save;

  /// Reads what earlier sessions found. Cheap, and safe to call again.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_storeKey);
      if (raw == null) return;
      final stored = jsonDecode(raw);
      if (stored is! Map) return;
      for (final MapEntry(:key, :value) in stored.entries) {
        if (value is String) _known['$key'] ??= value;
      }
      if (_known.isNotEmpty) notifyListeners();
    } catch (_) {}
  }

  static String? _key(AggregatedItem item) {
    final type = switch (item.type) {
      'Movie' => 'movie',
      'Series' => 'tv',
      _ => null,
    };
    final id = type == null ? null : CleanBackdropService.tmdbIdOf(item.rawData);
    return id == null ? null : '$type:$id';
  }

  /// The poster's path, `''` when the server's is to be used, or null while
  /// the answer is on its way.
  String? pathFor(AggregatedItem item, String apiKey) {
    final key = _key(item);
    if (key == null || apiKey.isEmpty) return '';
    final known = _known[key];
    if (known != null) return known;
    if (_asking.contains(key)) return null;
    if (_failed.contains(key)) return '';
    if (DateTime.now().isBefore(_backAt)) {
      _failed.add(key);
      return '';
    }
    _asking.add(key);
    _waiting.add((key: key, apiKey: apiKey));
    _next();
    return null;
  }

  void _next() {
    while (_running < _atOnce && _waiting.isNotEmpty) {
      _running++;
      unawaited(_ask(_waiting.removeFirst()));
    }
  }

  Future<void> _ask(({String key, String apiKey}) wanted) async {
    final [type, id] = wanted.key.split(':');
    String? path;
    try {
      path = await _lookup(type, id, wanted.apiKey);
    } catch (_) {}
    _running--;
    _asking.remove(wanted.key);
    if (path == null) {
      _backAt = DateTime.now().add(_rest);
      final unasked = {for (final waiting in _waiting) waiting.key};
      _failed.addAll({wanted.key, ...unasked});
      _asking.removeAll(unasked);
      _waiting.clear();
    } else {
      _remember(wanted.key, path);
    }
    // One redraw for the answers that land together.
    _notify ??= Timer(const Duration(milliseconds: 150), () {
      _notify = null;
      notifyListeners();
    });
    _next();
  }

  void _remember(String key, String path) {
    if (_known.length >= _kept) _known.remove(_known.keys.first);
    _known[key] = path;
    _save?.cancel();
    _save = Timer(const Duration(seconds: 2), () async {
      try {
        await (await SharedPreferences.getInstance()).setString(
          _storeKey,
          jsonEncode(_known),
        );
      } catch (_) {}
    });
  }
}
