import 'dart:async';

import 'package:custom_tv_text_field/custom_tv_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:embx_design/embx_design.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:server_core/server_core.dart';

import '../../../data/models/aggregated_item.dart';
import '../../../data/offline/connectivity_aware_media_server_client.dart';
import '../../../data/repositories/multi_server_repository.dart';
import '../../../data/repositories/search_repository.dart';
import '../../../data/services/plugin_sync_service.dart';
import '../../../data/services/recent_searches_store.dart';
import '../../../data/services/remote_search_session.dart';
import '../../../data/services/row_data_source.dart';
import '../../../data/services/voice_search_controller.dart';
import '../../../data/utils/merged_copies.dart';
import '../../../data/viewmodels/search_view_model.dart';
import '../../../preference/preference_constants.dart';
import '../../../preference/user_preferences.dart';
import '../../navigation/destinations.dart';
import '../../navigation/route_lifecycle_observer.dart';
import '../../../util/artwork_request_size.dart';
import '../../../util/lab_timer.dart';
import '../../../util/platform_detection.dart';
import '../../../util/item_watch_state.dart';
import '../../../util/tv_ui_scale.dart';
import '../../../util/wheel_scroll_controller.dart';
import '../../../util/focus/dpad_keys.dart';
import '../../../l10n/app_localizations.dart';
import '../../util/error_message.dart';
import '../../util/search_group_title_localizer.dart';
import '../../../util/focus/grid_focus_node_mixin.dart';
import '../../../util/focus/row_focus_coordinator.dart';
import '../../theme/app_theme_controller.dart';
import '../../widgets/focus/card_play_key.dart';
import '../../widgets/bottom_nav/bottom_navbar.dart';
import '../../widgets/embx_spinner.dart';
import '../../widgets/library_row.dart';
import '../../widgets/media_badge.dart';
import '../../widgets/media_card.dart';
import '../../widgets/merged_copy_picker.dart';
import '../../widgets/navigation_layout.dart';
import '../../widgets/overlay_sheet.dart';
import '../../widgets/pc_pointed.dart';
import '../../widgets/pc_scrollbar.dart';
import '../../widgets/focus/context_menu_sheet.dart';
import '../../widgets/focus/request_initial_focus.dart';
import '../../widgets/sliding_pill_tabs.dart';
import '../detail/phone/phone_detail_parts.dart';
import '../../widgets/skeleton/skeleton_library_grid.dart';
import 'search_key_grid.dart';
import 'search_recent_row.dart';

/// One row of cards: a kind of result, or a trending chart.
typedef _CardRow = ({String id, String title, List<AggregatedItem> items});

class SearchScreen extends StatefulWidget {
  final String? initialQuery;
  final String? scopedLibraryId;
  final RemoteSearchSession? remoteSearch;

  /// Starts listening as soon as the screen opens, for Kids Mode's Say it.
  final bool startVoice;

  const SearchScreen({
    super.key,
    this.initialQuery,
    this.scopedLibraryId,
    this.remoteSearch,
    this.startVoice = false,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen>
    with GridFocusNodeMixin, RouteAware {
  final _searchController = TextEditingController();
  final _voiceFocus = FocusNode(debugLabel: 'search_mic');
  final _searchFocus = FocusNode();
  final _searchInputFocus = FocusNode();
  // A TV types on its own keys beside the results.
  final _keysFocus = FocusNode(debugLabel: 'search_keys');
  final _resultsFocus = FocusNode(
    debugLabel: 'search_results',
    canRequestFocus: false,
    skipTraversal: true,
  );
  // What a TV shows before anything is typed: null while it loads.
  ({List<AggregatedItem> movies, List<AggregatedItem> shows})? _trending;
  // Trending stays up while the first letters are looked up, but doesn't come
  // back between one search and the next.
  bool _searched = false;
  final _searchTvFieldKey = GlobalKey<CustomTVTextFieldState>();
  final _resultsScrollController = PlatformDetection.isPc
      ? WheelScrollController()
      : ScrollController();
  // Per-card focus nodes for the All tab's row layout, keyed 'row:col'.
  final Map<String, FocusNode> _allRowNodes = <String, FocusNode>{};
  // Per-row keys so focusing a card can scroll its whole row (title included)
  // into view rather than just the card.
  final Map<String, GlobalKey> _allRowKeys = <String, GlobalKey>{};
  // What each All tab row shows, top to bottom, as of the last build. Nodes
  // and keys go by this rather than the row's position, so a row that arrives
  // late doesn't take focus or scroll position from the rows below it.
  List<String> _allRowIds = const [];
  // The results tab pill is a single focus stop.
  final _tabsFocusNode = FocusNode(debugLabel: 'search_tabs');
  // The newest recent search, and Try again after a failed search.
  final _recentFocusNode = FocusNode(debugLabel: 'search_recent');
  final _clearRecentFocusNode = FocusNode(debugLabel: 'search_recent_clear');
  final _retryFocusNode = FocusNode(debugLabel: 'search_retry');
  // Vertical focus model: search field, then the tabs pill. Rebuilt each build.
  final _coordinator = RowFocusCoordinator();
  final _voiceController = VoiceSearchController();
  late final SearchViewModel _vm;
  late final SearchRepository _searchRepository;
  late final RecentSearchesStore _recentSearchesStore;
  late final UserPreferences _userPreferences;
  List<String> _recentSearches = const [];
  int _selectedTab = 0;
  String? _tabSelectionQuery;
  // The tabs as of the last results, so the selection stays on its tab when a
  // group arrives late.
  List<String> _shownTabKeys = const [];
  bool _focusTabsAfterResults = false;

  /// What was last searched by voice.
  String? _spokenQuery;
  bool _applyingRemoteSearch = false;
  String _lastSearchText = '';

  // Tracks the current grid tab's content so async refreshes can restore focus
  // without stealing it from the search field.
  int _lastGridCount = -1;
  Object? _lastGridFirstId;

  /// Where typing happens: the keys on a TV, the field everywhere else.
  FocusNode get _typingNode => PlatformDetection.isTV && !PlatformDetection.isPc
      ? _keysFocus
      : _searchInputFocus;

  /// Trending covers the whole library, so a search within one library, Kids
  /// Mode and the offline catalog go without it.
  late final bool _offersTrending =
      PlatformDetection.isTV &&
      (widget.scopedLibraryId ?? '').isEmpty &&
      !_userPreferences.get(UserPreferences.kidsModeEnabled) &&
      !shouldUseOfflineCatalog();

  @override
  void initState() {
    super.initState();
    final getIt = GetIt.instance;
    _searchRepository = getIt<SearchRepository>();
    _recentSearchesStore = getIt<RecentSearchesStore>();
    _userPreferences = getIt<UserPreferences>();
    _recentSearches = _recentSearchesStore.recent;
    _vm = SearchViewModel(
      _searchRepository,
      getIt<MediaServerClient>(),
      scopedParentId: widget.scopedLibraryId,
      multiServerRepository: widget.scopedLibraryId == null &&
              _userPreferences.get(UserPreferences.enableMultiServerLibraries) &&
              !shouldUseOfflineCatalog()
          ? getIt<MultiServerRepository>()
          : null,
      pluginSync: getIt.isRegistered<PluginSyncService>()
          ? getIt<PluginSyncService>()
          : null,
    );
    _vm.addListener(_onViewModelChanged);

    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      _searchController.text = widget.initialQuery!;
      _vm.searchImmediate(widget.initialQuery!);
    }

    _searchController.addListener(_onSearchTextChanged);
    _voiceFocus.addListener(_onFocusChanged);
    _searchFocus.addListener(_onFocusChanged);
    _searchInputFocus.addListener(_onFocusChanged);
    _voiceController.addListener(_onVoiceControllerChanged);

    if (widget.startVoice) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _toggleVoiceSearch();
      });
    }

