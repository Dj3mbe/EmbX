import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:server_core/server_core.dart';

import '../../../data/models/aggregated_item.dart';
import '../../../data/models/home_row.dart';
import '../../../data/services/home_row_cache_store.dart';
import '../../../data/services/row_data_source.dart';
import '../../../data/services/user_data_sync.dart';
import '../../../l10n/current_app_localizations.dart';
import '../../../preference/library_page_layout.dart';
import '../../../preference/user_preferences.dart';
import '../../../util/lab_timer.dart';
import '../home/home_row_source.dart';
import '../home/home_view_model.dart';

/// The rows of a library's Recommended page. The ones saved from the last
/// visit show at once; the top ones are asked for again straight away and the
/// rest as the page scrolls near them.
class LibraryRowsViewModel extends ChangeNotifier implements HomeRowSource {
  LibraryRowsViewModel({
    required this.libraryId,
    required this.collectionType,
    required RowDataSource dataSource,
    required UserPreferences prefs,
    required MediaServerClient client,
  }) : _dataSource = dataSource,
       _prefs = prefs,
       _client = client,
       _store = HomeRowCacheStore(fileName: 'library_rows_$libraryId.json') {
    _layoutJson = _prefs.get(UserPreferences.libraryPages);
    _hiddenJson = _readHidden();
    _shown = _prefs.libraryPage(libraryId).shownFor(collectionType);
    _prefs.addListener(_onPrefsChanged);
    userDataSync.addListener(_onUserDataChanged);
  }

  /// What a TV shows of the page before it scrolls.
  static const _eagerRows = 2;

  /// The page size [RowDataSource] asks for.
  static const _pageSize = homeRowMaxItems;

  /// The pages last opened, oldest first, so opening one again doesn't wait
  /// for the disk.
  static final _recent = <String, List<HomeRow>>{};
  static const _recentLimit = 4;

  final String libraryId;
  final String collectionType;
  final RowDataSource _dataSource;
  final UserPreferences _prefs;
  final MediaServerClient _client;
  final HomeRowCacheStore _store;

  late List<LibraryPageRow> _shown;
  late String _layoutJson;
  late (String, String) _hiddenJson;

  /// Each shown row, or none while it has nothing to show.
  final _byKind = <LibraryPageRow, HomeRow>{};
  final _waiting = <LibraryPageRow>{};
  final _paging = <LibraryPageRow>{};

  /// What the server answered for the rows it didn't give.
  final _failed = <LibraryPageRow, Object>{};
  final _offsets = <LibraryPageRow, int>{};
  List<HomeRow> _rows = const [];
  bool _isLoading = true;
  bool _disposed = false;

  @override
  List<HomeRow> get rows => _rows;

  @override
  bool get isLoading => _isLoading;

  /// Why there is nothing to show, or null when there is or when the library
  /// just has nothing for these rows.
  Object? get error =>
      _isLoading || _rows.isNotEmpty ? null : _failed.values.firstOrNull;

  @override
  bool get hasDeferredSections => _waiting.isNotEmpty;

  @override
  ImageApi imageApiForServer(String serverId) => _dataSource.imageApi;

  String get _cacheKey =>
      '${_client.baseUrl}|${_client.userId}|$libraryId'
      '|${_prefs.get(UserPreferences.blockedParentalRatings)}'
      '|${RowDataSource.fieldShapeToken}';

  (String, String) _readHidden() => (
    _prefs.get(UserPreferences.hiddenContinueWatchingItems),
    _prefs.get(UserPreferences.hiddenNextUpSeries),
  );

  Future<void> load() async {
    LabTimer.start('library');
    final saved = _recent[_cacheKey] ?? await _store.read(_cacheKey);
    if (_disposed) return;
    final savedById = {for (final row in saved ?? const <HomeRow>[]) row.id: row};
    final placed = <LibraryPageRow>[];
    for (final kind in _shown) {
      final row = savedById[_rowId(kind)];
      if (row != null) {
        _byKind[kind] = _filtered(kind, row.copyWith(title: _title(kind)));
      } else if (saved == null) {
        _byKind[kind] = _placeholder(kind);
      } else {
        // Empty last time, so it loads without flashing its title.
        continue;
      }
      placed.add(kind);
    }
    _waiting.addAll(placed.skip(_eagerRows));
    _publish();
    if (savedById.isNotEmpty) {
      // Rows from memory show while the page is still being built.
      scheduleMicrotask(
        () => LabTimer.lap('library', 'Library: saved rows shown'),
      );
    }
    await Future.wait([
      for (final kind in _shown)
        if (!_waiting.contains(kind)) _loadRow(kind),
    ]);
    if (_disposed) return;
    _isLoading = false;
    LabTimer.stop('library', 'Library: first rows loaded');
    _publish();
    _save();
  }

