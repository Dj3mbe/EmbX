import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:server_core/server_core.dart';

import '../../l10n/current_app_localizations.dart';
import '../../preference/user_preferences.dart';
import '../../util/lab_timer.dart';
import '../../util/trace.dart';
import '../models/aggregated_item.dart';
import '../repositories/multi_server_repository.dart';
import '../repositories/search_repository.dart';
import '../services/plugin_sync_service.dart';
import '../utils/blocked_ratings.dart';
import '../utils/merged_copies.dart';

class SearchResultGroup {
  final String title;
  final List<String> itemTypes;
  final List<AggregatedItem> items;

  const SearchResultGroup({
    required this.title,
    required this.itemTypes,
    this.items = const [],
  });

  SearchResultGroup copyWith({List<AggregatedItem>? items}) =>
      SearchResultGroup(title: title, itemTypes: itemTypes, items: items ?? this.items);
}

/// What Moonbase's natural-language search found in the library.
class SmartSearchResults {
  final List<AggregatedItem> items;

  const SmartSearchResults({this.items = const []});

  static const empty = SmartSearchResults();

  bool get isEmpty => items.isEmpty;

  /// A server still building its first index answers with Ready false.
  factory SmartSearchResults.fromJson(
    Map<String, dynamic> json, {
    required String serverId,
  }) {
    if (json['Ready'] != true) return empty;
    return SmartSearchResults(
      items: withoutBlockedItems([
        for (final raw
            in (json['Items'] as List? ?? const []).whereType<Map>())
          AggregatedItem(
            id: raw['Id']?.toString() ?? '',
            serverId: serverId,
            rawData: raw.cast<String, dynamic>(),
          ),
      ]),
    );
  }
}

enum SearchState { idle, loading, ready, error }

/// What one search has in so far, so a search that was cut off goes on from
/// there.
class _SearchProgress {
  List<SearchResultGroup>? groups;
  bool restIn = false;
  List<AggregatedItem>? people;
  bool smartIn = false;
  bool finished = false;
}

class SearchViewModel extends ChangeNotifier {
  final SearchRepository _searchRepository;
  final MediaServerClient _client;
  final String? _scopedParentId;
  // Only set when search should cover every signed-in server.
  final MultiServerRepository? _multiServerRepository;
  final PluginSyncService? _pluginSync;

  SearchViewModel(
    this._searchRepository,
    this._client, {
    String? scopedParentId,
    MultiServerRepository? multiServerRepository,
    PluginSyncService? pluginSync,
  }) : _multiServerRepository = multiServerRepository,
       _pluginSync = pluginSync,
       _scopedParentId =
           (scopedParentId != null && scopedParentId.isNotEmpty)
               ? scopedParentId
               : null;

  ImageApi imageApiFor(AggregatedItem item) =>
      _multiServerRepository?.getImageApiForServer(item.serverId) ??
      _client.imageApi;

  Map<String, String> _serverNames = const {};

  /// The server [item] came from, or null when only one server was searched.
  String? serverNameFor(AggregatedItem item) => _serverNames[item.serverId];

  SearchState _state = SearchState.idle;
  SearchState get state => _state;

  String _query = '';
  String get query => _query;

  List<SearchResultGroup> _results = const [];
  List<SearchResultGroup> get results => _results;

  SmartSearchResults _smartResults = SmartSearchResults.empty;
  SmartSearchResults get smartResults => _smartResults;
  // The query [_smartResults] answered, so searching it again (on submit after
  // the debounce already ran) keeps the rows up until the new answer lands.
  String _smartQuery = '';

  Object? _error;
  Object? get error => _error;

  Timer? _debounceTimer;
  Timer? _settleTimer;
  Completer<bool> _typingStopped = Completer();
  // True once the current query's titles are in and typing has stopped, false
  // when another query replaces it or its search fails.
  Completer<bool> _extras = Completer();

  static const _debounceMs = 300;
  // Everything but movies and series waits this long after the last key, so a
  // half-typed word doesn't queue slow requests ahead of the finished one.
  static const _settleDelay = Duration(milliseconds: 1200);
  static const _resultLimit = 24;
  static const _titlesFetchLimit = 100;
  static const _globalFetchLimit = 240;
  // Some servers answer a people search far slower than everything else, so
  // the other results don't wait for it and it's dropped if it takes too long.
  static const _peopleTimeout = Duration(seconds: 10);
  static const _smartTimeout = Duration(seconds: 10);