    if (widget.remoteSearch != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.remoteSearch!.attach(_applyRemoteSearch);
        _typingNode.requestFocus();
      });
    }

    if (PlatformDetection.isTV) {
      InlineBackInterceptor.push(_backToKeys);
      if (_offersTrending) unawaited(_loadTrending());
    }
    if (!PlatformDetection.isTV || PlatformDetection.isPc) {
      // Let keyboard/remote arrows leave the normal-layout search field.
      _searchInputFocus.onKeyEvent = _onSearchInputKey;
    }
    // Initial focus is granted by the RequestInitialFocus wrapper in build().
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute<dynamic>) {
      pageRouteLifecycleObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() {
    widget.remoteSearch?.close();
    _vm.pause();
  }

  @override
  void didPopNext() => _vm.resume();

  Future<void> _loadTrending() async {
    LabTimer.start('trending');
    final source = GetIt.instance<RowDataSource>();
    final serverId = GetIt.instance<MediaServerClient>().baseUrl;
    Future<List<AggregatedItem>> chart({required bool shows}) => source
        .loadTrending(serverId, shows: shows)
        .catchError((_) => const <AggregatedItem>[]);
    final (movies, shows) = await (
      chart(shows: false),
      chart(shows: true),
    ).wait;
    LabTimer.stop('trending', 'Search: trending');
    if (mounted) setState(() => _trending = (movies: movies, shows: shows));
  }

  /// Back from the results returns to where the search came from, the keys or
  /// the mic, and the next Back leaves.
  bool _backToKeys() {
    if (!_resultsFocus.hasFocus) return false;
    final spoken = _spokenQuery == _searchController.text;
    (spoken ? _voiceFocus : _typingNode).requestFocus();
    return true;
  }

  void _typeCharacter(String character) {
    final text = _searchController.text;
    if (character == ' ' && (text.isEmpty || text.endsWith(' '))) return;
    _setTypedText(text + character);
  }

  void _deleteCharacter() {
    final text = _searchController.text;
    if (text.isEmpty) return;
    _setTypedText(text.characters.skipLast(1).toString());
  }

  void _setTypedText(String text) {
    // Still typing, so an earlier search no longer takes focus to its results.
    _focusTabsAfterResults = false;
    _spokenQuery = null;
    _searchController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    if (_resultsScrollController.hasClients) _resultsScrollController.jumpTo(0);
  }

  /// Right from the keys: the tabs over the results, the first trending card,
  /// or Try again. Nothing to go to leaves focus where it is.
  void _focusResults() {
    if (_vm.state == SearchState.error) {
      _retryFocusNode.requestFocus();
    } else if (_tabCount > 0) {
      _tabsFocusNode.requestFocus();
    } else if (_showsTrending && _allRowIds.isNotEmpty) {
      _focusAllCard(0, 0);
    }
  }

  /// Left out of the results.
  bool _exitResultsLeft() {
    if (!PlatformDetection.isTV) return _tryFocusSidebar();
    if (PlatformDetection.isPc) {
      _tryFocusSidebar();
      return true;
    }
    _typingNode.requestFocus();
    return true;
  }

  void _focusAboveResults() {
    if (_tabCount > 0) {
      _tabsFocusNode.requestFocus();
    } else {
      _focusAboveBody();
    }
  }

  /// Up from the top of what's under the field: the top bar on a TV, and on a
  /// PC the recent searches or the field, which are right above it there.
  bool _focusAboveBody() {
    if (!PlatformDetection.isPc) return _tryFocusNavbar();
    (_recentSearches.isEmpty ? _searchInputFocus : _recentFocusNode)
        .requestFocus();
    return true;
  }

  bool get _showsTrending =>
      _offersTrending &&
      switch (_vm.state) {
        SearchState.idle => true,
        SearchState.loading => _vm.results.isEmpty && !_searched,
        _ => false,
      };

  void _onViewModelChanged() {
    _searched = switch (_vm.state) {
      SearchState.idle => false,
      SearchState.loading => _searched,
      _ => true,
    };
    final query = _searchController.text.trim();
    final tabKeys = _tabKeys;
    final keptTab = _selectedTab < _shownTabKeys.length
        ? tabKeys.indexOf(_shownTabKeys[_selectedTab])
        : -1;
    _shownTabKeys = tabKeys;
    if (_tabCount > 0 && query != _tabSelectionQuery) {
      _tabSelectionQuery = query;
      _selectedTab = _allTab;
    } else if (keptTab >= 0) {
      _selectedTab = keptTab;
    } else if (_selectedTab >= _tabCount) {
      _selectedTab = _allTab;
    }
    if (_focusTabsAfterResults && _vm.state == SearchState.error) {
      _focusTabsAfterResults = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _retryFocusNode.canRequestFocus) {
          _retryFocusNode.requestFocus();
        }
      });
    }
    if (_focusTabsAfterResults && _tabCount > 0) {
      _focusTabsAfterResults = false;
      _selectedTab = _allTab;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _tabsFocusNode.canRequestFocus) {
          _tabsFocusNode.requestFocus();
        }
      });
    }
    _maybeBumpGridVersion();
    _keepFocusedAllCardInView();
    if (mounted) setState(() {});
  }

  // A row that arrives late pushes the rows below it down, which can leave the
  // focused card off screen.
  void _keepFocusedAllCardInView() {
    final focused = FocusManager.instance.primaryFocus;
    if (focused == null || !_allRowNodes.containsValue(focused)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final cardContext = focused.context;
      if (!mounted || cardContext == null) return;
      unawaited(
        Scrollable.ensureVisible(
          cardContext,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ),
      );
    });
  }

  // Detect when the current grid tab's content changed (async results arriving)
  // and restore focus into the grid, mirroring library_browse_screen. The guard
  // keeps a debounced refresh from yanking focus off the search field while the
  // user is still typing.
  void _maybeBumpGridVersion() {
    final count = _currentTabItemCount();
    final firstId = _currentGridFirstId();
    if (count == _lastGridCount && firstId == _lastGridFirstId) return;
    _lastGridCount = count;
    _lastGridFirstId = firstId;
    gridContentVersion++;
    cleanupGridFocusNodes(count);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final primary = FocusManager.instance.primaryFocus;
      final inGrid =
          primary != null &&
          gridItemFocusNodes.values.any((n) => identical(n, primary));
      if (primary == null || inGrid) {
        restoreGridFocusIfNeeded();
      }
    });
  }

  Object? _currentGridFirstId() {
    if (_tabIsAll(_selectedTab)) return null;
    final gi = _groupIndex(_selectedTab);
    if (gi >= 0 && gi < _vm.results.length) {
      final items = _vm.results[gi].items;
      return items.isEmpty ? null : items.first.id;
    }
    return null;
  }

  void _onSearchTextChanged() {
    if (!_applyingRemoteSearch && _searchController.text != _lastSearchText) {
      widget.remoteSearch?.close();
    }
    _lastSearchText = _searchController.text;
    _vm.searchDebounced(_searchController.text);
    if (mounted) setState(() {});
  }

  // Suggestions take their turn behind the search itself.
  Future<List<String>> _fetchKeyboardSuggestions(String query) async {
    if (!await _vm.waitForExtras(query)) return const [];
    return _searchRepository.suggest(
      query,
      parentId: widget.scopedLibraryId,
      limit: 5,
    );
  }

  void _applyRemoteSearch(String text) {
    if (!mounted) return;
    _applyingRemoteSearch = true;
    try {
      // A native editor has its own snapshot. Dismiss it before applying phone
      // text so a later native completion can't replace the newer query.
      _searchTvFieldKey.currentState?.closeKeyboard(submit: false);
      _searchController.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    } finally {
      _applyingRemoteSearch = false;
    }
  }

  Future<void> _saveRecentSearch(String query) async {
    await _recentSearchesStore.add(query);
    if (!mounted) return;
    setState(() {
      _recentSearches = _recentSearchesStore.recent;
    });
  }

  /// What Down from the field reaches when there are no results: the newest
  /// recent search, or Try again.
  FocusNode? get _bodyFocusNode {
    if (_vm.state == SearchState.error) return _retryFocusNode;
    if (_showsRecentSearches) return _recentFocusNode;
    return null;
  }

  bool get _showsRecentSearches =>
      _vm.state == SearchState.idle && _recentSearches.isNotEmpty;

  /// Down from the field: the tabs when there are results, else the body.
  bool _focusBelowField() {
    if (PlatformDetection.isPc) {
      _recentSearches.isEmpty
          ? _focusResults()
          : _recentFocusNode.requestFocus();
      return true;
    }
    if (PlatformDetection.isTV) {
      _keysFocus.requestFocus();
      return true;
    }
    if (_vm.state != SearchState.error && _tabCount > 0) {
      _tabsFocusNode.requestFocus();
      return true;
    }
    final body = _bodyFocusNode;
    if (body == null || !body.canRequestFocus) return false;
    body.requestFocus();
    return true;
  }

  // The chip or button goes away once the search starts, so focus waits on
  // the field until the results take it.
  void _searchRecent(String query) {
    _typingNode.requestFocus();
    _onSearchSubmitted(query);
  }

  Future<void> _clearRecentSearches() async {
    _typingNode.requestFocus();
    await _recentSearchesStore.clear();
    if (!mounted) return;
    setState(() => _recentSearches = const []);
  }

  void _retrySearch() {
    _typingNode.requestFocus();
    _onSearchSubmitted(_searchController.text);
  }

  /// BK keeps a search once a result from it is opened, typed or not.
  void _rememberQuery() {
    final query = _searchController.text.trim();
    if (query.isNotEmpty) unawaited(_saveRecentSearch(query));
  }

  void _onSearchSubmitted(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;

    _searchController.text = trimmed;
    _searchController.selection = TextSelection.collapsed(
      offset: trimmed.length,
    );
    _vm.searchImmediate(trimmed);
    unawaited(_saveRecentSearch(trimmed));

    if (PlatformDetection.isTV) {
      _focusTabsAfterResults = true;
    }
  }

  void _onVoiceControllerChanged() {
    if (mounted) setState(() {});
  }

  void _onFocusChanged() {
    if (_searchFocus.hasFocus || _searchInputFocus.hasFocus) {
      _restoreNavbarToNormalPosition();
    }
    if (mounted) setState(() {});
  }

  void _restoreNavbarToNormalPosition() {
    if (!_resultsScrollController.hasClients ||
        _resultsScrollController.offset <= 0) {
      return;
    }
    _resultsScrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
    );
  }

  // The All tab comes first, then the group tabs.
  bool get _hasSmart => !_vm.smartResults.isEmpty;

  int get _tabCount {
    final hasContent = _vm.results.isNotEmpty || _hasSmart;
    return hasContent ? 1 + _vm.results.length : 0;
  }

  // Names the tabs in the order _buildResults labels them.
  List<String> get _tabKeys => _tabCount == 0
      ? const []
      : [
          'all',
          for (final group in _vm.results) group.itemTypes.first,
        ];

  static const _pcFieldHeight = 50.0;

  /// The All tab, which a new search lands on.
  static const _allTab = 0;

  bool _tabIsAll(int index) => index == _allTab;

  // The _vm.results index for a group tab, which follow the All tab.
  int _groupIndex(int tab) => tab - _allTab - 1;

  void _selectTab(int index) {
    if (index == _selectedTab) return;
    setState(() => _selectedTab = index);
    cleanupGridFocusNodes(_currentTabItemCount());
    _lastGridCount = -1;
    _lastGridFirstId = null;
    if (_resultsScrollController.hasClients) {
      _resultsScrollController.jumpTo(0);
    }
  }

  // Moves focus up/down between the search field and the tabs pill, falling
  // back to the navbar at the top edge.
  bool _moveVertical(int fromIndex, bool isUp) {
    if (_coordinator.moveVertical(fromIndex: fromIndex, isUp: isUp)) {
      return true;
    }
    if (isUp) {
      final focusNavbar = NavigationLayout.focusNavbarNotifier.value;
      if (focusNavbar != null) {
        focusNavbar();
        return true;
      }
    }
    return false;
  }

  void _focusFirstResult() {
    if (_tabIsAll(_selectedTab)) {
      _focusAllCard(0, 0);
    } else {
      _focusGridCell(0);
    }
  }

  void _ensureVisibleNode(FocusNode node) {
    final nodeContext = node.context;
    if (nodeContext == null) return;
    unawaited(
      Scrollable.ensureVisible(
        nodeContext,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        alignment: 0.2,
        alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
      ),
    );
  }

  void _focusGridCell(int index) {
    final node = getGridItemFocusNode(index);
    if (node.context != null) {
      node.requestFocus();
      _ensureVisibleNode(node);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = getGridItemFocusNode(index);
      if (target.canRequestFocus) {
        target.requestFocus();
        _ensureVisibleNode(target);
      }
    });
  }

  KeyEventResult _onGridKey({
    required int index,
    required int columns,
    required int count,
    required KeyEvent event,
  }) {
    if (!event.isActionable) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final column = index % columns;

    if (key.isLeftKey) {
      if (column == 0) {
        if (event is KeyDownEvent) {
          return _exitResultsLeft()
              ? KeyEventResult.handled
              : KeyEventResult.ignored;
        }
        return KeyEventResult.ignored;
      }
      _focusGridCell(index - 1);
      return KeyEventResult.handled;
    }
    if (key.isRightKey) {
      if (column == columns - 1 || index >= count - 1) {
        return KeyEventResult.handled;
      }
      _focusGridCell(index + 1);
      return KeyEventResult.handled;
    }
    if (key.isUpKey) {
      if (index < columns) {
        _tabsFocusNode.requestFocus();
        return KeyEventResult.handled;
      }
      _focusGridCell(index - columns);
      return KeyEventResult.handled;
    }
    if (key.isDownKey) {
      final target = index + columns;
      if (target >= count) return KeyEventResult.handled;
      _focusGridCell(target);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  bool _tryFocusSidebar() {
    if (_userPreferences.get(UserPreferences.navbarPosition) !=
        NavbarPosition.left) {
      return false;
    }
    final focusNavbar = NavigationLayout.focusNavbarNotifier.value;
    if (focusNavbar != null) {
      focusNavbar();
      return true;
    }
    return FocusScope.of(context).previousFocus();
  }

  bool _tryFocusNavbar() {
    final focusNavbar = NavigationLayout.focusNavbarNotifier.value;
    if (focusNavbar != null) {
      focusNavbar();
      return true;
    }
    return FocusScope.of(context).previousFocus();
  }

  void _applyVoiceSearchResult(String result, {required bool isFinal}) {
    final query = result.trim();
    // The words may have been looked up while they were still being said.
    final alreadyShown =
        isFinal &&
        _vm.state == SearchState.ready &&
        _vm.query == query &&
        _tabCount > 0;
    _searchController.text = query;
    _searchController.selection = TextSelection.collapsed(offset: query.length);
    _spokenQuery = query.isEmpty ? null : query;

    if (query.isEmpty) {
      _vm.searchDebounced('');
    } else if (isFinal && !alreadyShown) {
      _vm.searchImmediate(query);
    } else {
      _vm.searchDebounced(query);
    }

    if (!isFinal) return;

    if (query.isNotEmpty) {
      unawaited(_saveRecentSearch(query));
    }

    if (mounted) {
      if (!PlatformDetection.isTV || query.isEmpty) {
        _typingNode.requestFocus();
      } else if (alreadyShown) {
        _tabsFocusNode.requestFocus();
      } else {
        // The mic holds focus until the results are in to take it.
        _focusTabsAfterResults = true;
        _voiceFocus.requestFocus();
      }
      setState(() {});
    }
  }

  String _voiceLocaleCode(BuildContext context) {
    final appLocale = Localizations.localeOf(context);
    final deviceLocale = WidgetsBinding.instance.platformDispatcher.locale;
    // Recognizers pick their language pack by region, so a bare app language
    // like en borrows the device's region when the languages match.
    final locale =
        (appLocale.countryCode ?? '').isEmpty &&
            deviceLocale.languageCode == appLocale.languageCode
        ? deviceLocale
        : appLocale;
    final languageCode = locale.languageCode.trim();
    final countryCode = locale.countryCode?.trim();

    if (languageCode.isEmpty) {
      return 'en_US';
    }
    if (countryCode == null || countryCode.isEmpty) {
      return languageCode;
    }
    return '${languageCode}_$countryCode';
  }

  @override
  void dispose() {
    pageRouteLifecycleObserver.unsubscribe(this);
    InlineBackInterceptor.remove(_backToKeys);
    widget.remoteSearch?.close();
    _vm.removeListener(_onViewModelChanged);
    _searchController.removeListener(_onSearchTextChanged);
    _voiceFocus.removeListener(_onFocusChanged);
    _searchFocus.removeListener(_onFocusChanged);
    _searchInputFocus.removeListener(_onFocusChanged);
    _voiceController.removeListener(_onVoiceControllerChanged);
    _voiceController.dispose();
    _voiceFocus.dispose();
    _searchFocus.dispose();
    _keysFocus.dispose();
    _resultsFocus.dispose();
    _searchInputFocus.dispose();
    _resultsScrollController.dispose();
    _tabsFocusNode.dispose();
    _recentFocusNode.dispose();
    _clearRecentFocusNode.dispose();
    _retryFocusNode.dispose();
    for (final node in _allRowNodes.values) {
      node.dispose();
    }
    _allRowNodes.clear();
    disposeGridFocusNodes();
    _vm.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleVoiceSearch() async {
    final l10n = AppLocalizations.of(context);

    if (_voiceController.isListening) {
      await _voiceController.stopListening();
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();

    final startResult = await _voiceController.startListening(
      localeCode: _voiceLocaleCode(context),
      onText: (text, {required isFinal}) {
        _applyVoiceSearchResult(text, isFinal: isFinal);
      },
      onError: () => _showVoiceSearchError(_voiceErrorMessage(l10n)),
    );

    if (!mounted) return;

    switch (startResult) {
      case VoiceSearchStartResult.listeningStarted:
        return;
      case VoiceSearchStartResult.permissionDeniedPermanently:
        _showVoiceSearchError(
          _voiceErrorMessage(l10n),
          showSettingsAction: true,
        );
        return;
      case VoiceSearchStartResult.permissionDenied:
      case VoiceSearchStartResult.unavailable:
      case VoiceSearchStartResult.failed:
        _showVoiceSearchError(_voiceErrorMessage(l10n));
        return;
    }
  }

  String _voiceErrorMessage(AppLocalizations l10n) {
    final code = (_voiceController.lastErrorCode ?? '').toLowerCase();
    if (_voiceController.permissionPermanentlyDenied ||
        code.contains('permission_permanently_denied')) {
      return l10n.voiceSearchPermissionPermanentlyDenied;
    }
    if (_voiceController.permissionDenied ||
        code.contains('permission_denied')) {
      return l10n.voiceSearchPermissionRequired;
    }
    if (code.contains('error_no_match')) {
      return l10n.voiceSearchNoMatch;
    }
    if (code.contains('error_speech_timeout')) {
      return l10n.voiceSearchNoSpeechDetected;
    }
    if (code.contains('error_audio')) {
      return l10n.voiceSearchMicrophoneError;
    }
    if (code.contains('error_network')) {
      return l10n.voiceSearchNeedsInternet;
    }
    if (code.contains('error_busy') || code.contains('error_client')) {
      return l10n.voiceSearchServiceBusy;
    }
    if (code == 'speech_unavailable') {
      return l10n.speechRecognitionUnavailable;
    }
    return l10n.voiceSearchUnavailable;
  }

  /// Starting voice search takes focus from everything and only a result gives
  /// it back, so on TV a failed start or a recognizer error would leave the
  /// D-pad with nothing focused. Hands it back to the mic button unless
  /// something else took it or another screen covers this one.
  void _restoreFocusAfterVoiceFailure() {
    if (!mounted || !PlatformDetection.isTV) return;
    if (ModalRoute.of(context)?.isCurrent == false) return;
    final current = FocusManager.instance.primaryFocus;
    if (current != null && current is! FocusScopeNode) return;
    _voiceFocus.requestFocus();
  }

  void _showVoiceSearchError(
    String message, {
    bool showSettingsAction = false,
  }) async {
    if (!mounted) return;
    _restoreFocusAfterVoiceFailure();

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    final controller = messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        action: showSettingsAction
            ? SnackBarAction(
                label: AppLocalizations.of(context).settings,
                onPressed: () {
                  openAppSettings();
                },
              )
            : null,
      ),
    );

    // A screen reader can keep the snackbar from auto-dismissing, so close this
    // specific snackbar if it's still up after a delay rather than whatever is
    // current then.
    await controller.closed.timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        controller.close();
        return SnackBarClosedReason.hide;
      },
    );
  }

  KeyEventResult _onVoiceKey(FocusNode node, KeyEvent event) {
    if (!PlatformDetection.isTV) {
      if (isActivateKey(event)) {
        _toggleVoiceSearch();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    // Moving on from the mic, so late results don't pull focus back.
    if (event.logicalKey.isDirectional) _focusTabsAfterResults = false;
    if (event.logicalKey.isUpKey) {
      if (_userPreferences.get(UserPreferences.navbarPosition) ==
          NavbarPosition.top) {
        return _tryFocusNavbar()
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey.isDownKey) {
      return _focusBelowField()
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      (PlatformDetection.isPc ? _searchInputFocus : _searchFocus)
          .requestFocus();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      if (!PlatformDetection.isPc) _focusResults();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.select) {
      _toggleVoiceSearch();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _onSearchKey(FocusNode node, KeyEvent event) {
    if (!PlatformDetection.isTV) return KeyEventResult.ignored;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey.isUpKey) {
      if (_userPreferences.get(UserPreferences.navbarPosition) ==
          NavbarPosition.top) {
        return _tryFocusNavbar()
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey.isDownKey) {
      return _focusBelowField()
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      return _tryFocusSidebar()
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      if (VoiceSearchController.isSupported) {
        _voiceFocus.requestFocus();
      } else {
        _focusResults();
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.select) {
      if (!_searchFocus.hasFocus) _searchFocus.requestFocus();
      _searchTvFieldKey.currentState?.openKeyboard();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // Desktop key handling for the plain TextField, attached directly to
  // _searchInputFocus (the login-screen pattern) so it fires before the field
  // consumes the key. Only Up/Down leave the field; Left/Right stay caret moves.
  KeyEventResult _onSearchInputKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey.isDownKey) {
      return _focusBelowField()
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    if (event.logicalKey.isUpKey) {
      if (_userPreferences.get(UserPreferences.navbarPosition) ==
          NavbarPosition.top) {
        return _tryFocusNavbar()
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      }
      return KeyEventResult.ignored;
    }
    // Right with nothing left to pass over reaches the mic.
    if (PlatformDetection.isPc &&
        event is KeyDownEvent &&
        event.logicalKey.isRightKey &&
        VoiceSearchController.isSupported &&
        _searchController.selection.isCollapsed &&
        _searchController.selection.end >= _searchController.text.length) {
      _voiceFocus.requestFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  String? _imageUrl(AggregatedItem item, {int? maxWidth, int? maxHeight}) {
    final api = _vm.imageApiFor(item);
    final type = item.type;
    if (type == 'Episode' || type == 'Program' || type == 'Recording') {
      if (item.backdropImageTags.isNotEmpty) {
        return api.getBackdropImageUrl(
          item.id,
          maxWidth: maxWidth,
          tag: item.backdropImageTags.first,
        );
      }
      final parentId = item.parentBackdropItemId;
      final parentTags = item.parentBackdropImageTags;
      if (parentId != null && parentTags.isNotEmpty) {
        return api.getBackdropImageUrl(
          parentId,
          maxWidth: maxWidth,
          tag: parentTags.first,
        );
      }
    }
    if (item.primaryImageTag != null) {
      return api.getPrimaryImageUrl(
        item.id,
        maxWidth: maxWidth,
        maxHeight: maxHeight,
        tag: item.primaryImageTag,
      );
    }
    return null;
  }

  String? _subtitle(AggregatedItem item) {
    if (item.type == 'Audio') return item.albumArtist ?? item.album;
    return item.subtitle;
  }

  /// BK's mic: a round button beside the field and as tall as it, so voice is
  /// a plain choice rather than part of the keyboard.
  Widget _buildVoiceButton(double size) {
    final hasFocus = _voiceFocus.hasFocus;
    final isListening = _voiceController.isListening;
    final borders = ThemeRegistry.active.borders;

    return Focus(
      focusNode: _voiceFocus,
      onKeyEvent: _onVoiceKey,
      child: Semantics(
        button: true,
        label: 'Voice search',
        child: GestureDetector(
          onTap: _voiceController.isInitializing ? null : _toggleVoiceSearch,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isListening
                  ? const Color(0xFF8B1A1A)
                  : (hasFocus ? AppColorScheme.buttonFocused : null),
              border: AccentRing.all(
                color: hasFocus
                    ? AppColorScheme.accent
                    : borders.chipBorder.color,
                width: hasFocus
                    ? borders.focusBorder.width
                    : borders.chipBorder.width,
              ),
            ),
            child: Icon(
              Icons.mic,
              color: isListening
                  ? AppColorScheme.onAccent
                  : (hasFocus
                        ? AppColorScheme.onButtonFocused
                        : AppColorScheme.onSurface),
              size: 28,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVoiceActivation(Color idleColor) => PcPointed.wrap(
    _voiceFocus.hasFocus,
    (lit) => _voiceActivation(idleColor, lit),
  );

  Widget _voiceActivation(Color idleColor, bool hasFocus) {
    final isListening = _voiceController.isListening;
    final isInitializing = _voiceController.isInitializing;
    const size = 40.0;
    final backgroundColor = isListening
        ? const Color(0xFF8B1A1A)
        : (hasFocus ? AppColorScheme.buttonFocused : Colors.transparent);
    final iconColor = isListening
        ? AppColorScheme.onAccent
        : (hasFocus ? AppColorScheme.onButtonFocused : idleColor);

    Widget button = GestureDetector(
      onTap: isInitializing ? null : _toggleVoiceSearch,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: backgroundColor,
          shape: BoxShape.circle,
        ),
        child: Center(
          child: isInitializing
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: EmbxSpinner(
                    strokeWidth: 2,
                    color: iconColor,
                  ),
                )
              : Icon(
                  isListening || PlatformDetection.isPc
                      ? Icons.mic
                      : Icons.mic_none,
                  color: iconColor,
                  size: 24,
                ),
        ),
      ),
    );

    // Normal traversal, with activation from a connected remote too.
    return Focus(
      focusNode: _voiceFocus,
      onKeyEvent: _onVoiceKey,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (isListening && !MediaQuery.disableAnimationsOf(context))
            _ListeningPulse(size: size),
          button,
        ],
      ),
    );
  }

  String get _searchHint {
    final l10n = AppLocalizations.of(context);
    return (widget.scopedLibraryId ?? '').isEmpty
        ? l10n.searchEllipsis
        : l10n.searchThisLibrary;
  }

  @override
  Widget build(BuildContext context) {
    final isTV = PlatformDetection.isTV;
    if (!isTV) {
      // Vertical focus order: search field, then the tabs pill when results
      // exist. Results themselves are a 2D grid handled by their own key
      // handlers.
      _coordinator.entries = [
        RowFocusEntry.node(_typingNode),
        if (_tabCount > 0) RowFocusEntry.node(_tabsFocusNode),
      ];
    }

    final scaffold = Scaffold(
      backgroundColor: AppColorScheme.background,
      body: NavigationLayout(
        activeRoute: Destinations.search,
        showBackButton: !_usesPhoneLayout,
        pinTopToolbar: true,
        topShade: !PlatformDetection.isPc,
        child: SafeArea(
          bottom: !_usesPhoneLayout,
          child: PlatformDetection.isPc
              ? _buildPcLayout()
              : isTV
              ? _buildTvLayout()
              : _usesPhoneLayout
              ? _buildPhoneLayout()
              : _buildStackedLayout(),
        ),
      ),
    );

    // A TV with a mic lands on it, and so does listening from the start, which
    // keeps a phone's keyboard down.
    final landsOnMic =
        widget.startVoice ||
        (isTV &&
            !PlatformDetection.isPc &&
            widget.remoteSearch == null &&
            (widget.initialQuery ?? '').isEmpty &&
            VoiceSearchController.isSupported);
    return RequestInitialFocus(
      targetNode: landsOnMic ? _voiceFocus : _typingNode,
      child: scaffold,
    );
  }

  /// A TV's page: the field, its keys and the recent searches on the left, and
  /// the results beside them, so typing never covers what it finds.
  Widget _buildTvLayout() {
    final underTopBar =
        _userPreferences.get(UserPreferences.navbarPosition) ==
        NavbarPosition.top;
    final fieldHeight = tvPx(84);
    return Padding(
      padding: EdgeInsets.only(top: underTopBar ? tvPx(140) : tvPx(50)),
      child: Row(
        // The keys and the arrows between the halves keep their sides in a
        // right-to-left language.
        textDirection: TextDirection.ltr,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: tvPx(80)),
          SizedBox(
            width: tvPx(520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  spacing: tvPx(16),
                  children: [
                    Expanded(child: _buildTvField(fieldHeight)),
                    if (VoiceSearchController.isSupported)
                      _buildVoiceButton(fieldHeight),
                  ],
                ),
                SizedBox(height: tvPx(22)),
                SearchKeyGrid(
                  focusNode: _keysFocus,
                  onCharacter: _typeCharacter,
                  onDelete: _deleteCharacter,
                  onClear: () => _setTypedText(''),
                  onUp: (fromLastColumn) =>
                      fromLastColumn && VoiceSearchController.isSupported
                      ? _voiceFocus.requestFocus()
                      : _searchFocus.requestFocus(),
                  onDown: (fromClear) {
                    if (_recentSearches.isNotEmpty) {
                      (fromClear ? _clearRecentFocusNode : _recentFocusNode)
                          .requestFocus();
                    }
                  },
                  onLeft: _tryFocusSidebar,
                  onRight: _focusResults,
                ),
                if (_recentSearches.isNotEmpty) ...[
                  SizedBox(height: tvPx(28)),
                  Expanded(
                    child: SearchRecentWrap(
                      queries: _recentSearches
                          .take(recentSearchChipCount)
                          .toList(),
                      newestFocusNode: _recentFocusNode,
                      clearFocusNode: _clearRecentFocusNode,
                      onSelect: _searchRecent,
                      onClearAll: () => unawaited(_clearRecentSearches()),
                      onUp: _keysFocus.requestFocus,
                      onLeft: _tryFocusSidebar,
                      onRight: _focusResults,
                    ),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: tvPx(46)),
          Expanded(
            child: Focus(focusNode: _resultsFocus, child: _buildBody()),
          ),
        ],
      ),
    );
  }

  /// OK opens the viewer's full keyboard over the page, for the accents and
  /// alphabets the keys don't have.
  Widget _buildTvField(double height) {
    final borders = ThemeRegistry.active.borders;
    return Focus(
      focusNode: _searchFocus,
      onKeyEvent: _onSearchKey,
      child: CustomTVTextField(
        key: _searchTvFieldKey,
        controller: _searchController,
        isFocused: _searchFocus.hasFocus,
        inputPurpose: InputPurpose.search,
        suggestionsBuilder: _fetchKeyboardSuggestions,
        recentSuggestions: _recentSearches,
        keyboardStyle: _userPreferences.get(UserPreferences.keyboardStyle),
        hint: _searchHint,
        textStyle: TextStyle(
          color: AppColorScheme.onSurface,
          fontSize: tvPx(34),
        ),
        hintStyle: TextStyle(
          color: AppColorScheme.onSurface.withAlpha(128),
          fontSize: tvPx(34),
        ),
        filled: true,
        fillColor: AppColorScheme.surfaceVariant,
        height: height,
        borderRadius: tvPx(24),
        borderColor: borders.chipBorder.color,
        // The accent ring every focused control on TV has, not the theme's
        // plain white.
        focusedBorderColor: AppColorScheme.accent,
        borderWidth: borders.chipBorder.width,
        focusedBorderWidth: borders.focusBorder.width,
        contentPadding: EdgeInsets.symmetric(
          horizontal: tvPx(28),
          vertical: 4,
        ),
        popParentOnKeyboardClose: false,
        onFieldSubmitted: _onSearchSubmitted,
      ),
    );
  }

  /// Clear of the menu when it's at the side.
  double get _pcSide =>
      _userPreferences.get(UserPreferences.navbarPosition) ==
          NavbarPosition.left
      ? 88
      : pcPageSide;

  /// A PC's page: the field in the middle under the top bar, one line of
  /// recent searches, and what was found across the whole window.
  Widget _buildPcLayout() {
    final underTopBar =
        _userPreferences.get(UserPreferences.navbarPosition) ==
        NavbarPosition.top;
    return Padding(
      padding: EdgeInsets.only(top: underTopBar ? tvPx(140) : tvPx(50)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.only(left: _pcSide, right: pcPageSide),
            child: Column(
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: _buildPcField(),
                ),
                if (_recentSearches.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  SearchRecentLine(
                    queries: _recentSearches
                        .take(recentSearchChipCount)
                        .toList(),
                    newestFocusNode: _recentFocusNode,
                    clearFocusNode: _clearRecentFocusNode,
                    onSelect: _searchRecent,
                    onClearAll: () => unawaited(_clearRecentSearches()),
                    onUp: _searchInputFocus.requestFocus,
                    onDown: _focusResults,
                    onLeft: _tryFocusSidebar,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Focus(focusNode: _resultsFocus, child: _buildBody()),
          ),
        ],
      ),
    );
  }

  Widget _buildPcField() {
    final borders = ThemeRegistry.active.borders;
    final muted = AppColorScheme.onSurface.withValues(alpha: 0.7);
    OutlineInputBorder border(BorderSide side) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(_pcFieldHeight / 2),
      borderSide: side,
    );
    return SizedBox(
      height: _pcFieldHeight,
      child: TextField(
        controller: _searchController,
        focusNode: _searchInputFocus,
        textInputAction: TextInputAction.search,
        textAlignVertical: TextAlignVertical.center,
        onSubmitted: _onSearchSubmitted,
        onChanged: (_) {
          // Still typing, so an earlier search no longer takes focus to its
          // results.
          _focusTabsAfterResults = false;
        },
        cursorColor: AppColorScheme.accent,
        style: TextStyle(color: AppColorScheme.onSurface, fontSize: 18),
        decoration: InputDecoration(
          hintText: (widget.scopedLibraryId ?? '').isEmpty
              ? 'Search movies, shows and people'
              : _searchHint,
          hintStyle: TextStyle(
            color: AppColorScheme.onSurface.withAlpha(128),
            fontSize: 18,
          ),
          filled: true,
          fillColor: AppColorScheme.surfaceVariant,
          enabledBorder: border(borders.chipBorder),
          focusedBorder: border(
            borders.focusBorder.copyWith(color: AppColorScheme.accent),
          ),
          contentPadding: EdgeInsets.zero,
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 18, right: 8),
            child: Icon(Icons.search, size: 24, color: muted),
          ),
          prefixIconConstraints: const BoxConstraints(),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_searchController.text.isNotEmpty)
                IconButton(
                  icon: Icon(Icons.close, size: 22, color: muted),
                  tooltip: AppLocalizations.of(context).clear,
                  onPressed: () {
                    _setTypedText('');
                    _searchInputFocus.requestFocus();
                  },
                ),
              if (VoiceSearchController.isSupported)
                _buildVoiceActivation(AppColorScheme.onSurface),
              const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );
  }

  /// The bottom bar leads away from a phone's search, so it has no Back.
  bool get _usesPhoneLayout =>
      PlatformDetection.useMobileUi && NavigationLayout.usesBottomNavbar;

  Widget _buildPhoneLayout() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: TextSelectionTheme(
            data: TextSelectionThemeData(
              cursorColor: AppColorScheme.accent,
              selectionHandleColor: AppColorScheme.accent,
              selectionColor: AppColorScheme.accent.withValues(alpha: 0.35),
            ),
            child: _buildPlainField(),
          ),
        ),
      ),
      Expanded(child: _buildBody()),
    ],
  );

  Widget _buildStackedLayout() => Column(
    children: [
      const SizedBox(height: 80),
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _buildPlainField(),
          ),
        ),
      ),
      Expanded(child: _buildBody()),
    ],
  );

  Widget _buildPlainField() {
    final borders = ThemeRegistry.active.borders;
    final phone = _usesPhoneLayout;
    final iconColor = phone
        ? AppColorScheme.onSurface
        : _searchInputFocus.hasFocus
        ? AppColorScheme.accent
        : AppColorScheme.onSurface.withValues(alpha: 0.7);
    OutlineInputBorder searchBorder(BorderSide side) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(26),
      borderSide: side,
    );
    return TextField(
      controller: _searchController,
      focusNode: _searchInputFocus,
      autofocus: true,
      textInputAction: TextInputAction.search,
      onSubmitted: _onSearchSubmitted,
      style: TextStyle(color: AppColorScheme.onSurface, fontSize: 16),
      decoration: InputDecoration(
        hintText: _searchHint,
        hintStyle: TextStyle(color: AppColorScheme.onSurface.withAlpha(128)),
        filled: true,
        fillColor: AppColorScheme.surfaceVariant,
        enabledBorder: searchBorder(borders.chipBorder),
        focusedBorder: searchBorder(
          phone
              ? BorderSide(color: AppColorScheme.accent, width: 2)
              : borders.focusBorder,
        ),
        border: searchBorder(borders.chipBorder),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 16,
        ),
        prefixIcon: Icon(Icons.search, color: iconColor, size: 24),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 48,
          minHeight: 48,
        ),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_searchController.text.isNotEmpty)
              IconButton(
                icon: Icon(Icons.close, color: iconColor, size: 20),
                onPressed: _searchController.clear,
                visualDensity: VisualDensity.compact,
              ),
            if (VoiceSearchController.isSupported)
              _buildVoiceActivation(iconColor),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_showsTrending) return _buildTrending();
    switch (_vm.state) {
      case SearchState.idle:
        if (PlatformDetection.isTV || !_showsRecentSearches) {
          return const SizedBox.shrink();
        }
        return _buildFeedback(
          SearchRecentRow(
            queries: _recentSearches.take(recentSearchChipCount).toList(),
            newestFocusNode: _recentFocusNode,
            onSelect: _searchRecent,
            onClearAll: () => unawaited(_clearRecentSearches()),
            onUp: _typingNode.requestFocus,
          ),
        );
      case SearchState.loading:
        if (_vm.results.isEmpty) {
          return SkeletonLibraryGrid(
            aspectRatio: 2 / 3,
            itemCount: 18,
            cardWidth: PlatformDetection.isPc ? _cardWidth(2 / 3) : null,
            sidePadding: PlatformDetection.isPc ? _pcSide : null,
          );
        }
        return _buildResults();
      case SearchState.ready when _vm.results.isEmpty && !_hasSmart:
        return Center(
          child: Text(
            AppLocalizations.of(context).noResultsForQuery(_vm.query),
            style: TextStyle(
              color: AppColorScheme.onSurface.withAlpha(179),
              fontSize: 16,
            ),
          ),
        );
      case SearchState.ready:
        return _buildResults();
      case SearchState.error:
        return _buildFeedback(
          SearchFailedMessage(
            detail: describeError(_vm.error!, AppLocalizations.of(context)),
            retryFocusNode: _retryFocusNode,
            onRetry: _retrySearch,
            onUp: PlatformDetection.isTV
                ? _focusAboveBody
                : _typingNode.requestFocus,
            onLeft: PlatformDetection.isTV ? _exitResultsLeft : null,
          ),
        );
    }
  }

  /// Under the field and lined up with it.
  Widget _buildFeedback(Widget child) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 28.8, 16, 0),
        child: child,
      ),
    ),
  );

  int _currentTabItemCount() {
    if (_tabIsAll(_selectedTab)) return 0;
    final gi = _groupIndex(_selectedTab);
    if (gi >= 0 && gi < _vm.results.length) {
      return _vm.results[gi].items.length;
    }
    return 0;
  }

  Widget _buildResults() {
    final tabCount = _tabCount;
    if (tabCount == 0) return const SizedBox.shrink();
    if (_selectedTab >= tabCount) _selectedTab = tabCount - 1;

    final l10n = AppLocalizations.of(context);
    final totalCount =
        _vm.results.fold<int>(0, (s, g) => s + g.items.length) +
        _vm.smartResults.items.length;
    final isTV = PlatformDetection.isTV;
    final phone = _usesPhoneLayout;
    final separator = isTV || phone ? ' ' : ': ';
    final labels = <String>[
      '${l10n.all}$separator$totalCount',
      for (final group in _vm.results)
        '${_groupTitle(group, l10n)}$separator${group.items.length}',
    ];

    final isMobile = PlatformDetection.useMobileUi;
    final horizontalPadding = PlatformDetection.isPc
        ? _pcSide
        : isMobile || isTV
        ? 20.0
        : 48.0;
    // Index of the tabs pill in the coordinator's entries (field is 0).
    const tabsIndex = 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (phone)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: PhonePillRow(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final (i, label) in labels.indexed)
                  PhonePill(
                    label: label,
                    selected: i == _selectedTab,
                    onTap: () => _selectTab(i),
                  ),
              ],
            ),
          )
        else
          Padding(
            // The strip keeps 4 around its pills, so a PC's start with the row.
            padding: EdgeInsets.fromLTRB(
              PlatformDetection.isPc
                  ? horizontalPadding - 4
                  : horizontalPadding,
              isTV && !PlatformDetection.isPc ? 2 : 12,
              horizontalPadding,
              4,
            ),
            child: SlidingPillTabs(
              labels: labels,
              selectedIndex: _selectedTab,
              onChanged: _selectTab,
              focusNode: _tabsFocusNode,
              onExitLeft: _exitResultsLeft,
              onVerticalNavigation: (isUp) {
                if (isTV && isUp) return _focusAboveBody();
                if (_moveVertical(tabsIndex, isUp)) return true;
                if (!isUp) {
                  _focusFirstResult();
                  return true;
                }
                return false;
              },
            ),
          ),
        Expanded(
          // Close the keyboard on any drag of the results, even when they fit
          // and can't scroll. Trackpads drag too, so desktop is left alone.
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              final drag = switch (notification) {
                ScrollUpdateNotification n => n.dragDetails,
                OverscrollNotification n => n.dragDetails,
                _ => null,
              };
              if (drag != null && PlatformDetection.isMobile) {
                _searchInputFocus.unfocus();
              }
              return false;
            },
            child: _tabIsAll(_selectedTab)
                // A row brings its own inset, which is all a TV needs.
                ? _buildCardRows([
                    if (_hasSmart)
                      (
                        id: 'smart',
                        title: l10n.smartSearch,
                        items: _vm.smartResults.items,
                      ),
                    for (final group in _vm.results)
                      (
                        id: group.itemTypes.first,
                        title: _groupTitle(group, l10n),
                        items: group.items,
                      ),
                  ], isTV || phone ? 0 : horizontalPadding)
                : _buildGrid(phone ? 16 : horizontalPadding),
          ),
        ),
      ],
    );
  }

  /// Phones call shows what their tab does.
  String _groupTitle(SearchResultGroup group, AppLocalizations l10n) =>
      _usesPhoneLayout && group.itemTypes.first == 'Series'
      ? l10n.tvShows
      : localizeSearchGroupTitle(group.title, l10n);

  FocusNode _allCardNode(int row, int col) {
    final id = '${_allRowIds[row]}:$col';
    return _allRowNodes.putIfAbsent(
      id,
      () => FocusNode(debugLabel: 'search_all_$id'),
    );
  }

  GlobalKey _allRowKey(int row) =>
      _allRowKeys.putIfAbsent(_allRowIds[row], () => GlobalKey());

  void _focusAllCard(int row, int col, {bool changedRow = true}) {
    if (row >= _allRowIds.length) return;
    final node = _allCardNode(row, col);
    final rowKey = _allRowKey(row);
    if (node.context != null) {
      node.requestFocus();
      _ensureAllCardVisible(rowKey, node, changedRow: changedRow);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (node.canRequestFocus) {
        node.requestFocus();
        _ensureAllCardVisible(rowKey, node, changedRow: changedRow);
      }
    });
  }

  // Bring the focused card into view horizontally within its row. Only nudge the
  // outer list vertically when the row actually changed. Scrolling vertically on
  // every left/right press is what makes the page bounce up and down.
  void _ensureAllCardVisible(
    GlobalKey rowKey,
    FocusNode node, {
    required bool changedRow,
  }) {
    final cardContext = node.context;
    if (cardContext != null) {
      _revealInNearestScrollable(cardContext, alignment: 0.5);
    }
    if (!changedRow) return;
    final rowContext = rowKey.currentContext;
    if (rowContext != null) {
      unawaited(
        Scrollable.ensureVisible(
          rowContext,
          alignment: 0.05,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        ),
      );
    }
  }

  // Reveal a widget inside its nearest scrollable only, leaving any enclosing
  // scrollable on the other axis alone. Scrollable.ensureVisible walks up every
  // ancestor viewport, so on the horizontal row it would also tug the vertical
  // list.
  void _revealInNearestScrollable(
    BuildContext context, {
    required double alignment,
  }) {
    final scrollable = Scrollable.maybeOf(context);
    final renderObject = context.findRenderObject();
    if (scrollable == null || renderObject == null) return;
    final position = scrollable.position;
    final target = RenderAbstractViewport.of(renderObject)
        .getOffsetToReveal(renderObject, alignment)
        .offset
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    unawaited(
      position.animateTo(
        target,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      ),
    );
  }

  KeyEventResult _onAllCardKey(
    int row,
    int col,
    List<int> rowLens,
    KeyEvent event,
  ) {
    if (!event.isActionable) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key.isLeftKey) {
      if (col == 0) {
        if (event is KeyDownEvent) {
          return _exitResultsLeft()
              ? KeyEventResult.handled
              : KeyEventResult.ignored;
        }
        return KeyEventResult.ignored;
      }
      _focusAllCard(row, col - 1, changedRow: false);
      return KeyEventResult.handled;
    }
    if (key.isRightKey) {
      if (col < rowLens[row] - 1) {
        _focusAllCard(row, col + 1, changedRow: false);
      }
      return KeyEventResult.handled;
    }
    if (key.isUpKey) {
      if (row == 0) {
        _focusAboveResults();
      } else {
        _focusAllCard(row - 1, col.clamp(0, rowLens[row - 1] - 1));
      }
      return KeyEventResult.handled;
    }
    if (key.isDownKey) {
      if (row < rowLens.length - 1) {
        _focusAllCard(row + 1, col.clamp(0, rowLens[row + 1] - 1));
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// This week's charts, as far as the library has them, with grey cards until
  /// they are in.
  Widget _buildTrending() {
    final l10n = AppLocalizations.of(context);
    final trending = _trending;
    if (trending == null) {
      _allRowIds = const [];
      return SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          children: [
            for (final title in [
              l10n.searchTrendingMovies,
              l10n.searchTrendingShows,
            ])
              LibraryRow(
                title: title,
                rowHeight: _cardRowHeight(const [2 / 3]),
                side: PlatformDetection.isPc ? _pcSide : null,
                isLoading: true,
                children: const [],
              ),
          ],
        ),
      );
    }
    return _buildCardRows([
      if (trending.movies.isNotEmpty)
        (
          id: 'trendingMovies',
          title: l10n.searchTrendingMovies,
          items: trending.movies,
        ),
      if (trending.shows.isNotEmpty)
        (
          id: 'trendingShows',
          title: l10n.searchTrendingShows,
          items: trending.shows,
        ),
    ], 0);
  }

  double _cardWidth(double aspectRatio) => PlatformDetection.isPc
      ? (aspectRatio > 1 ? 240 : 150)
      : switch (aspectRatio == 2 / 3) {
          true => _usesPhoneLayout ? 124 : 108,
          false => _usesPhoneLayout ? 190 : 150,
        };

  /// Tall enough for the tallest of [aspectRatios] and the lines under it.
  double _cardRowHeight(Iterable<double> aspectRatios) =>
      aspectRatios
          .map((ar) => _cardWidth(ar) / ar)
          .reduce((a, b) => a > b ? a : b) +
      56;

  Widget _buildCardRows(List<_CardRow> rows, double horizontalPadding) {
    final prefs = _userPreferences;
    final focusColor = Color(prefs.get(UserPreferences.focusColor).colorValue);
    final cardFocusExpansion = prefs.get(UserPreferences.cardFocusExpansion);
    _allRowIds = [for (final row in rows) row.id];
    final rowLens = [for (final row in rows) row.items.length];

    return BottomNavPadded(
      fallback: 32,
      builder: (context, bottom) => PcScrollbar.wrap(
        context,
        controller: _resultsScrollController,
        top: 0,
        page: ListView(
        controller: _resultsScrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(horizontalPadding, 8, 0, bottom),
        children: [
          for (final (r, row) in rows.indexed)
            LibraryRow(
              key: _allRowKey(r),
              title: row.title,
              side: PlatformDetection.isPc ? _pcSide : null,
              rowHeight: _cardRowHeight([
                for (final item in row.items)
                  MediaCard.aspectRatioForType(item.type),
              ]),
              children: [
                for (final (c, item) in row.items.indexed)
                  _resultItemCard(
                    item: item,
                    width: _cardWidth(MediaCard.aspectRatioForType(item.type)),
                    ar: MediaCard.aspectRatioForType(item.type),
                    focusColor: focusColor,
                    cardFocusExpansion: cardFocusExpansion,
                    focusNode: _allCardNode(r, c),
                    onNavKey: (node, event) =>
                        _onAllCardKey(r, c, rowLens, event),
                  ),
              ],
            ),
        ],
      )),
    );
  }

  // Shared card body for a library result, used by both the grid and the
  // All-tab rows; only the width, focus node, and directional handler differ.
  Widget _resultItemCard({
    required AggregatedItem item,
    required double width,
    required double ar,
    required Color focusColor,
    required bool cardFocusExpansion,
    required FocusNode? focusNode,
    required KeyEventResult Function(FocusNode, KeyEvent)? onNavKey,
  }) {
    // The same stepped width library browse asks for at this card size, so a
    // poster seen there is the file already on disk here.
    final requestWidth = artworkRequestWidth(
      width,
      MediaQuery.devicePixelRatioOf(context),
      ArtworkShape.forAspectRatio(ar),
    );
    // A result several servers hold shows how many instead of one's name.
    final serverName = serverCountOf(item) > 1 ? null : _vm.serverNameFor(item);
    // A person's round portrait would clip the badge, so their server goes on
    // the line under the name instead.
    final serverOnSubtitle = serverName != null && item.type == 'Person';
    return MediaCard(
      // A person has no file to read labels from.
      posterBadgeItemId: item.type == 'Person' ? null : item.id,
      title: item.name,
      subtitle: serverOnSubtitle ? serverName : _subtitle(item),
      imageUrl: _imageUrl(item, maxWidth: requestWidth),
      imageOverlays: [
        ...mergedServerCountOverlays(context, item),
        if (serverName != null && !serverOnSubtitle)
          Positioned(
            left: 6,
            right: 6,
            bottom: showsProgressBar(item.playedPercentage) ? 16 : 6,
            child: Align(
              alignment: Alignment.bottomLeft,
              child: _ServerBadge(name: serverName),
            ),
          ),
      ],
      width: width,
      aspectRatio: ar,
      isFavorite: item.isFavorite,
      isPlayed: item.isPlayed,
      item: item,
      unplayedCount: item.unplayedItemCount,
      playedPercentage: item.playedPercentage,
      itemType: item.type,
      focusColor: focusColor,
      cardFocusExpansion: cardFocusExpansion,
      focusNode: focusNode,
      onKeyEvent: onNavKey == null
          ? null
          : (node, event) {
              if (event.isActionable && isPlayKey(event.logicalKey)) {
                if (event is KeyDownEvent) {
                  _rememberQuery();
                  openPickedCopy(
                    context,
                    item,
                    (copy) => context.push(
                      Destinations.item(
                        copy.id,
                        serverId: copy.serverId,
                        autoPlay: true,
                      ),
                    ),
                  );
                }
                return KeyEventResult.handled;
              }
              return onNavKey(node, event);
            },
      onTap: () {
        _rememberQuery();
        openPickedCopy(
          context,
          item,
          (copy) => context.push(
            Destinations.itemOrPhoto(
              copy.id,
              serverId: copy.serverId,
              type: copy.type,
              channelId: copy.channelId,
            ),
            extra: copy,
          ),
        );
      },
      onLongPress: () => showContextMenu(
        context,
        item,
        onChanged: () {
          if (mounted) setState(() {});
        },
      ),
    );
  }

  Widget _buildGrid(double horizontalPadding) {
    final prefs = _userPreferences;
    final focusColor = Color(prefs.get(UserPreferences.focusColor).colorValue);
    final cardFocusExpansion = prefs.get(UserPreferences.cardFocusExpansion);
    final count = _currentTabItemCount();
    if (count == 0) return const SizedBox.shrink();

    final imageAspect = MediaCard.aspectRatioForType(
      _vm.results[_groupIndex(_selectedTab)].items.first.type,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final spacing = PlatformDetection.isPc ? 20.0 : 12.0;
        final targetWidth = PlatformDetection.isPc
            ? _cardWidth(imageAspect)
            : (imageAspect == 2 / 3)
            ? 108.0
            : 150.0;
        final available = constraints.maxWidth - horizontalPadding * 2;
        final columns = ((available + spacing) / (targetWidth + spacing))
            .floor()
            .clamp(3, 20);
        final cellWidth = (available - (columns - 1) * spacing) / columns;
        final imageHeight = cellWidth / imageAspect;
        final childAspectRatio = cellWidth / (imageHeight + 48);

        final grid = GridView.builder(
          controller: _resultsScrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            // A PC's cards are tall enough for the top line to lose its ring.
            PlatformDetection.isPc
                ? MediaCard.focusHeadroom(
                        imageHeight,
                        expansion: cardFocusExpansion,
                      ) +
                      MediaCard.focusRingOutset
                : 12,
            horizontalPadding,
            _usesPhoneLayout ? bottomNavContentPadding(context, 32) : 32,
          ),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            childAspectRatio: childAspectRatio,
          ),
          itemCount: count,
          itemBuilder: (context, index) => _buildItemCell(
            index,
            columns,
            count,
            cellWidth,
            focusColor,
            cardFocusExpansion,
          ),
        );
        return PcScrollbar.wrap(
          context,
          controller: _resultsScrollController,
          top: 0,
          page: grid,
        );
      },
    );
  }

  Widget _buildItemCell(
    int index,
    int columns,
    int count,
    double cellWidth,
    Color focusColor,
    bool cardFocusExpansion,
  ) {
    final item = _vm.results[_groupIndex(_selectedTab)].items[index];
    final ar = MediaCard.aspectRatioForType(item.type);
    return _resultItemCard(
      item: item,
      width: cellWidth,
      ar: ar,
      focusColor: focusColor,
      cardFocusExpansion: cardFocusExpansion,
      focusNode: getGridItemFocusNode(index),
      onNavKey: (node, event) => _onGridKey(
        index: index,
        columns: columns,
        count: count,
        event: event,
      ),
    );
  }
}

class _ServerBadge extends StatelessWidget {
  const _ServerBadge({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    context.dependOnInheritedWidgetOfExactType<AppThemeScope>();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColorScheme.scrim.withValues(alpha: 0.75),
        borderRadius: AppRadius.circular(4),
        boxShadow: kMediaBadgeShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColorScheme.onBadge,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// A red ring that keeps growing out of the mic while it listens.
class _ListeningPulse extends StatefulWidget {
  const _ListeningPulse({required this.size});

  final double size;

  @override
  State<_ListeningPulse> createState() => _ListeningPulseState();
}

class _ListeningPulseState extends State<_ListeningPulse>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, _) {
        final t = _controller.value;
        // Scaling at paint time keeps the mic's layout size fixed, so the
        // ring doesn't push the search field around as it grows.
        return Transform.scale(
          scale: 1 + 0.6 * t,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.red.withValues(alpha: 0.5 * (1 - t)),
            ),
          ),
        );
      },
    );
  }
}