  /// Asks for every row again after [error].
  Future<void> retry() {
    _failed.clear();
    _isLoading = true;
    return load();
  }

  @override
  Future<void> refresh({
    bool preserveExisting = true,
    bool newMediaBar = false,
  }) async {
    await Future.wait([
      for (final kind in _shown)
        if (!_waiting.contains(kind)) _loadRow(kind),
    ]);
    _save();
  }

  /// Asks again for the rows that playing or marking something changes.
  Future<void> refreshWatching() async {
    if (error != null) return retry();
    await Future.wait([
      for (final kind in const [LibraryPageRow.resume, LibraryPageRow.nextUp])
        if (_shown.contains(kind) && !_waiting.contains(kind)) _loadRow(kind),
    ]);
    _save();
  }

  @override
  void loadSectionsNear(Iterable<HomeRow> nearRows) {
    if (_waiting.isEmpty) return;
    final near = {for (final row in nearRows) row.id};
    final due = [
      for (final kind in _waiting)
        if (near.contains(_rowId(kind))) kind,
    ];
    if (due.isEmpty) return;
    _waiting.removeAll(due);
    unawaited(Future.wait(due.map(_loadRow)).then((_) => _save()));
  }

  @override
  Future<void> loadMoreForRow(int rowIndex) async {
    if (rowIndex < 0 || rowIndex >= _rows.length) return;
    final row = _rows[rowIndex];
    final kind = _shown.firstWhere((kind) => _byKind[kind]?.id == row.id);
    if (!row.hasMore || !_paging.add(kind)) return;
    // Cards are left out of these rows after the server answers, so the cards
    // on screen don't say how far into its list the row is.
    final offset =
        _offsets[kind] ?? (_dropsCards(kind) ? _pageSize : row.items.length);
    try {
      final (items, total) = await _dataSource.loadMore(
        row: row,
        serverId: _client.baseUrl,
        offset: offset,
      );
      // Refreshed meanwhile, so the page belongs to an older list.
      if (_disposed || !identical(_byKind[kind], row)) return;
      final next = offset + _pageSize;
      _offsets[kind] = next;
      if (!_dropsCards(kind)) {
        _byKind[kind] = row.copyWith(
          items: items,
          totalCount: items.length > row.items.length ? total : items.length,
        );
      } else {
        final paged = _filtered(kind, row.copyWith(items: items));
        final unread = items.length > row.items.length && total > next
            ? total - next
            : 0;
        _byKind[kind] = paged.copyWith(
          totalCount: paged.items.length + unread,
        );
      }
      _publish();
    } catch (_) {
      // The next scroll to the row's end asks again.
    } finally {
      _paging.remove(kind);
    }
  }

  @override
  Future<List<AggregatedItem>> loadFullRow(HomeRow row) async {
    final kind = LibraryPageRow.values.firstWhere(
      (kind) => _rowId(kind) == row.id,
    );
    final full = await _fetch(
      kind,
      limit: _dropsCards(kind) ? fullPlaybackRow : fullRecentRow,
    );
    return _filtered(kind, full).items;
  }

  Future<void> _loadRow(LibraryPageRow kind) async {
    HomeRow? row;
    try {
      row = _filtered(kind, await _fetch(kind)).copyWith(title: _title(kind));
      _failed.remove(kind);
    } catch (e) {
      debugPrint('[Library] ${kind.name} failed: $e');
      // Top Rated starts from TMDB's chart, so it can fail with the server fine.
      if (kind != LibraryPageRow.topRated) _failed[kind] = e;
      // A failed refresh keeps the cards it has.
      if (!(_byKind[kind]?.isLoading ?? false)) return;
    }
    if (_disposed || !_shown.contains(kind)) return;
    _offsets.remove(kind);
    if (row == null || row.items.isEmpty) {
      _byKind.remove(kind);
    } else {
      _byKind[kind] = row;
    }
    _publish();
  }

  Future<HomeRow> _fetch(
    LibraryPageRow kind, {
    int limit = homeRowMaxItems,
  }) => switch (kind) {
    LibraryPageRow.resume => _dataSource.loadLibraryResume(
      libraryId,
      _client.baseUrl,
      limit: limit,
    ),
    LibraryPageRow.nextUp => _dataSource.loadLibraryNextUp(
      libraryId,
      _client.baseUrl,
      limit: limit,
    ),
    LibraryPageRow.recentlyAdded => _dataSource.loadLatestMedia(
      libraryId,
      '',
      _client.baseUrl,
      collectionType,
      limit,
    ),
    LibraryPageRow.recentlyReleased => _dataSource.loadRecentlyReleased(
      libraryId,
      '',
      _client.baseUrl,
      collectionType,
      limit,
    ),
    LibraryPageRow.topRated => _dataSource.loadLibraryTopRated(
      libraryId,
      _client.baseUrl,
      collectionType,
    ),
  };

