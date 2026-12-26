import 'package:flutter/foundation.dart';
import 'package:server_core/server_core.dart';

import '../models/aggregated_item.dart';
import '../services/user_data_sync.dart';
import '../utils/blocked_ratings.dart';
import '../utils/merged_copies.dart';

/// [large] is a list too long for the collection page, which opens as the
/// library grid instead.
enum CollectionPageState { loading, ready, large, error }

/// A collection's page: the set itself and its films, oldest first.
class CollectionViewModel extends ChangeNotifier {
  CollectionViewModel({
    required this.collectionId,
    required MediaServerClient client,
    String? serverId,
    AggregatedItem? card,
    this.withOverviews = false,
  }) : _client = client,
       _serverId = serverId ?? client.baseUrl,
       _collection = card {
    userDataSync.addListener(_onUserDataChanged);
  }

  /// The most films a collection page shows.
  static const maxFilms = 30;

  /// Room for two copies of every film, a 4K and an HD one, and one more to
  /// tell a longer list by without having the server count it.
  static const _fetchLimit = maxFilms * 2 + 1;

  /// Whether each film comes with its description, for a page that shows it.
  final bool withOverviews;

  static const _filmFields =
      'PrimaryImageAspectRatio,SortName,ProviderIds,OfficialRating,'
      'PremiereDate,ProductionYear,UserData';

  /// Collections already found too long, so opening one again goes straight
  /// to its grid.
  static final _large = <String>{};

  final String collectionId;
  final String _serverId;
  final MediaServerClient _client;

  CollectionPageState _state = CollectionPageState.loading;
  CollectionPageState get state => _state;

  Object? _error;
  Object? get error => _error;

  AggregatedItem? _collection;

  /// The set itself: the card that opened the page until the server answers.
  AggregatedItem? get collection => _collection;

  List<AggregatedItem> _films = const [];
  List<AggregatedItem> get films => _films;

  ImageApi get imageApi => _client.imageApi;

  int get watchedCount => _films.where((film) => film.isPlayed).length;

  /// The first film not watched yet, one in progress included, or the first
  /// one once all are watched.
  AggregatedItem? get next =>
      _films.where((film) => !film.isPlayed).firstOrNull ?? _films.firstOrNull;

  /// Whether Play picks the set up part way through.
  bool get isStarted {
    final watched = watchedCount;
    final next = this.next;
    return (watched > 0 && watched < _films.length) ||
        (next != null &&
            !next.isPlayed &&
            (next.playbackPositionTicks ?? 0) > 0);
  }

  /// The first and last release years, the same one twice for a single year.
  ({int first, int last})? get years {
    final years = [for (final film in _films) ?film.productionYear]..sort();
    return years.isEmpty ? null : (first: years.first, last: years.last);
  }

  /// How long the films run together, or null while one has no length.
  Duration? get runtime {
    var total = Duration.zero;
    for (final film in _films) {
      final length = film.type == 'Movie' ? film.runtime : null;
      if (length == null) return null;
      total += length;
    }
    return total == Duration.zero ? null : total;
  }

  bool _disposed = false;

  Future<void> load() async {
    // A card that already carries a count past two copies of every film settles
    // it without a request.
    if (_large.contains(collectionId) ||
        (_collection?.childCount ?? 0) >= _fetchLimit) {
      _state = CollectionPageState.large;
      return;
    }
    _state = CollectionPageState.loading;
    _error = null;
    try {
      final details = _collectionDetails();
      final films = await _loadFilms();
      final collection = await details;
      if (_disposed) return;
      _collection = collection;
      if (films == null) {
        _large.add(collectionId);
        _state = CollectionPageState.large;
      } else {
        _films = films;
        _state = CollectionPageState.ready;
      }
    } catch (error) {
      if (_disposed) return;
      _error = error;
      _state = CollectionPageState.error;
    }
    notifyListeners();
  }

  void retry() {
    _state = CollectionPageState.loading;
    notifyListeners();
    load();
  }

  /// The card's own copy when it already has the description and the TMDB id,
  /// which saves the request. The page still works without them.
  Future<AggregatedItem?> _collectionDetails() async {
    final card = _collection;
    if (card != null &&
        card.rawData.containsKey('Overview') &&
        card.rawData.containsKey('ProviderIds')) {
      return card;
    }
    try {
      return AggregatedItem(
        id: collectionId,
        serverId: _serverId,
        rawData: await _client.itemsApi.getItem(
          collectionId,
          fields: 'Overview,ProviderIds',
        ),
      );
    } catch (_) {
      return card;
    }
  }

  /// The set's films in release order, or null for a list too long for the
  /// page.
  Future<List<AggregatedItem>?> _loadFilms() async {
    final data = await _client.itemsApi.getItems(
      parentId: collectionId,
      includeItemTypes: const ['Movie', 'Series'],
      recursive: true,
      limit: _fetchLimit,
      fields: withOverviews ? '$_filmFields,Overview' : _filmFields,
      enableImageTypes: 'Primary,Backdrop',
      imageTypeLimit: 1,
      enableTotalRecordCount: false,
    );
    final raw = (data['Items'] as List? ?? const []).whereType<Map>();
    if (raw.length >= _fetchLimit) return null;
    final films = foldCopies(
      withoutBlockedItems([
        for (final item in raw)
          if (item['Id'] != null)
            AggregatedItem(
              id: item['Id'].toString(),
              serverId: _serverId,
              rawData: item.cast<String, dynamic>(),
            ),
      ]),
    );
    if (films.length > maxFilms) return null;
    return films..sort(_byRelease);
  }

  static int _byRelease(AggregatedItem a, AggregatedItem b) {
    final byDate = _released(a).compareTo(_released(b));
    return byDate != 0
        ? byDate
        : (a.sortName ?? a.name).compareTo(b.sortName ?? b.name);
  }

  /// A film with no date goes last.
  static DateTime _released(AggregatedItem film) =>
      film.premiereDate?.toUtc() ?? DateTime.utc(film.productionYear ?? 9999);

  bool _stale = false;
  bool _syncing = false;

  void _onUserDataChanged() {
    if (_films.isEmpty) return;
    if (!_syncing) _stale = true;
    final patched = userDataSync.applyAll(_films);
    if (identical(patched, _films)) return;
    _films = patched;
    notifyListeners();
  }

  /// Reads the films' watched state again when something was played or marked
  /// since, so coming back to the page normally costs no request.
  Future<void> syncUserDataIfStale() async {
    if (!_stale || _syncing || _films.isEmpty) return;
    _stale = false;
    _syncing = true;
    try {
      await userDataSync.refreshFromServer(_client, [
        for (final film in _films) film.id,
      ]);
    } finally {
      _syncing = false;
    }
  }

  @visibleForTesting
  static void forgetLarge() => _large.clear();

  @override
  void dispose() {
    _disposed = true;
    userDataSync.removeListener(_onUserDataChanged);
    super.dispose();
  }
}