  // Counts searches, so people that answer late only fill in their own search.
  int _searchRun = 0;

  /// What the current query has in, or null until its search starts.
  _SearchProgress? _progress;
  RequestScope _requests = RequestScope(stopsRunning: true);
  bool _paused = false;
  // A search was still going when a page opened over it.
  bool _cutOff = false;

  Future<T> _ask<T>(Future<T> Function() request) =>
      runInRequestScope(request, _requests);

  /// Stops what is still being searched for while another page is on top, so
  /// that page doesn't share the server with it. What is in stays on screen.
  void pause() {
    if (_paused) return;
    _paused = true;
    _cutOff = _query.isNotEmpty && !(_progress?.finished ?? false);
    if (!_cutOff) return;
    _debounceTimer?.cancel();
    _settleTimer?.cancel();
    _endWaits();
    _stopRequests();
    // A page opens in the middle of a build, where the readout can't change.
    scheduleMicrotask(
      () => LabTimer.note('Search: stopped, a page opened'),
    );
  }

  /// Stops what the search so far still asks for. It counts as an older one
  /// from here, so being stopped can't show as an error.
  void _stopRequests() {
    _searchRun++;
    _requests.close();
    _requests = RequestScope(stopsRunning: true);
  }

  /// Searches for what [pause] cut off.
  void resume() {
    if (!_paused) return;
    _paused = false;
    if (!_cutOff) return;
    final progress = _progress;
    _restartSettle();
    _typingStopped.complete(true);
    _executeSearch(_query, progress);
  }

  static List<SearchResultGroup> _searchGroups() {
    final l10n = currentAppLocalizations();
    return [
      SearchResultGroup(title: l10n.movies, itemTypes: const ['Movie']),
      SearchResultGroup(title: l10n.series, itemTypes: const ['Series']),
      SearchResultGroup(title: l10n.seasons, itemTypes: const ['Season']),
      SearchResultGroup(title: l10n.episodes, itemTypes: const ['Episode']),
      SearchResultGroup(title: l10n.videos, itemTypes: const ['Video']),
      SearchResultGroup(title: l10n.musicVideos, itemTypes: const ['MusicVideo']),
      SearchResultGroup(title: l10n.trailers, itemTypes: const ['Trailer']),
      SearchResultGroup(title: l10n.playlists, itemTypes: const ['Playlist']),
      SearchResultGroup(title: l10n.photoAlbums, itemTypes: const ['PhotoAlbum']),
      SearchResultGroup(title: l10n.photos, itemTypes: const ['Photo']),
      SearchResultGroup(title: l10n.collections, itemTypes: const ['BoxSet']),
      SearchResultGroup(title: l10n.people, itemTypes: const ['Person']),
      SearchResultGroup(
        title: l10n.folders,
        itemTypes: const ['Folder', 'CollectionFolder', 'UserView'],
      ),
    ];
  }

  void searchDebounced(String query) {
    final trimmed = query.trim();
    if (trimmed == _query) return;
    _query = trimmed;

    _debounceTimer?.cancel();
    _restartSettle();

    if (trimmed.isEmpty) {
      _results = const [];
      _smartResults = SmartSearchResults.empty;
      _smartQuery = '';
      _state = SearchState.idle;
      notifyListeners();
      return;
    }

    _state = SearchState.loading;
    notifyListeners();

    _settleTimer = Timer(_settleDelay, () => _typingStopped.complete(true));
    _debounceTimer = Timer(
      const Duration(milliseconds: _debounceMs),
      () => _executeSearch(trimmed),
    );
  }

  void searchImmediate(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    _query = trimmed;
    _debounceTimer?.cancel();
    _restartSettle();
    _typingStopped.complete(true);
    _state = SearchState.loading;
    notifyListeners();
    _executeSearch(trimmed);
  }

  void _restartSettle() {
    _settleTimer?.cancel();
    _endWaits();
    _stopRequests();
    _typingStopped = Completer();
    _extras = Completer();
    _progress = null;
    _cutOff = false;
  }

  void _endWaits() {
    if (!_typingStopped.isCompleted) _typingStopped.complete(false);
    if (!_extras.isCompleted) _extras.complete(false);
  }