  String _rowId(LibraryPageRow kind) => switch (kind) {
    LibraryPageRow.resume => 'resume_$libraryId',
    LibraryPageRow.nextUp => 'nextUp_$libraryId',
    LibraryPageRow.recentlyAdded => 'latest_$libraryId',
    LibraryPageRow.recentlyReleased => 'recently_released_$libraryId',
    LibraryPageRow.topRated => 'topRated_$libraryId',
  };

  static String _title(LibraryPageRow kind) {
    final l10n = currentAppLocalizations();
    return switch (kind) {
      LibraryPageRow.resume => l10n.continueWatching,
      LibraryPageRow.nextUp => l10n.nextUp,
      LibraryPageRow.recentlyAdded => l10n.recentlyAdded,
      LibraryPageRow.recentlyReleased => l10n.recentlyReleased,
      LibraryPageRow.topRated => l10n.siloSectionTopRated,
    };
  }

  HomeRow _placeholder(LibraryPageRow kind) => HomeRow(
    id: _rowId(kind),
    title: _title(kind),
    rowType: switch (kind) {
      LibraryPageRow.resume => HomeRowType.resume,
      LibraryPageRow.nextUp => HomeRowType.nextUp,
      LibraryPageRow.recentlyReleased => HomeRowType.recentlyReleased,
      LibraryPageRow.recentlyAdded ||
      LibraryPageRow.topRated => HomeRowType.latestMedia,
    },
    isLoading: true,
  );

  static bool _dropsCards(LibraryPageRow kind) =>
      kind == LibraryPageRow.resume || kind == LibraryPageRow.nextUp;

  /// Continue Watching and Next Up leave out what the viewer removed, and
  /// Continue Watching shows a title once, as they do on Home.
  HomeRow _filtered(LibraryPageRow kind, HomeRow row) => switch (kind) {
    LibraryPageRow.resume => row.copyWith(
      items: HomeViewModel.appendNewArrivals(
        const [],
        _prefs.filterContinueWatching(row.items),
      ),
    ),
    LibraryPageRow.nextUp => row.copyWith(
      items: _prefs.filterNextUp(row.items),
    ),
    _ => row,
  };

  void _onPrefsChanged() {
    final hidden = _readHidden();
    if (hidden != _hiddenJson) {
      _hiddenJson = hidden;
      for (final kind in const [LibraryPageRow.resume, LibraryPageRow.nextUp]) {
        final row = _byKind[kind];
        if (row == null || row.isLoading) continue;
        final kept = _filtered(kind, row);
        if (kept.items.isEmpty) {
          _byKind.remove(kind);
        } else {
          _byKind[kind] = kept;
        }
      }
      _publish();
      _save();
    }
    final layout = _prefs.get(UserPreferences.libraryPages);
    if (layout == _layoutJson) return;
    _layoutJson = layout;
    final before = _shown.toSet();
    _shown = _prefs.libraryPage(libraryId).shownFor(collectionType);
    final gone = before.difference(_shown.toSet());
    _byKind.removeWhere((kind, _) => gone.contains(kind));
    _failed.removeWhere((kind, _) => gone.contains(kind));
    _waiting.removeAll(gone);
    final added = [
      for (final kind in _shown)
        if (!before.contains(kind)) kind,
    ];
    for (final kind in added) {
      _byKind[kind] = _placeholder(kind);
    }
    _publish();
    if (added.isNotEmpty) {
      unawaited(Future.wait(added.map(_loadRow)).then((_) => _save()));
    }
  }

  /// Repaints watched ticks and progress on the cards already here.
  void _onUserDataChanged() {
    var changed = false;
    for (final MapEntry(key: kind, value: row) in _byKind.entries.toList()) {
      final items = userDataSync.applyAll(row.items);
      if (identical(items, row.items)) continue;
      _byKind[kind] = row.copyWith(items: items);
      changed = true;
    }
    if (changed) _publish();
  }

  void _publish() {
    if (_disposed) return;
    _rows = [for (final kind in _shown) ?_byKind[kind]];
    notifyListeners();
  }

  void _save() {
    if (_disposed || _isLoading) return;
    final rows = [
      for (final row in _rows)
        if (!row.isLoading) row,
    ];
    // Kept as empty, the next visit would open without its placeholders.
    if (rows.isEmpty && _failed.isNotEmpty) return;
    _recent.remove(_cacheKey);
    if (_recent.length >= _recentLimit) _recent.remove(_recent.keys.first);
    _recent[_cacheKey] = rows;
    unawaited(_store.write(_cacheKey, rows));
  }

  @override
  void dispose() {
    _disposed = true;
    _prefs.removeListener(_onPrefsChanged);
    userDataSync.removeListener(_onUserDataChanged);
    super.dispose();
  }
}
