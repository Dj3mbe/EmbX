import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/aggregated_item.dart';
import 'clean_backdrop_service.dart';

/// Clean TMDB pictures for Home cards, in place of server art that can carry a
/// third party's overlay: a film's or show's textless backdrop, or, for Next
/// Up, an episode's still. Each answer is kept on the device, so a title costs
/// one lookup ever, and Home draws known ones straight away. A show's cards
/// share one answer, whichever episode is next.
class CleanCardArt extends ChangeNotifier {
  CleanCardArt._();

  static final instance = CleanCardArt._();

  static const _storeKey = 'embx_card_art2';
  static const _oldStoreKey = 'embx_card_art';
  static const _kept = 600;
  static const _wait = Duration(seconds: 2);

  /// Item id to picture address; empty when TMDB has none.
  final _known = <String, String>{};
  final _asking = <String>{};
  // Unreachable this session: the server's art until the next one.
  final _failed = <String>{};
  bool _loaded = false;
  Timer? _notify;
  Timer? _save;

  /// Reads what earlier sessions found. Cheap, and safe to call again.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      // The first format kept an episode's small still under its own id.
      if (prefs.containsKey(_oldStoreKey)) unawaited(prefs.remove(_oldStoreKey));
      final raw = prefs.getString(_storeKey);
      if (raw == null) return;
      final stored = jsonDecode(raw);
      if (stored is Map) {
        stored.forEach((k, v) {
          if (v is String) _known[k.toString()] = v;
        });
        if (_known.isNotEmpty) notifyListeners();
      }
    } catch (_) {}
  }

  /// Where an item's answer is kept: an episode shown by its show's art shares
  /// the show's entry.
  static String _key(AggregatedItem item, bool byShow) =>
      byShow && item.type == 'Episode' && item.seriesId != null
      ? 's:${item.seriesId}'
      : item.id;

  /// The card's clean picture, '' when TMDB has none, or null while unknown.
  /// With [byShow] an episode gets its show's backdrop rather than its still.
  String? cached(AggregatedItem item, {bool byShow = false}) {
    final key = _key(item, byShow);
    return _known[key] ?? (_failed.contains(key) ? '' : null);
  }

  bool isAsking(AggregatedItem item, {bool byShow = false}) =>
      _asking.contains(_key(item, byShow));

  void request(AggregatedItem item, String apiKey, {bool byShow = false}) {
    final key = _key(item, byShow);
    if (_known.containsKey(key) || _failed.contains(key) || !_asking.add(key)) {
      return;
    }
    _find(item, apiKey, byShow).timeout(_wait, onTimeout: () => null).then((
      url,
    ) {
      _asking.remove(key);
      // Unreachable stays unknown, to be asked again next session; an answer
      // with no picture is kept so the server's art is used without asking.
      if (url != null) {
        _remember(key, url);
      } else {
        _failed.add(key);
      }
      _notify?.cancel();
      _notify = Timer(const Duration(milliseconds: 150), notifyListeners);
    });
  }

  Future<String?> _find(AggregatedItem item, String apiKey, bool byShow) async {
    final tmdb = CleanBackdropService.instance;
    if (item.type == 'Movie' || (byShow && item.type == 'Episode')) {
      final art = await tmdb.forItem(item, apiKey);
      if (art == null) return null;
      // A card on a 4K screen is wider than the 780 size.
      return art.backdrop?.replaceFirst('/original/', '/w1280/') ?? '';
    }
    final season = item.parentIndexNumber;
    final number = item.indexNumber;
    if (item.type != 'Episode' || season == null || number == null) return '';
    final ref = await tmdb.refFor(item);
    if (ref == null) return '';
    final episodes = await tmdb.seasonEpisodes(
      tmdbId: ref.id,
      season: season,
      apiKey: apiKey,
      size: 'w300',
    );
    if (episodes == null) return null;
    return episodes[number]?.still ?? '';
  }

  void _remember(String id, String url) {
    _known.remove(id);
    if (_known.length >= _kept) _known.remove(_known.keys.first);
    _known[id] = url;
    _save?.cancel();
    _save = Timer(const Duration(seconds: 2), () async {
      try {
        (await SharedPreferences.getInstance()).setString(
          _storeKey,
          jsonEncode(_known),
        );
      } catch (_) {}
    });
  }
}