  /// True once [query]'s movies and series are in and typing has stopped;
  /// false when it is no longer the current search.
  Future<bool> waitForExtras(String query) =>
      query.trim() == _query ? _extras.future : Future.value(false);

  Future<void> _executeSearch(String query, [_SearchProgress? progress]) =>
      traceAsync(
        'mf.search.run',
        () => _runSearch(query, progress ?? _SearchProgress()),
      );

  Future<void> _runSearch(String query, _SearchProgress progress) async {
    if (query != _query) return;
    final run = ++_searchRun;
    _progress = progress;
    final typingStopped = _typingStopped.future;
    final extras = _extras;
    bool stale() => run != _searchRun || query != _query;

    LabTimer.start('search');
    try {
      final scoped = _scopedParentId != null;
      final titlesIn = progress.groups != null;
      final List<SearchResultGroup> groups =
          progress.groups ??
          await _ask(
            () => scoped
                ? _searchScoped(query, _searchGroups())
                : _searchTitleGroups(query, _searchGroups()),
          );
      if (stale()) return;
      progress.groups = groups;

      if (_smartQuery != query) {
        _smartResults = SmartSearchResults.empty;
        _smartQuery = query;
      }
      void show() {
        _results = _withPeople(
          progress.groups ?? groups,
          progress.people ?? const [],
        );
        _state = SearchState.ready;
        notifyListeners();
      }

      if (!titlesIn && groups.any((g) => g.items.isNotEmpty)) {
        show();
        LabTimer.lap('search', 'Search: titles');
      }

      if (!await typingStopped || stale()) return;
      if (!extras.isCompleted) extras.complete(true);

      // People and smart results fill in as they answer, but only the library
      // search takes the screen off loading when there were no titles.
      if (scoped) progress.restIn = true;
      await Future.wait([
        if (!progress.restIn)
          _ask(() => _searchRest(query, groups)).then((all) {
            if (stale()) return;
            progress
              ..groups = all
              ..restIn = true;
            if (all.any((g) => g.items.isNotEmpty)) show();
            LabTimer.stop('search', 'Search: the rest');
          }),
        if (!scoped && progress.people == null)
          _ask(() => _searchPeople(query)).then((found) {
            if (stale()) return;
            progress.people = found;
            if (found.isEmpty) return;
            if (progress.restIn || _state == SearchState.ready) show();
          }),
        if (!progress.smartIn)
          _ask(() => _fetchSmartResults(query)).then((found) {
            if (stale()) return;
            progress.smartIn = true;
            if (found.isEmpty) return;
            _smartResults = found;
            if (progress.restIn || _state == SearchState.ready) show();
          }),
      ], eagerError: true);
      if (stale()) return;
      progress.finished = true;
      // Nothing at all, or only people or smart results.
      show();
      if (scoped) LabTimer.stop('search', 'Search: all');
    } catch (e) {
      if (!extras.isCompleted) extras.complete(false);
      if (stale()) return;
      progress.finished = true;
      // Titles already on screen stay there if the rest fails.
      if (_state == SearchState.ready) return;
      _error = e;
      _state = SearchState.error;
      notifyListeners();
    }
  }

  Future<List<SearchResultGroup>> _searchScoped(
    String query,
    List<SearchResultGroup> activeGroups,
  ) => Future.wait(
    activeGroups.map((group) async {
      if (group.itemTypes.contains('Person')) return group;
      final items = await _searchRepository.search(
        query,
        includeItemTypes: group.itemTypes,
        parentId: _scopedParentId,
        limit: _resultLimit,
      );
      return group.copyWith(items: items);
    }),
  );

  /// Every group in order with only movies and series filled in.
  Future<List<SearchResultGroup>> _searchTitleGroups(
    String query,
    List<SearchResultGroup> activeGroups,
  ) async {
    // Looked up once before the searches start, so each of them reuses it
    // instead of looking the servers up again.
    final sessions = await _multiServerRepository?.getLoggedInServers();
    _serverNames = sessions != null && sessions.length > 1
        ? {for (final session in sessions) session.server.id: session.server.name}
        : const {};
    return _fillGroups(
      activeGroups,
      await _searchEachServer(
        (repository) =>
            repository.searchTitles(query, limit: _titlesFetchLimit),
        label: 'title search',
      ),
    );
  }

  /// [titles] with every other library group filled in.
  Future<List<SearchResultGroup>> _searchRest(
    String query,
    List<SearchResultGroup> titles,
  ) async => _fillGroups(
    titles,
    await _searchEachServer(
      (repository) => repository.searchGroups(
        query,
        [
          for (final group in titles)
            if (!group.itemTypes.contains('Person')) group.itemTypes,
        ],
        perGroup: _resultLimit,
        limit: _globalFetchLimit,
        except: SearchRepository.titleTypes,
      ),
      label: 'search',
    ),
  );

  Future<List<AggregatedItem>> _searchPeople(String query) => _searchEachServer(
    (repository) => giveUpAfter(
      _peopleTimeout,
      () => repository.searchPeople(query, limit: _resultLimit),
    ),
    label: 'people search',
  ).then(_interleave).catchError((_) => <AggregatedItem>[]);

  /// [groups] with the items of [perServerItems] in the groups still empty.
  List<SearchResultGroup> _fillGroups(
    List<SearchResultGroup> groups,
    List<List<AggregatedItem>> perServerItems,
  ) {
    final foldsCopies =
        _serverNames.isNotEmpty &&
        GetIt.instance.isRegistered<UserPreferences>() &&
        GetIt.instance<UserPreferences>().effectiveMergeLibrariesByType;

    return [
      for (final group in groups)
        if (group.items.isNotEmpty || group.itemTypes.contains('Person'))
          group
        else
          group.copyWith(
            items: _groupItems(group, perServerItems, foldsCopies),
          ),
    ];
  }

  static List<AggregatedItem> _groupItems(
    SearchResultGroup group,
    List<List<AggregatedItem>> perServerItems,
    bool foldsCopies,
  ) {
    final matched = _interleave([
      for (final items in perServerItems)
        items.where((item) => group.itemTypes.contains(item.type)).toList(),
    ]);
    // With merged libraries a title several servers hold is one result.
    final shown = foldsCopies ? foldCopies(matched) : matched;
    return shown.take(_resultLimit).toList();
  }

  /// The groups that have something to show, with [people] in the People
  /// group.
  static List<SearchResultGroup> _withPeople(
    List<SearchResultGroup> groups,
    List<AggregatedItem> people,
  ) => [
    for (final group in groups)
      if (group.itemTypes.contains('Person'))
        group.copyWith(items: people.take(_resultLimit).toList())
      else
        group,
  ].where((g) => g.items.isNotEmpty).toList();

  Future<List<List<AggregatedItem>>> _searchEachServer(
    Future<List<AggregatedItem>> Function(SearchRepository repository) search, {
    required String label,
  }) async {
    final multiServer = _multiServerRepository;
    if (multiServer == null) return [await search(_searchRepository)];
    return multiServer.searchEachServer(search, label: label);
  }

  /// Takes one result from each server in turn, so every server keeps its own
  /// ranking and none crowds the others out of a capped group.
  static List<AggregatedItem> _interleave(List<List<AggregatedItem>> perServer) {
    final longest = perServer.fold(0, (most, items) => max(most, items.length));
    return [
      for (var i = 0; i < longest; i++)
        for (final items in perServer)
          if (i < items.length) items[i],
    ];
  }

  Future<SmartSearchResults> _fetchSmartResults(String query) async {
    final pluginSync = _pluginSync;
    if (pluginSync == null || !pluginSync.smartSearchEnabled) {
      return SmartSearchResults.empty;
    }
    if (_scopedParentId != null || query.toLowerCase().startsWith('studio:')) {
      return SmartSearchResults.empty;
    }
    // A single word is a title or a name, which the normal search handles.
    if (query.split(RegExp(r'\s+')).length < 2) return SmartSearchResults.empty;
    try {
      final data = await pluginSync
          .fetchSmartSearch(_client, query)
          .timeout(_smartTimeout);
      if (data == null) return SmartSearchResults.empty;
      return SmartSearchResults.fromJson(data, serverId: _client.baseUrl);
    } catch (_) {
      return SmartSearchResults.empty;
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _settleTimer?.cancel();
    _endWaits();
    // Keeps searches that answer after the screen closed from landing on it.
    _searchRun++;
    _requests.close();
    super.dispose();
  }
}
