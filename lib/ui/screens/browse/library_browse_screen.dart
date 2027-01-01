import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import '../../widgets/focus/card_play_key.dart';
import '../../widgets/embx_spinner.dart';
import '../../widgets/offline_aware_image.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:embx_design/embx_design.dart';
import 'package:playback_core/playback_core.dart';

import '../../../data/models/aggregated_item.dart';
import '../../../data/utils/alphabet_bucket.dart';
import '../../../data/repositories/mdblist_repository.dart';
import '../../../data/repositories/multi_server_repository.dart';
import '../../../data/services/background_service.dart';
import '../../../data/services/media_server_client_factory.dart';
import '../../../data/utils/merged_copies.dart';
import '../../../data/viewmodels/library_browse_view_model.dart';
import '../../../preference/bottom_nav_tabs.dart';
import '../../../preference/library_page_layout.dart';
import '../../../preference/preference_constants.dart';
import '../../../preference/user_preferences.dart';
import '../../../ui/mixins/focus_state_mixin.dart';
import '../../../util/accent_folding.dart';
import '../../../util/embx_build.dart';
import '../../../util/last_step.dart';
import '../../../util/original_title.dart';
import '../../../util/artwork_request_size.dart';
import '../home/home_row_prefetch.dart';
import '../../../util/focus/dpad_keys.dart';
import '../../../util/focus/grid_focus_node_mixin.dart';
import '../../../util/focus/grid_section_target.dart';
import '../../../util/focus/input_mode_tracker.dart';
import '../../../util/platform_detection.dart';
import '../../../util/tv_ui_scale.dart';
import '../../../util/wheel_scroll_controller.dart';
import '../../navigation/destinations.dart';
import '../../navigation/route_lifecycle_observer.dart';
import '../../widgets/alphabet_scrub_rail.dart';
import '../../widgets/bottom_nav/bottom_nav_destinations.dart';
import '../../widgets/bottom_nav/bottom_navbar.dart';
import '../../widgets/fullscreen_backdrop_switcher.dart';
import '../../widgets/focus/context_menu_sheet.dart';
import '../../widgets/focus/focusable_toolbar_button.dart';
import '../../widgets/focus/request_initial_focus.dart';
import '../../widgets/media_card.dart';
import '../../widgets/navigation_layout.dart';
import '../../widgets/merged_copy_picker.dart';
import '../../widgets/overlay_sheet.dart';
import '../../widgets/pc_row_arrows.dart';
import '../../widgets/pc_scrollbar.dart';
import '../../widgets/quick_return_wrapper.dart';
import '../../widgets/rating_display.dart';
import '../detail/item_detail_screen.dart';
import '../detail/phone/phone_detail_parts.dart';
import '../detail/playlist_sort_filter_bar.dart';
import 'favorites_screen.dart';
import 'library_bk_panels.dart';
import 'phone/phone_library_header.dart';
import 'library_header_styles.dart';
import 'library_letter_rail.dart';
import '../../widgets/local_search_field.dart';
import '../../widgets/sliding_pill_tabs.dart';
import '../../widgets/skeleton/skeleton_library_grid.dart';
import '../../widgets/slow_connection.dart';
import '../../widgets/top_toolbar.dart';
import '../../../l10n/app_localizations.dart';
import '../../util/error_message.dart';

Color get _navyBackground => AppColorScheme.background;
Color get _jellyfinBlue => AppColorScheme.accent;
double get _horizontalPadding => pageSide(libraryPageInset);
const _kCompactBreakpoint = 600.0;

const _kLoadMoreExtent = 400.0;

/// How many grid lines from the end the next page is asked for, as in BK, so
/// holding a direction doesn't catch up with it.
const _kLoadMoreLines = 8;

/// Grouped rows run tighter than the flat grid so a row of posters and its
/// category heading both fit.
const _kGroupedRowCardScale = 0.88;

/// Slack above and below a grouped row's cards so the focus ring isn't clipped.
const _kGroupedRowFocusPadding = 36.0;

/// Doubles as the stride the row uses to pin a focused card to the left edge.
const _kGroupedRowCardGap = 12.0;

/// The horizontal grid only takes another row once there is most of one to
/// spare, so a sliver of leftover height doesn't squash every card.
const _kHorizontalRowRoundUpThreshold = 1.7;

/// Stops a very tall window shrinking cards into unreadable thumbnails.
const _kMaxHorizontalRows = 8;

const _kChevronScrollStep = 480.0;

/// Row height of the songs list, which the letter jump multiplies out because
/// that list has no grid geometry to read.

/// One line of the grid, across whichever axis it scrolls.
typedef GridGeometry = ({
  int perLine,
  double lineExtent,
  double lineSpacing,
  double leadingPad,
});

/// Leading edge of the line holding [index], in the scroll view's own
/// coordinates.
double gridLineStart(GridGeometry geometry, int index) =>
    geometry.leadingPad +
    (index ~/ geometry.perLine) *
        (geometry.lineExtent + geometry.lineSpacing);

bool _isCompact(BuildContext context) =>
    !PlatformDetection.isTV &&
    (PlatformDetection.useMobileUi ||
        MediaQuery.sizeOf(context).width < _kCompactBreakpoint);

double _desktopUiScaleFactor() {
  return GetIt.instance<UserPreferences>()
      .get(UserPreferences.desktopUiScale)
      .scaleFactor;
}

/// Shared by the Sort & Filter dialog and the labeled header controls.
String _librarySortLabel(
  LibraryBrowseViewModel vm,
  LibrarySortBy option,
  AppLocalizations l10n,
) {
  if (option == LibrarySortBy.runtime &&
      vm.isMusicBrowse) {
    return l10n.librarySortLength;
  }
  return librarySortLabel(option, l10n);
}

String _playedStatusLabel(
  LibraryBrowseViewModel vm,
  PlayedStatusFilter status,
  AppLocalizations l10n,
) => switch (status) {
  PlayedStatusFilter.all => l10n.all,
  PlayedStatusFilter.watched => vm.isBookLibrary
      ? l10n.readStatus
      : l10n.watched,
  PlayedStatusFilter.unwatched => vm.isBookLibrary
      ? l10n.unread
      : l10n.unwatched,
  PlayedStatusFilter.inProgress => l10n.filterInProgress,
};

String _posterSizeLabel(PosterSize size, AppLocalizations l10n) =>
    switch (size) {
      PosterSize.small => l10n.small,
      PosterSize.medium => 'Compact',
      PosterSize.large => 'Standard',
      PosterSize.extraLarge => l10n.large,
      PosterSize.grandparents => l10n.extraLarge,
    };

class LibraryBrowseScreen extends StatefulWidget {
  final String libraryId;
  final String? serverId;
  final String? genreId;
  final String? genreName;
  final String? studioName;
  final List<String>? includeItemTypes;
  final bool favoritesOnly;

  /// The Favorites page: a [FavoritesTab] row over the grid, each tab its own
  /// browse in place of [includeItemTypes].
  final bool favoriteTabs;

  /// Set by the settings live preview, which draws the library in this style
  /// with its first card held in focus and leaves the app's backdrop alone.
  final LibraryStyle? previewStyle;

  /// Opens the library's other page, for one that has a Recommended page.
  final ValueChanged<LibraryPageView>? onOpenPage;

  /// The name of the collection [libraryId] is, when the caller already read
  /// it, which saves asking the server what this is before the first page.
  final String? collectionName;

  const LibraryBrowseScreen({
    super.key,
    required this.libraryId,
    this.serverId,
    this.genreId,
    this.genreName,
    this.studioName,
    this.includeItemTypes,
    this.favoritesOnly = false,
    this.favoriteTabs = false,
    this.previewStyle,
    this.onOpenPage,
    this.collectionName,
  });

  @override
  State<LibraryBrowseScreen> createState() => _LibraryBrowseScreenState();
}

class _LibraryBrowseScreenState extends State<LibraryBrowseScreen>
    with GridFocusNodeMixin<LibraryBrowseScreen>, RouteAware {
  late LibraryBrowseViewModel _vm;
  FavoritesTab _tab = FavoritesTab.movies;
  final _tabViewModels = <FavoritesTab, LibraryBrowseViewModel>{};
  final _tabsFocusNode = FocusNode(debugLabel: 'favorites_tabs');
  final _scrollController = WheelScrollController();
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  final _homeButtonFocusNode = FocusNode(debugLabel: 'library_home_button');
  final _sortFocusNode = FocusNode(debugLabel: 'library_sort_button');
  final _bkFirstPillFocus = FocusNode(debugLabel: 'library_bk_first_pill');
  final _letterRailFocus = FocusNode(debugLabel: 'library_letter_rail');
  final _emptyClearFocus = FocusNode(debugLabel: 'library_empty_clear');
  final _retryFocus = FocusNode(debugLabel: 'library_retry');
  final _dockedPanelScope = FocusScopeNode(debugLabel: 'library_docked_panel');
  Timer? _backdropDebounce;
  bool? _hasSubtitlesCache;
  final _prefs = GetIt.instance<UserPreferences>();
  final _backgroundService = GetIt.instance<BackgroundService>();
  StreamSubscription<String?>? _backgroundSub;
  String? _backdropUrl;
  final Set<String> _localProgressItemIds = const {};

  @override
  void initState() {
    super.initState();
    _vm = widget.favoriteTabs
        ? _tabViewModel(_tab)
        : _createViewModel(widget.includeItemTypes);
    _vm.addListener(_onChanged);
    if (!widget.favoriteTabs) _vm.load();
    _scrollController.addListener(_onScroll);
    // BK's page is black, so a new backdrop has nothing to redraw there.
    if (widget.previewStyle == null && !_usesBkTvLayout) {
      _backgroundSub = _backgroundService.backgroundStream.listen((url) {
        if (mounted) setState(() => _backdropUrl = url);
      });
      _backdropUrl = _backgroundService.currentUrl;
    }
    _prefs.addListener(_onChanged);
    if (_usesBkTvLayoutFor(widget)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _claimBelowTopBar());
    }
  }

  LibraryBrowseViewModel _createViewModel(List<String>? includeItemTypes) {
    final mergedType = mergedLibraryType(widget.libraryId);
    return LibraryBrowseViewModel(
      libraryId: widget.libraryId,
      client: GetIt.instance<MediaServerClientFactory>()
          .clientForServerOrActive(widget.serverId),
      prefs: _prefs,
      mdbListRepository: GetIt.instance<MdbListRepository>(),
      genreId: widget.genreId,
      studioName: widget.studioName,
      overrideName: widget.genreName ?? widget.studioName,
      includeItemTypes: includeItemTypes,
      favoritesOnly: widget.favoritesOnly,
      collectionName: widget.collectionName,
      loadMergedLibrary: mergedType == null
          ? null
          : () => GetIt.instance<MultiServerRepository>().mergedLibrary(
              mergedType,
            ),
    );
  }

  /// A favorites tab loads the first time it's opened and is kept after that.
  LibraryBrowseViewModel _tabViewModel(FavoritesTab tab) =>
      _tabViewModels.putIfAbsent(
        tab,
        () => _createViewModel(tab.itemTypes)..load(),
      );

  void _selectTab(int index) {
    final tab = FavoritesTab.values[index];
    if (tab == _tab) return;
    _vm.removeListener(_onChanged);
    _backdropDebounce?.cancel();
    // A letter jump still loading belongs to the tab being left.
    _letterJumpGeneration++;
    _isJumpingToLetter = false;
    _tab = tab;
    _vm = _tabViewModel(tab)
      ..syncPosterSize()
      ..addListener(_onChanged);
    unawaited(_vm.syncUserDataIfStale());
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    lastFocusedGridIndex = null;
    _lastGridItemsLength = -1;
    _lastState = _vm.state;
    _onChanged();
  }

  /// What Down from the top bar lands on: the tabs where there are some.
  FocusNode get _topFocusNode =>
      widget.favoriteTabs ? _tabsFocusNode : _bkFirstPillFocus;

  /// Down from the top bar lands on the first pill, as BK's does, rather than
  /// on whatever poster sits under the tab. The bar asks the page for that
  /// node through the notifier detail pages use for their Play button.
  void _claimBelowTopBar() {
    if (!mounted || !_usesBkTvLayout) return;
    NavigationLayout.focusDetailsPlayButtonNotifier.value = _topFocusNode;
  }

  ModalRoute<dynamic>? _observedRoute;

  final _allLetterFocusNode = FocusNode(debugLabel: 'alpha_all_letter');
  final _gridAreaFocusNode = FocusNode(
    debugLabel: 'library_grid_area',
    canRequestFocus: false,
    skipTraversal: true,
  );

  /// The node keeps its context after the bar goes away, for instance when a
  /// sort without letters replaces the one it opened with, so only a mounted
  /// one is on screen.
  bool get _alphabetBarShown => _allLetterFocusNode.context?.mounted ?? false;

  @override
  void didPopNext() {
    super.didPopNext();
    unawaited(_vm.syncUserDataIfStale());
    _claimBelowTopBar();
  }

  @override
  void dispose() {
    if (_observedRoute != null) {
      routeLifecycleObserver.unsubscribe(this);
      _observedRoute = null;
    }
    _searchController.dispose();
    _searchFocusNode.dispose();
    _homeButtonFocusNode.dispose();
    _sortFocusNode.dispose();
    if (identical(
      NavigationLayout.focusDetailsPlayButtonNotifier.value,
      _topFocusNode,
    )) {
      NavigationLayout.focusDetailsPlayButtonNotifier.value = null;
    }
    _bkFirstPillFocus.dispose();
    _letterRailFocus.dispose();
    _emptyClearFocus.dispose();
    _retryFocus.dispose();
    _tabsFocusNode.dispose();
    _dockedPanelScope.dispose();
    _allLetterFocusNode.dispose();
    _gridAreaFocusNode.dispose();
    _backdropDebounce?.cancel();
    _backgroundSub?.cancel();
    _scrollController.dispose();
    _vm.removeListener(_onChanged);
    _prefs.removeListener(_onChanged);
    if (widget.favoriteTabs) {
      for (final vm in _tabViewModels.values) {
        vm.dispose();
      }
    } else {
      _vm.dispose();
    }
    disposeGridFocusNodes();
    super.dispose();
  }

  int _lastGridItemsLength = -1;
  Object? _lastGridFirstItemId;

  void _maybeBumpGridVersion() {
    final length = _vm.items.length;
    final firstId = length == 0 ? null : _vm.items.first.id;
    if (length != _lastGridItemsLength || firstId != _lastGridFirstItemId) {
      _lastGridItemsLength = length;
      _lastGridFirstItemId = firstId;
      // A reload can land on the count the fill stopped at, which would read
      // as a page that added nothing.
      _lastFillItemCount = -1;
      gridContentVersion++;
      cleanupGridFocusNodes(length);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _restoreGridFocusIfLost();
      });
    }
  }

  LibraryBrowseState? _lastState;

  void _onChanged() {
    // A new sort or filter starts over at the top. The grid stayed up through
    // the reload, so its scroll and remembered card belong to the old list.
    if (_lastState == LibraryBrowseState.loading &&
        _vm.state == LibraryBrowseState.ready) {
      if (_vm.openedOnFirstScreen) {
        _followFocusedCard();
      } else {
        if (_scrollController.hasClients) _scrollController.jumpTo(0);
        if (lastFocusedGridIndex != null) lastFocusedGridIndex = 0;
      }
      // A new list that starts like the old one still needs the grid's focus
      // nodes and fill count reset.
      _lastGridItemsLength = -1;
      _focusClearIfNothingLeft();
    }
    if (_lastState == LibraryBrowseState.loading &&
        _vm.state == LibraryBrowseState.error) {
      _focusRetryAfterFailure();
    }
    _lastState = _vm.state;
    _hasSubtitlesCache = null;
    if (widget.previewStyle != null &&
        _vm.focusedItem == null &&
        _vm.items.isNotEmpty) {
      final first = _vm.items.first;
      _backdropUrl = _backgroundService.backdropUrlsFor(first).firstOrNull;
      _vm.setFocusedItem(first);
    }
    if (mounted) setState(() {});
    _maybeBumpGridVersion();
  }

  String? _lastFocusedItemId;

  /// A title added since can move the others along, so the remembered card is
  /// the one with the same title rather than the same place.
  void _followFocusedCard() {
    final index = _vm.items.indexWhere((item) => item.id == _lastFocusedItemId);
    if (index >= 0 && gridItemFocusNodes[index]?.context != null) {
      lastFocusedGridIndex = index;
    }
  }

  /// Filters that leave nothing put focus on the button that clears them. The
  /// letters keep it, so another one can be picked.
  void _focusClearIfNothingLeft() {
    if (!_usesBkTvLayout ||
        _vm.items.isNotEmpty ||
        !_vm.isNarrowed ||
        _letterRailFocus.hasFocus) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          (ModalRoute.of(context)?.isCurrent ?? true) &&
          (_emptyClearFocus.context?.mounted ?? false)) {
        _emptyClearFocus.requestFocus();
      }
    });
  }

  bool get _retryShown => _retryFocus.context?.mounted ?? false;

  /// A list that failed or takes long puts focus on the button that asks again, unless the
  /// viewer has gone on to the letters, the page buttons or the top bar.
  void _focusRetryAfterFailure() {
    if (!_usesBkTvLayout) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          _retryShown &&
          (ModalRoute.of(context)?.isCurrent ?? true) &&
          (_focusLost ||
              _bkFirstPillFocus.hasFocus ||
              _gridAreaFocusNode.hasFocus)) {
        _retryFocus.requestFocus();
      }
    });
  }

  // Scanning every loaded item is O(N) and the grid's LayoutBuilder re-runs on
  // every focus move, so hold the answer until the items, the preferences or
  // the locale actually change.
  bool get _hasSubtitles => _hasSubtitlesCache ??= _vm.items.any(
        (item) => (_cardSubtitle(item)?.isNotEmpty ?? false),
      );

  bool get _showCardTitles => _prefs.get(UserPreferences.libraryCardTitles);
  bool get _hideWatchProgress =>
      _prefs.get(UserPreferences.hideLibraryWatchProgress);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hasSubtitlesCache = null;
    final route = ModalRoute.of(context);
    if (route == null || route == _observedRoute) return;
    if (_observedRoute != null) {
      routeLifecycleObserver.unsubscribe(this);
    }
    _observedRoute = route;
    routeLifecycleObserver.subscribe(this, route);
  }

  /// Whether the scroll view has settled metrics and is close enough to its end
  /// to ask for the next page.
  bool get _nearGridEnd {
    if (!_scrollController.hasClients) return false;
    // Two grids briefly share the controller while one is swapped out.
    if (_scrollController.positions.length != 1) return false;
    final pos = _scrollController.position;
    // extentAfter reads both of these, and throws before they are set.
    if (!pos.hasPixels || !pos.hasContentDimensions) return false;
    final grid = _gridGeometry;
    final ahead = grid == null
        ? _kLoadMoreExtent
        : _kLoadMoreLines * (grid.lineExtent + grid.lineSpacing);
    return pos.extentAfter < ahead;
  }

  void _onScroll() {
    if (_nearGridEnd) _vm.loadMore();
  }

  bool _fillCheckScheduled = false;
  int _lastFillItemCount = -1;

  /// A wide window lays out more columns, so a whole page of cards can fit
  /// without overflowing the viewport. Nothing scrolls then, [_onScroll] never
  /// fires, and paging stalls until the window is made smaller again. Top the
  /// grid up after layout instead, until it overflows or the library runs out.
  void _scheduleViewportFillCheck() {
    // Every path that can page again notifies and rebuilds, which re-runs the
    // builder, so skipping here never latches the fill off for good.
    if (_fillCheckScheduled || _vm.loadingMore || !_vm.hasMore) return;
    _fillCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fillCheckScheduled = false;
      _maybeFillViewport();
    });
  }

  void _maybeFillViewport() {
    if (!mounted || !_nearGridEnd) return;
    // Top up once per delivered page. A page still in flight, or one that
    // rendered nothing new, leaves the count where it was and ends the fill.
    final count = _vm.items.length;
    if (count == _lastFillItemCount) return;
    _lastFillItemCount = count;
    _vm.loadMore();
  }

  /// Geometry from the last grid layout, so a letter jump and a focus scroll
  /// both land on the line the grid really drew instead of one worked out from
  /// a second copy of the sums.
  GridGeometry? _gridGeometry;

  void _scrollToGridRow(int index) {
    if (!mounted || !_scrollController.hasClients) return;
    // A clicked card is on screen already.
    if (PlatformDetection.isPc && InputModeTracker.pointerInUse) return;
    final geometry = _gridGeometry;
    if (geometry == null) return;

    final rowTop = gridLineStart(geometry, index);
    final rowBottom = rowTop + geometry.lineExtent;
    final position = _scrollController.position;
    final viewportH = position.viewportDimension;
    final current = position.pixels;
    final topPad = geometry.leadingPad;
    const bottomPad = 52.0;
    double target = current;
    if (index < geometry.perLine) {
      // The first row is already on screen: stepping onto it moves nothing.
      target = position.minScrollExtent;
    } else if (rowTop - topPad < current) {
      target = rowTop - topPad;
    } else if (rowBottom + bottomPad > current + viewportH) {
      target = rowBottom + bottomPad - viewportH;
    }
    target = target.clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((target - current).abs() < 1) return;
    unawaited(
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  bool _isJumpingToLetter = false;
  int _letterJumpGeneration = 0;

  /// Scrolls the first item whose sort name starts with [letter] to the
  /// leading edge, loading pages first if it hasn't arrived yet. The phone rail
  /// passes [scrubbing] so a jump per letter doesn't flash the spinner.
  Future<void> _jumpToLetter(String letter, {bool scrubbing = false}) async {
    // Scrubbing along the alphabet bar starts a jump per letter, and an older
    // one would keep re-asserting its own offset against the newest, so each
    // jump checks in after every await and bows out once superseded.
    final generation = ++_letterJumpGeneration;
    bool stillCurrent() => mounted && generation == _letterJumpGeneration;

    _vm.setLetterFilter(letter);
    if (!mounted) return;
    setState(() => _isJumpingToLetter = !scrubbing);

    try {
      await _vm.ensureItemsLoadedForPrefix(letter).timeout(
        const Duration(seconds: 15),
        onTimeout: () => false,
      );
      if (!stillCurrent()) return;
      // The walk notifies once when it finishes, so wait for the frame that
      // lays those items out before measuring anything against them.
      await WidgetsBinding.instance.endOfFrame;
      if (!stillCurrent() || !_scrollController.hasClients) return;

      final targetIndex = _indexOfLetter(letter);
      if (targetIndex < 0) return;

      final geometry = _gridGeometry;
      if (geometry == null) return;
      final targetOffset = gridLineStart(geometry, targetIndex);

      // Slivers report maxScrollExtent lazily as children are laid out, so a
      // jump deeper than the built children clamps short. Re-jump across
      // frame boundaries until the layout reaches the target or the true
      // scroll bottom.
      for (int i = 0; i < 5; i++) {
        final currentMax = _scrollController.position.maxScrollExtent;
        final destination = targetOffset.clamp(0.0, currentMax);
        _scrollController.jumpTo(destination);

        await WidgetsBinding.instance.endOfFrame;
        if (!stillCurrent()) return;
        if (!_scrollController.hasClients) break;

        final currentPixels = _scrollController.position.pixels;
        final newMax = _scrollController.position.maxScrollExtent;
        if ((currentPixels - targetOffset).abs() < 2.0 ||
            (destination >= currentMax && currentMax == newMax)) {
          break;
        }
      }
    } finally {
      // A superseded jump leaves the flag for the jump that replaced it.
      if (stillCurrent()) setState(() => _isJumpingToLetter = false);
    }
  }

  int _indexOfLetter(String letter) {
    final items = _vm.items;
    if (items.isEmpty) return -1;
    if (letter.isEmpty || letter == 'ALL') return 0;
    return items.indexWhere((item) => matchesAlphabetBucket(item, letter));
  }

  /// The field sits at the top of the screen, so sideways and upward presses
  /// have nowhere to go and would otherwise throw focus out of the header.
  /// Modern puts it in the bar between Home and Sort, and Docked in the panel
  /// where Up, Down and Right move on through the panel and out to the grid.
  KeyEventResult _onTvSearchKey(FocusNode node, KeyEvent event) {
    if (!event.isActionable) return KeyEventResult.ignored;
    final key = event.logicalKey;
    switch (_prefs.get(UserPreferences.libraryStyle)) {
      case LibraryStyle.modern:
        if (key.isLeftKey) {
          _homeButtonFocusNode.requestFocus();
          return KeyEventResult.handled;
        }
        if (key.isRightKey) {
          _sortFocusNode.requestFocus();
          return KeyEventResult.handled;
        }
        return key.isUpKey ? KeyEventResult.handled : KeyEventResult.ignored;
      case LibraryStyle.docked:
        return key.isLeftKey ? KeyEventResult.handled : KeyEventResult.ignored;
      case LibraryStyle.classic:
        break;
    }
    if (PlatformDetection.isTV) {
      if (key.isLeftKey || key.isDownKey) {
        final direction =
            key.isLeftKey ? TraversalDirection.left : TraversalDirection.down;
        FocusScope.of(node.context!).focusInDirection(direction);
        return KeyEventResult.handled;
      }
      return key.isUpKey || key.isRightKey
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    if (key.isUpKey || key.isLeftKey || key.isRightKey) {
      return KeyEventResult.handled;
    }
    if (key.isDownKey) {
      _homeButtonFocusNode.requestFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _onItemFocused(AggregatedItem item) {
    _lastFocusedItemId = item.id;
    // Only the other layouts show the focused title, and telling the view
    // model rebuilds the whole page, so BK's skips it on every D-pad move.
    if (!_usesBkTvLayout) _vm.setFocusedItem(item);
    // Debounced because holding the D-pad walks the grid a cell at a time and
    // each backdrop is a fullscreen fetch, decode and blur. Only the item the
    // user settles on is worth loading one for.
    _backdropDebounce?.cancel();
    _backdropDebounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      _backgroundService.setBackground(item, context: BlurContext.browsing);
    });
  }

  bool _shuffling = false;

  Future<void> _shuffle() async {
    if (_shuffling) return;
    _shuffling = true;
    try {
      final pick = await _vm.randomTitle();
      if (pick == null || !mounted) return;
      // Not awaited: the page can replace itself, and then this never completes.
      unawaited(
        context.push(
          Destinations.item(pick.id, serverId: pick.serverId, autoPlay: true),
        ),
      );
    } catch (e) {
      debugPrint('[Shuffle] $e');
    } finally {
      _shuffling = false;
    }
  }

  void _onItemTap(AggregatedItem item) {
    markStep('open ${item.type}');
    if (_vm.isNavigableFolder(item)) {
      context.push(Destinations.folder(item.id, serverId: item.serverId));
      return;
    }

    openPickedCopy(context, item, (copy) {
      context
          .push(
            Destinations.itemOrPhoto(
              copy.id,
              serverId: copy.serverId,
              type: copy.type,
              channelId: copy.channelId,
            ),
            extra: copy,
          )
          .then((result) {
            if (result == true && mounted) {
              _vm.refresh();
            }
          });
    });
  }

  double? _displayPlayedPercentage(AggregatedItem item) {
    final server = item.playedPercentage;
    if (server != null && server > 0) {
      return server;
    }
    final hasTicks = (item.playbackPositionTicks ?? 0) > 0;
    if (hasTicks || _localProgressItemIds.contains(item.id)) {
      return 3;
    }
    return null;
  }

  /// Favorite episodes are wide stills at Continue Watching's size, and
  /// favorite people are portraits.
  bool get _showsEpisodes =>
      widget.favoriteTabs && _tab == FavoritesTab.episodes;
  bool get _showsPeople => widget.favoriteTabs && _tab == FavoritesTab.people;

  double _cardWidth() {
    final desktopScale = _desktopUiScaleFactor();
    if (_showsEpisodes) return _vm.posterSize.wideCardWidth * desktopScale;
    if (_vm.isMusicBrowse || _vm.isPlaylistBrowse) {
      return _vm.posterSize.portraitHeight.toDouble() * desktopScale;
    }
    final posterSize = _vm.posterSize;
    final baseWidth = switch (_vm.imageType) {
      ImageType.thumb => posterSize.landscapeHeight * (16 / 9),
      ImageType.banner => kBannerCardHeight * kBannerAspectRatio,
      ImageType.poster => posterSize.portraitHeight * (2 / 3),
    };
    return baseWidth * desktopScale;
  }

  double _selectedImageAspectRatio() {
    return switch (_vm.imageType) {
      ImageType.thumb => 16 / 9,
      ImageType.banner => kBannerAspectRatio,
      ImageType.poster => 2 / 3,
    };
  }

  double _gridBaseAspectRatio() {
    if (_showsEpisodes) return 16 / 9;
    if (_showsPeople) return 2 / 3;
    if (_vm.isMusicBrowse || _vm.isPlaylistBrowse) return 1.0;
    if (_vm.isFilterBrowse) return _selectedImageAspectRatio();
    if (_vm.imageType != ImageType.poster &&
        _vm.items.isNotEmpty &&
        _vm.items.every(_vm.isNavigableFolder)) {
      return _vm.imageType == ImageType.banner ? kBannerAspectRatio : 16 / 9;
    }
    return switch (_vm.imageType) {
      ImageType.thumb => 16 / 9,
      ImageType.banner => kBannerAspectRatio,
      ImageType.poster => 2 / 3,
    };
  }

  double _itemAspectRatio(AggregatedItem item) {
    if (_showsEpisodes) return 16 / 9;
    if (_showsPeople) return 2 / 3;
    if (_vm.isMusicBrowse || _vm.isPlaylistBrowse) return 1.0;
    if (_vm.isFilterBrowse) return _selectedImageAspectRatio();
    if (_vm.isNavigableFolder(item) && _vm.imageType != ImageType.poster) {
      return _vm.imageType == ImageType.banner ? kBannerAspectRatio : 16 / 9;
    }
    return switch (_vm.imageType) {
      ImageType.thumb => switch (item.type) {
        'MusicAlbum' ||
        'MusicArtist' ||
        'Audio' ||
        'Playlist' ||
        'Person' => 1.0,
        _ => 16 / 9,
      },
      ImageType.banner => kBannerAspectRatio,
      ImageType.poster => MediaCard.aspectRatioForType(item.type),
    };
  }

  bool _prefersThumbArtwork(AggregatedItem item) {
    return switch (item.type) {
      'Episode' || 'Program' || 'Recording' || 'Video' || 'MusicVideo' => true,
      _ => false,
    };
  }

  String? _tagForType(AggregatedItem item, String imageType) {
    final tags = item.rawData['ImageTags'];
    if (tags is! Map) return null;
    return tags[imageType] as String?;
  }

  /// See [gridCacheExtentFor].
  ScrollCacheExtent? _gridScrollCacheExtent({
    required double cellExtent,
    required double spacing,
  }) {
    final pixels = gridCacheExtentFor(
      tier: _prefs.resolveDevicePerformanceTier(),
      cellExtent: cellExtent,
      spacing: spacing,
    );
    return pixels == null ? null : ScrollCacheExtent.pixels(pixels);
  }

  /// Width to ask the server for, covering [cellWidth] at this display's
  /// density. See [artworkRequestWidth].
  int _requestWidthFor(double cellWidth, ArtworkShape shape) =>
      artworkRequestWidth(
        cellWidth,
        MediaQuery.devicePixelRatioOf(context),
        shape,
      );

  String? _imageUrl(AggregatedItem item, {double? cellWidth}) {
    final api = _vm.imageApiFor(item);
    final width = cellWidth ?? _cardWidth();
    final posterMaxW = _requestWidthFor(width, ArtworkShape.poster);
    final landscapeMaxW = _requestWidthFor(width, ArtworkShape.landscape);

    // An episode's own still, not the show's thumb.
    if (_showsEpisodes && item.primaryImageTag != null) {
      return api.getPrimaryImageUrl(
        item.id,
        maxWidth: landscapeMaxW,
        tag: item.primaryImageTag,
      );
    }

    final itemThumbTag = _tagForType(item, 'Thumb');
    final itemBannerTag = _tagForType(item, 'Banner');
    final parentThumbItemId = item.rawData['ParentThumbItemId']?.toString();
    final parentThumbTag = item.rawData['ParentThumbImageTag'] as String?;
    final prefersThumbArtwork = _prefersThumbArtwork(item);

    if (_vm.isNavigableFolder(item)) {
      if (_vm.imageType == ImageType.poster) {
        if (item.primaryImageTag != null) {
          return api.getPrimaryImageUrl(
            item.id,
            maxWidth: posterMaxW,
            tag: item.primaryImageTag,
          );
        }
        if (itemThumbTag != null) {
          return api.getThumbImageUrl(
            item.id,
            maxWidth: landscapeMaxW,
            tag: itemThumbTag,
          );
        }
        if (item.backdropImageTags.isNotEmpty) {
          return api.getBackdropImageUrl(
            item.id,
            maxWidth: landscapeMaxW,
            tag: item.backdropImageTags.first,
          );
        }
        return null;
      }
      if (_vm.imageType == ImageType.banner) {
        if (itemBannerTag != null) {
          return api.getBannerImageUrl(
            item.id,
            maxWidth: landscapeMaxW,
            tag: itemBannerTag,
          );
        }
        if (item.backdropImageTags.isNotEmpty) {
          return api.getBackdropImageUrl(
            item.id,
            maxWidth: landscapeMaxW,
            tag: item.backdropImageTags.first,
          );
        }
        if (itemThumbTag != null) {
          return api.getThumbImageUrl(
            item.id,
            maxWidth: landscapeMaxW,
            tag: itemThumbTag,
          );
        }
        if (item.primaryImageTag != null) {
          return api.getPrimaryImageUrl(
            item.id,
            maxWidth: posterMaxW,
            tag: item.primaryImageTag,
          );
        }
        return null;
      }
      if (itemThumbTag != null) {
        return api.getThumbImageUrl(
          item.id,
          maxWidth: landscapeMaxW,
          tag: itemThumbTag,
        );
      }
      if (itemBannerTag != null) {
        return api.getBannerImageUrl(
          item.id,
          maxWidth: landscapeMaxW,
          tag: itemBannerTag,
        );
      }
      if (item.backdropImageTags.isNotEmpty) {
        return api.getBackdropImageUrl(
          item.id,
          maxWidth: landscapeMaxW,
          tag: item.backdropImageTags.first,
        );
      }
      if (item.primaryImageTag != null) {
        return api.getPrimaryImageUrl(
          item.id,
          maxWidth: posterMaxW,
          tag: item.primaryImageTag,
        );
      }
      if (parentThumbItemId != null && parentThumbTag != null) {
        return api.getThumbImageUrl(
          parentThumbItemId,
          maxWidth: landscapeMaxW,
          tag: parentThumbTag,
        );
      }
      return null;
    }

    if (_vm.isPlaylistBrowse) {
      return item.primaryImageTag != null
          ? api.getPrimaryImageUrl(
              item.id,
              maxWidth: posterMaxW,
              tag: item.primaryImageTag,
            )
          : null;
    }

    if (_vm.imageType == ImageType.banner) {
      if (itemBannerTag != null) {
        return api.getBannerImageUrl(
          item.id,
          maxWidth: landscapeMaxW,
          tag: itemBannerTag,
        );
      }
      if (item.backdropImageTags.isNotEmpty) {
        return api.getBackdropImageUrl(
          item.id,
          maxWidth: landscapeMaxW,
          tag: item.backdropImageTags.first,
        );
      }
      // A landscape thumb beats the portrait primary here, since cropping a
      // poster down to banner shape loses far more of the image.
      if (itemThumbTag != null) {
        return api.getThumbImageUrl(
          item.id,
          maxWidth: landscapeMaxW,
          tag: itemThumbTag,
        );
      }
      if (parentThumbItemId != null && parentThumbTag != null) {
        return api.getThumbImageUrl(
          parentThumbItemId,
          maxWidth: landscapeMaxW,
          tag: parentThumbTag,
        );
      }
      if (item.primaryImageTag != null) {
        return api.getPrimaryImageUrl(
          item.id,
          maxWidth: posterMaxW,
          tag: item.primaryImageTag,
        );
      }
      return null;
    }

    if (_vm.imageType == ImageType.thumb) {
      if (itemThumbTag != null) {
        return api.getThumbImageUrl(
          item.id,
          maxWidth: landscapeMaxW,
          tag: itemThumbTag,
        );
      }
      if (item.backdropImageTags.isNotEmpty) {
        return api.getBackdropImageUrl(
          item.id,
          maxWidth: landscapeMaxW,
          tag: item.backdropImageTags.first,
        );
      }
      if (parentThumbItemId != null && parentThumbTag != null) {
        return api.getThumbImageUrl(
          parentThumbItemId,
          maxWidth: landscapeMaxW,
          tag: parentThumbTag,
        );
      }
      if (item.parentBackdropItemId != null &&
          item.parentBackdropImageTags.isNotEmpty) {
        return api.getBackdropImageUrl(
          item.parentBackdropItemId!,
          maxWidth: landscapeMaxW,
          tag: item.parentBackdropImageTags.first,
        );
      }
      if (item.primaryImageTag != null) {
        return api.getPrimaryImageUrl(
          item.id,
          maxWidth: posterMaxW,
          tag: item.primaryImageTag,
        );
      }
      return null;
    }

    if (prefersThumbArtwork && !_vm.isFilterBrowse) {
      if (itemThumbTag != null) {
        return api.getThumbImageUrl(
          item.id,
          maxWidth: landscapeMaxW,
          tag: itemThumbTag,
        );
      }
      if (item.backdropImageTags.isNotEmpty) {
        return api.getBackdropImageUrl(
          item.id,
          maxWidth: landscapeMaxW,
          tag: item.backdropImageTags.first,
        );
      }
      if (parentThumbItemId != null && parentThumbTag != null) {
        return api.getThumbImageUrl(
          parentThumbItemId,
          maxWidth: landscapeMaxW,
          tag: parentThumbTag,
        );
      }
    }

    if (item.primaryImageTag != null) {
      return api.getPrimaryImageUrl(
        item.id,
        maxWidth: posterMaxW,
        tag: item.primaryImageTag,
      );
    }

    if (item.seriesId != null && item.seriesPrimaryImageTag != null) {
      return api.getPrimaryImageUrl(
        item.seriesId!,
        maxWidth: posterMaxW,
        tag: item.seriesPrimaryImageTag,
      );
    }

    if (itemThumbTag != null) {
      return api.getThumbImageUrl(
        item.id,
        maxWidth: landscapeMaxW,
        tag: itemThumbTag,
      );
    }

    if (item.backdropImageTags.isNotEmpty) {
      return api.getBackdropImageUrl(
        item.id,
        maxWidth: landscapeMaxW,
        tag: item.backdropImageTags.first,
      );
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    Widget screen = QuickReturnWrapper(
      scrollController: _scrollController,
      scrollDirection:
          _vm.scrollDirection == LibraryScrollDirection.horizontal
          ? Axis.horizontal
          : Axis.vertical,
      // cleanupGridFocusNodes disposes node 0 once the list empties, and
      // the wrapper would keep holding it, so pass nothing instead.
      topFocusNode: _vm.items.isNotEmpty ? getGridItemFocusNode(0) : null,
      child: _buildContent(context),
    );
    // The wrapper floats its button above whatever this scope says covers
    // the bottom of the screen.
    if (_bottomBarInset(context) case final inset?) {
      screen = BottomNavInsetScope(height: inset, child: screen);
    }
    // Lab builds always wrap the screen, so the timing appearing doesn't
    // rebuild the grid under a new parent and drop its focus.
    if (isEmbxLab) {
      final timing = _vm.labTiming;
      screen = Stack(
        children: [
          screen,
          if (timing != null)
            Positioned(
              left: 16,
              bottom: 12,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: Text(
                      timing,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    }
    if (_usesPhoneLayout) {
      return PopScope(
        canPop: !_phoneSearching,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _closePhoneSearch();
        },
        child: screen,
      );
    }
    return RequestInitialFocus(
      targetNode: widget.favoriteTabs
          ? _tabsFocusNode
          : _usesBkTvLayout
          ? _bkFirstPillFocus
          : _homeButtonFocusNode,
      child: screen,
    );
  }

  LibraryStyle get _libraryStyle =>
      widget.previewStyle ?? _prefs.get(UserPreferences.libraryStyle);

  bool get _usesDockedPanel =>
      _libraryStyle == LibraryStyle.docked && !_isCompact(context);

  bool get _usesDockedBar =>
      _libraryStyle == LibraryStyle.docked && _isCompact(context);

  /// Phones keep the bottom bar here while it shows the TV's menu, whose tabs
  /// open these pages. The Docked style has a bar of its own.
  bool get _showsNavBar =>
      widget.previewStyle == null &&
      !_usesDockedBar &&
      NavigationLayout.showsPhoneTvMenu;

  /// What a bar covers along the bottom of the page, or null without one.
  double? _bottomBarInset(BuildContext context) => _usesDockedBar
      ? _dockedBarInset(context)
      : _showsNavBar
      ? BottomNavbar.heightFor(context)
      : null;

  /// Only the name sorts line up with the letters.
  bool get _alphabetApplies =>
      (_vm.isMusicBrowse ||
          _vm.sortBy == LibrarySortBy.name ||
          _vm.sortBy == LibrarySortBy.foldersFirst ||
          _vm.sortBy == LibrarySortBy.albumArtist ||
          _vm.sortBy == LibrarySortBy.album);

  /// TV's rail, for a grid sorted by title that has titles or could have some
  /// again. It stays under the focus while a list loads.
  bool get _showsLetterRail =>
      _usesBkTvLayout &&
      _vm.canPickLetter &&
      _vm.scrollDirection == LibraryScrollDirection.vertical &&
      (_vm.items.isNotEmpty || _vm.isNarrowed || _letterRailFocus.hasFocus);

  /// Whether a phone's letters show only their own titles, as the TV's do.
  bool get _picksLetters => _usesPhoneLayout && _vm.canPickLetter;

  bool get _showsScrubRail => _picksLetters
      ? !_phoneSearching &&
            _vm.scrollDirection == LibraryScrollDirection.vertical &&
            (_vm.items.isNotEmpty || _vm.isNarrowed)
      : _alphabetApplies &&
            _prefs.get(UserPreferences.showAlphabeticalFilters) &&
            _isCompact(context);

  /// What the floating Docked bar covers, counting its margin and the system
  /// inset under it.
  double _dockedBarInset(BuildContext context) =>
      kDockedBarHeight +
      kDockedBarMargin +
      MediaQuery.paddingOf(context).bottom;

  /// [base] everywhere but under a bottom bar, where the last row has to
  /// scroll clear of it.
  double _gridBottomPadding(double base) => switch (_bottomBarInset(context)) {
    final inset? => math.max(base, inset + 16),
    null => base,
  };

  String _libraryTitle(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_vm.favoritesOnly) return l10n.favorites;
    final types = _vm.includeItemTypes;
    if (types != null && types.isNotEmpty) {
      switch (types.first) {
        case 'MusicAlbum':
          return l10n.albums;
        case 'AlbumArtist':
          return l10n.albumArtists;
        case 'MusicArtist':
          return l10n.artists;
        case 'Audio':
          return l10n.songs;
      }
    }
    return _vm.libraryName;
  }

  void _onBack() =>
      PlatformDetection.isWeb ? context.popOrHome() : context.pop();

  LibraryHeaderModel _headerModel(BuildContext context, bool isMobile) {
    final l10n = AppLocalizations.of(context);
    final showMediaDetails = _prefs.get(
      UserPreferences.showMediaDetailsOnLibraryPage,
    );
    return LibraryHeaderModel(
      title: _libraryTitle(context),
      itemCount: _vm.totalCount,
      homeFocusNode: _homeButtonFocusNode,
      sortFocusNode: _sortFocusNode,
      searchFocusNode: _searchFocusNode,
      allLetterFocusNode: _allLetterFocusNode,
      searchController: _searchController,
      onSearchChanged: _vm.setSearchQuery,
      onTvSearchKey: _onTvSearchKey,
      onHome: PlatformDetection.isTV
          ? () => context.go(Destinations.home)
          : _onBack,
      sortLabel: _librarySortLabel(_vm, _vm.sortBy, l10n),
      sortAscending: _vm.sortDirection == SortDirection.ascending,
      onSort: () => _showFilterSortDialog(context),
      showLabel: _playedStatusLabel(_vm, _vm.playedFilter, l10n),
      onShow: _vm.isMusicBrowse
          ? null
          : () => _showFilterSortDialog(context, initialSection: 'played'),
      displayLabel: _vm.isPlaylistBrowse
          ? null
          : switch (_vm.imageType) {
              ImageType.poster => l10n.posterLabel,
              ImageType.thumb => l10n.thumbnailLabel,
              ImageType.banner => l10n.bannerLabel,
            },
      onDisplay: _vm.isPlaylistBrowse ? () => _showSettingsDialog(context) : null,
      alphabetApplies: _alphabetApplies,
      alphabetOn: _prefs.get(UserPreferences.showAlphabeticalFilters),
      onToggleAlphabet: () => _prefs.set(
        UserPreferences.showAlphabeticalFilters,
        !_prefs.get(UserPreferences.showAlphabeticalFilters),
      ),
      onLetter: _jumpToLetter,
      hud: showMediaDetails && !isMobile
          ? _FocusedItemHud(
              item: _vm.focusedItem,
              ratings: _vm.focusedRatings,
              enableAdditionalRatings: _prefs.get(
                UserPreferences.enableAdditionalRatings,
              ),
              enabledRatings: _prefs.get(UserPreferences.enabledRatings),
              showLabels: _prefs.get(UserPreferences.showRatingLabels),
              showBadges: _prefs.get(UserPreferences.showRatingBadges),
            )
          : null,
    );
  }

  /// Left from the grid's first column and Up from its top row land on the
  /// panel control used last, or Home before any was.
  void _focusDockedPanel() {
    if (_dockedPanelScope.focusedChild != null) {
      _dockedPanelScope.requestFocus();
    } else {
      _homeButtonFocusNode.requestFocus();
    }
  }

  /// Right out of the panel goes back to the card focused last, or the first.
  void _focusDockedGrid() {
    if (_retryShown) {
      _retryFocus.requestFocus();
      return;
    }
    final last = lastFocusedGridIndex;
    final remembered = last == null ? null : gridItemFocusNodes[last];
    final target = remembered?.context != null
        ? remembered!
        : _vm.items.isNotEmpty
        ? getGridItemFocusNode(0)
        : null;
    if (target?.context != null) {
      target!.requestFocus();
    } else if (_usesBkTvLayout) {
      (_emptyClearFocus.context?.mounted ?? false
              ? _emptyClearFocus
              : _bkFirstPillFocus)
          .requestFocus();
    }
  }

  Widget _buildGridArea(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final showRail = _showsScrubRail;
    // A vertical phone grid keeps 16 of its own padding at the edge, so it
    // only needs what the rail takes past that. Sideways rows scroll under
    // that edge instead, so they stop short of the whole rail.
    final scrollsSideways =
        _vm.scrollDirection == LibraryScrollDirection.horizontal;
    final railGap = showRail
        ? padding.right + kAlphabetScrubRailWidth + (scrollsSideways ? 4 : -12)
        : 0.0;
    // The rail stops above the quick return button, which is 48 tall and
    // floats 24 up, or 12 above a bottom bar.
    final buttonBottom = switch (_bottomBarInset(context)) {
      final inset? => inset + 12,
      null => 24 + padding.bottom,
    };
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          right: railGap,
          child: Focus(
            focusNode: _gridAreaFocusNode,
            child: _buildBody(),
          ),
        ),
        if (showRail)
          Positioned(
            top: 0,
            right: padding.right,
            bottom: buttonBottom + 48 + 8,
            width: kAlphabetScrubRailWidth,
            child: _picksLetters
                ? AlphabetScrubRail(
                    letters: const ['', ...kAlphabetLetters],
                    selected: _vm.pickedLetter,
                    onLetter: (letter) => unawaited(_vm.pickLetter(letter)),
                  )
                : AlphabetScrubRail(
                    onLetter: (letter) =>
                        _jumpToLetter(letter, scrubbing: true),
                  ),
          ),
        // In the margin the grid leaves, so the posters never move for it.
        if (_showsLetterRail)
          Positioned(
            top: 0,
            // Beside the scrollbar in a window on Windows.
            right: PlatformDetection.isPc ? 12 : tvPx(10),
            bottom: tvPx(60),
            width: LibraryLetterRail.width,
            child: LibraryLetterRail(
              focusNode: _letterRailFocus,
              selected: _vm.pickedLetter,
              onSelect: (letter) => unawaited(_vm.pickLetter(letter)),
              onExit: _focusDockedGrid,
            ),
          ),
      ],
    );
  }

  Widget _buildContent(BuildContext context) {
    final isMobile = _isCompact(context);
    final hideBackdrops = _prefs.get(UserPreferences.hideBackdropsInLibraries);
    final hasBackdrop = !isMobile &&
        !hideBackdrops &&
        _backdropUrl != null &&
        !PlatformDetection.isTV;
    final blurAmount = _prefs
      .get(UserPreferences.browsingBackgroundBlurAmount)
      .toDouble();
    final style = _libraryStyle;
    final bkTv = _usesBkTvLayout;
    final phone = _usesPhoneLayout;
    final model = style == LibraryStyle.classic || bkTv
        ? null
        : _headerModel(context, isMobile);
    Widget content;
    if (bkTv) {
      content = _buildBkTvContent(context);
    } else if (phone) {
      content = Column(
        children: [
          _buildPhoneHeader(context),
          Expanded(child: _buildGridArea(context)),
        ],
      );
    } else if (model == null) {
      content = Column(
        children: [
          _LibraryHeader(
            libraryName: _libraryTitle(context),
            totalCount: _vm.totalCount,
            focusedItem: _vm.focusedItem,
            focusedRatings: _vm.focusedRatings,
            enableAdditionalRatings: _prefs.get(
              UserPreferences.enableAdditionalRatings,
            ),
            enabledRatings: _prefs.get(UserPreferences.enabledRatings),
            showLabels: _prefs.get(UserPreferences.showRatingLabels),
            showBadges: _prefs.get(UserPreferences.showRatingBadges),
            showMediaDetails: _prefs.get(
              UserPreferences.showMediaDetailsOnLibraryPage,
            ),
            alphabetApplies: _alphabetApplies,
            letterFilter: _vm.letterFilter,
            allLetterFocusNode: _allLetterFocusNode,
            homeFocusNode: _homeButtonFocusNode,
            onTvSearchKey: _onTvSearchKey,
            isMusicBrowse: _vm.isMusicBrowse,
            showSettings: _vm.isPlaylistBrowse,
            searchController: _searchController,
            searchFocusNode: _searchFocusNode,
            onSearchChanged: (query) => _vm.setSearchQuery(query),
            onBack: _onBack,
            onSort: () => _showFilterSortDialog(context),
            onSettings: () => _showSettingsDialog(context),
            onLetterChanged: (l) => _jumpToLetter(l),
          ),
          Expanded(child: _buildGridArea(context)),
        ],
      );
    } else if (style == LibraryStyle.docked && !isMobile) {
      final scale = _desktopUiScaleFactor();
      content = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DockedLibraryPanel(
            model: model,
            scopeNode: _dockedPanelScope,
            onExitRight: _focusDockedGrid,
          ),
          Expanded(
            child: Column(
              children: [
                SizedBox(height: 12 * scale),
                if (model.hud != null)
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: _horizontalPadding * scale,
                    ),
                    // The HUD gets the panel's width so a long title can scroll.
                    child: model.hud,
                  ),
                Expanded(child: _buildGridArea(context)),
              ],
            ),
          ),
        ],
      );
    } else {
      content = Column(
        children: [
          if (style == LibraryStyle.modern)
            ModernLibraryHeader(model: model, compact: isMobile)
          else
            CompactLibraryHeader(model: model, showControls: false),
          Expanded(child: _buildGridArea(context)),
        ],
      );
    }
    if (widget.favoriteTabs && !bkTv && !phone) {
      content = _withFavoriteTabs(content);
    }
    final padding = MediaQuery.paddingOf(context);
    // The keyboard pushes the body up, and a bar riding on top of it would
    // cover the results being typed for.
    final showDockedBar =
        model != null &&
        _usesDockedBar &&
        MediaQuery.viewInsetsOf(context).bottom == 0;
    final page = Stack(
      children: [
        if (hasBackdrop)
          Positioned.fill(
            child: FullscreenBackdropSwitcher(
              imageUrl: _backdropUrl!,
              duration: BackgroundService.transitionDuration,
              imageBuilder: (imageUrl) => _blurredImage(imageUrl, blurAmount),
            ),
          ),
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              color: PlatformDetection.isTV
                  ? Colors.black
                  : phone
                  ? AppColorScheme.background
                  : _navyBackground.withAlpha(hasBackdrop ? 115 : 191),
            ),
          ),
        ),
        if (_isJumpingToLetter)
          Positioned.fill(
            child: Container(
              color: Colors.black45,
              child: const PageSpinner(),
            ),
          ),
        content,
        if (showDockedBar)
          Positioned(
            left: kDockedBarMargin + padding.left,
            right: kDockedBarMargin + padding.right,
            bottom: kDockedBarMargin + padding.bottom,
            child: DockedLibraryBar(model: model),
          ),
      ],
    );
    return Scaffold(
      backgroundColor: PlatformDetection.isTV
          ? Colors.black
          : phone
          ? AppColorScheme.background
          : _navyBackground,
      // BK keeps the whole top bar over a library page, fixed while the
      // grid scrolls, with this library's tab selected.
      body: bkTv || _showsNavBar
          ? NavigationLayout(
              activeRoute: widget.favoriteTabs
                  ? Destinations.allFavorites
                  : Destinations.library(
                      widget.libraryId,
                      serverId: widget.serverId,
                      includeItemTypes: widget.includeItemTypes,
                      favorites: widget.favoritesOnly,
                    ),
              pinTopToolbar: true,
              showsPhoneTopBar: phone,
              child: page,
            )
          : page,
    );
  }

  /// Phones draw the TV's page too, unless the viewer picked one of the other
  /// library styles.
  bool get _usesPhoneLayout =>
      PlatformDetection.useMobileUi && _libraryStyle == LibraryStyle.classic;

  bool _phoneSearching = false;

  /// Turning the phone moves the field to another line, with its keyboard up.
  final _phoneSearchKey = GlobalKey();

  /// A letter still picked would keep the rest of the library out of the
  /// search.
  void _openPhoneSearch() {
    unawaited(_vm.pickLetter(''));
    setState(() => _phoneSearching = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocusNode.requestFocus();
    });
  }

  void _closePhoneSearch() {
    _searchController.clear();
    _vm.setSearchQuery('');
    setState(() => _phoneSearching = false);
  }

  Widget _buildPhoneHeader(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onOpenPage = widget.onOpenPage;
    final filterCount = _vm.filterDraft.activeCount;
    final title = _libraryTitle(context);
    final named =
        _showsNavBar &&
        [BottomNavTab.movies, BottomNavTab.shows].any(
          (tab) => bottomNavTabLabel(l10n, tab) == title,
        );
    return PhoneLibraryHeader(
      underTopBar: _showsNavBar,
      title: named ? '' : title,
      onSearch: _phoneSearching ? _closePhoneSearch : _openPhoneSearch,
      field: _phoneSearching
          ? LocalSearchField(
              key: _phoneSearchKey,
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: _vm.setSearchQuery,
            )
          : null,
      tabs: [
        if (widget.favoriteTabs)
          for (final tab in FavoritesTab.values)
            PhonePill(
              label: tab.label(l10n),
              selected: tab == _tab,
              onTap: () {
                if (_phoneSearching) _closePhoneSearch();
                _selectTab(tab.index);
              },
            ),
      ],
      pills: [
        if (onOpenPage != null)
          ...phoneLibraryPagePills(
            l10n,
            open: LibraryPageView.browse,
            onOpen: onOpenPage,
          ),
        if (_vm.canSort) ...[
          PhonePill(
            icon: Icons.swap_vert,
            label: bkSortLabel(_vm.sortBy, l10n),
            detail: bkDirectionLabel(_vm.sortBy, _vm.sortDirection, l10n),
            onTap: () => showLibrarySortPanel(context, _vm),
          ),
          PhonePill(
            icon: Icons.filter_list,
            label: l10n.libraryFilter,
            detail: filterCount > 0 ? '$filterCount' : null,
            selected: filterCount > 0,
            onTap: _showBkFilterPanel,
          ),
          if (filterCount > 0)
            PhonePill(
              icon: Icons.cancel_outlined,
              label: l10n.libraryClearFilters,
              onTap: () => unawaited(_vm.clearFilters()),
            ),
          if (_vm.shuffleType != null)
            PhonePill(
              icon: Icons.shuffle,
              label: l10n.shuffle,
              onTap: () => unawaited(_shuffle()),
            ),
        ] else
          PhonePill(
            icon: Icons.photo_size_select_large,
            label: l10n.posterSize,
            onTap: _showPosterSizeDialog,
          ),
        if (_vm.isPlaylistBrowse)
          PhonePill(
            icon: Icons.tune,
            label: l10n.display,
            onTap: () => _showSettingsDialog(context),
          ),
      ],
    );
  }

  /// Phones and desktops keep their library header, under the tabs.
  Widget _withFavoriteTabs(Widget page) => Builder(
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: _buildFavoriteTabs(context),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: page,
          ),
        ),
      ],
    ),
  );

  /// TV draws BK's library page; the settings preview keeps the style it
  /// previews.
  bool get _usesBkTvLayout => _usesBkTvLayoutFor(widget);

  static bool _usesBkTvLayoutFor(LibraryBrowseScreen widget) =>
      PlatformDetection.isTV && widget.previewStyle == null;

  /// BK's page: the top bar, the Sort and Filter pills under it, then the
  /// grid, with the letters at its right when it's sorted by title.
  Widget _buildBkTvContent(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onOpenPage = widget.onOpenPage;
    final controls = _vm.canSort
        ? LibraryBkControls(
            vm: _vm,
            firstFocusNode: _bkFirstPillFocus,
            onSort: () => showLibrarySortPanel(
              context,
              _vm,
            ).whenComplete(_restoreGridFocusAfterDialog),
            onFilter: _showBkFilterPanel,
            onClearFilters: _vm.clearFilters,
            onShuffle: _vm.shuffleType == null ? null : _shuffle,
            onUp: widget.favoriteTabs
                ? _tabsFocusNode.requestFocus
                : NavigationLayout.focusNavbar,
            onDown: _focusDockedGrid,
          )
        // The collections list keeps the server's order, so only the poster
        // size is left to change.
        : LibraryBkPill(
            focusNode: _bkFirstPillFocus,
            icon: Icons.photo_size_select_large,
            label: l10n.posterSize,
            onTap: _showPosterSizeDialog,
            onUp: NavigationLayout.focusNavbar,
            onDown: _focusDockedGrid,
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            _horizontalPadding,
            (NavigationLayout.positionNotifier.value == NavbarPosition.top
                    ? TopToolbar.heightFor(context)
                    : 0) +
                6,
            _horizontalPadding,
            2,
          ),
          child: widget.favoriteTabs
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The strip insets its pills by 4, so this lines them up
                    // with Sort below.
                    Transform.translate(
                      offset: const Offset(-4, 0),
                      child: _buildFavoriteTabs(context),
                    ),
                    const SizedBox(height: 6),
                    controls,
                  ],
                )
              : onOpenPage == null
              ? controls
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 28,
                    children: [
                      LibraryPageButtons(
                        open: LibraryPageView.browse,
                        onOpen: onOpenPage,
                        onUp: NavigationLayout.focusNavbar,
                        onDown: _focusDockedGrid,
                      ),
                      controls,
                    ],
                  ),
                ),
        ),
        Expanded(child: _buildGridArea(context)),
      ],
    );
  }

  Widget _buildFavoriteTabs(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SlidingPillTabs(
      labels: [for (final tab in FavoritesTab.values) tab.label(l10n)],
      selectedIndex: _tab.index,
      onChanged: _selectTab,
      focusNode: _tabsFocusNode,
      onExitLeft: NavigationLayout.positionNotifier.value == NavbarPosition.left
          ? NavigationLayout.focusNavbar
          : null,
      onVerticalNavigation: (isUp) {
        if (!PlatformDetection.isTV) return false;
        if (isUp) {
          NavigationLayout.focusNavbar();
        } else {
          _bkFirstPillFocus.requestFocus();
        }
        return true;
      },
    );
  }

  void _showBkFilterPanel() {
    showLibraryFilterPanel(
      context,
      _vm,
      posterSizeLabel: _posterSizeLabel(
        _vm.posterSize,
        AppLocalizations.of(context),
      ),
      onPosterSize: () => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showPosterSizeDialog();
      }),
    ).whenComplete(_restoreGridFocusAfterDialog);
  }

  Widget _blurredImage(String imageUrl, double blur) {
    final sigma = blur > 0 ? GlassSettings.decorativeSigma(blur) : 0.0;
    final blurred = sigma > 0;
    final image = OfflineAwareImage(
      imageUrl: imageUrl,
      fit: BoxFit.cover,
      fadeInDuration: Duration.zero,
      memCacheWidth: blurred
          ? BackgroundService.backdropBlurredDecodeWidth
          : BackgroundService.backdropMaxWidth,
      priority: ImageFetchPriority.high,
      errorWidget: (_, _, _) => const SizedBox.shrink(),
    );
    if (!blurred) return image;
    return RepaintBoundary(
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: TileMode.decal,
        ),
        child: image,
      ),
    );
  }

  void _showPosterSizeDialog() {
    final l10n = AppLocalizations.of(context);
    showLibraryPosterSizePanel(
      context,
      title: l10n.posterSize,
      selected: _vm.posterSize,
      labelFor: (size) => _posterSizeLabel(size, l10n),
      onPick: _vm.setPosterSize,
    ).whenComplete(_restoreGridFocusAfterDialog);
  }

  /// The chevrons drive [_scrollController], which only runs horizontally for
  /// the plain horizontal grid. Grouped rows keep the controller on a
  /// vertical list, so pointing left and right at it there
  /// would scroll the page up and down instead.
  bool get _horizontalGridIsScrollable =>
      _vm.scrollDirection == LibraryScrollDirection.horizontal &&
      !(_vm.isPlaylistBrowse && _vm.groupByType);

  static String _playlistSectionTitle(AppLocalizations l10n, String key) =>
      switch (key) {
        'Video' => l10n.videoPlaylistsSection,
        'MusicVideo' => l10n.musicVideoPlaylistsSection,
        'Audio' => l10n.audioPlaylistsSection,
        'AudioBook' => l10n.audiobookPlaylistsSection,
        'Book' => l10n.bookPlaylistsSection,
        'Photo' => l10n.photoPlaylistsSection,
        _ => l10n.mixedPlaylistsSection,
      };

  void _nudgeHorizontalGrid(double delta) {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    _scrollController.animateTo(
      (_scrollController.offset + delta).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  Widget _buildBody() {
    final showHorizChevrons =
        _horizontalGridIsScrollable &&
        _vm.state != LibraryBrowseState.error &&
        PlatformDetection.useDesktopUi &&
        !PlatformDetection.isTV;
    return Column(
      children: [
        if (showHorizChevrons)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: _horizontalPadding),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  descendantsAreFocusable: false,
                  child: IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => _nudgeHorizontalGrid(-_kChevronScrollStep),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  descendantsAreFocusable: false,
                  child: IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => _nudgeHorizontalGrid(_kChevronScrollStep),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: switch (_vm.state) {
            LibraryBrowseState.loading when _vm.items.isEmpty => SlowConnection(
              loading: true,
              retryFocusNode: _retryFocus,
              onShown: _focusRetryAfterFailure,
              onUp: _bkFirstPillFocus.requestFocus,
              onRetry: () {
                if (_usesBkTvLayout) _bkFirstPillFocus.requestFocus();
                unawaited(_vm.load());
              },
              child: SkeletonLibraryGrid(
                cardWidth: _cardWidth(),
                aspectRatio: _gridBaseAspectRatio(),
                isHorizontal:
                    _vm.scrollDirection == LibraryScrollDirection.horizontal,
                minColumns: _minColumns(MediaQuery.sizeOf(context).width),
                sidePadding: _usesPhoneLayout ? 16 : null,
              ),
            ),
            LibraryBrowseState.error when _usesBkTvLayout => LibraryLoadFailed(
              error: _vm.error!,
              retryFocusNode: _retryFocus,
              onRetry: () {
                // The button goes away with the error, so focus moves first.
                _bkFirstPillFocus.requestFocus();
                unawaited(_vm.load());
              },
              onUp: _bkFirstPillFocus.requestFocus,
              onRight: _showsLetterRail ? _letterRailFocus.requestFocus : null,
            ),
            LibraryBrowseState.error => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _vm.isNetworkError
                          ? AppLocalizations.of(context).unableToConnectToServer
                          : describeError(_vm.error!, AppLocalizations.of(context)),
                      style: TextStyle(
                        color: _vm.isBookLibrary ? const Color(0xFFF4E6D5) : Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(onPressed: _vm.load, child: Text(AppLocalizations.of(context).retry)),
                  ],
                ),
              ),
            // A reload keeps the old cards up until the new ones arrive.
            LibraryBrowseState.loading || LibraryBrowseState.ready =>
              _buildGrid(),
          },
        ),
      ],
    );
  }

  /// A search still reading the rest of the library may find something yet,
  /// so it shows a spinner until it has looked everywhere.
  Widget _buildNothingFound() => _usesBkTvLayout
      ? _buildBkNothingFound()
      : _usesPhoneLayout && _vm.isNarrowed && !_phoneSearching
      ? _buildPhoneNothingFound()
      : Center(
          child: _vm.searchFilling
              ? EmbxSpinner()
              : Text(
                  _vm.favoritesOnly && !_vm.hasActiveFilters
                      ? AppLocalizations.of(context).noFavoritesYet
                      : AppLocalizations.of(context).noItemsFound,
                  style: const TextStyle(color: Colors.white70),
                ),
        );

  Widget _buildPhoneNothingFound() {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Text(
            l10n.libraryNoMatches,
            textAlign: TextAlign.center,
            style: TextStyle(color: PhoneDetail.soft, fontSize: 16),
          ),
          PhonePill(
            icon: Icons.cancel_outlined,
            label: l10n.libraryClearFilters,
            onTap: () => unawaited(_vm.clearFilters()),
          ),
        ],
      ),
    );
  }

  /// BK's empty library: why there is nothing, and the way out of it when
  /// that's the filters.
  Widget _buildBkNothingFound() {
    final l10n = AppLocalizations.of(context);
    final narrowed = _vm.isNarrowed;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            narrowed
                ? l10n.libraryNoMatches
                : _vm.favoritesOnly
                ? l10n.noFavoritesYet
                : _vm.isFilterBrowse
                ? l10n.noItemsFound
                : l10n.libraryEmpty,
            style: TextStyle(color: Colors.white70, fontSize: tvPx(44)),
          ),
          if (narrowed) ...[
            SizedBox(height: tvPx(40)),
            LibraryBkPill(
              focusNode: _emptyClearFocus,
              icon: Icons.cancel_outlined,
              label: l10n.libraryClearFilters,
              onTap: () {
                // The button goes away with the filters, so focus moves first.
                _bkFirstPillFocus.requestFocus();
                unawaited(_vm.clearFilters());
              },
              onRight: _showsLetterRail ? _letterRailFocus.requestFocus : null,
              onUp: _bkFirstPillFocus.requestFocus,
              onDown: () {},
            ),
          ],
          SizedBox(height: tvPx(120)),
        ],
      ),
    );
  }

  Widget _buildGrid() {
    if (_vm.items.isEmpty) {
      return _buildNothingFound();
    }

    if (_vm.scrollDirection == LibraryScrollDirection.horizontal) {
      return PcRowArrows.wrap(_buildHorizontalGrid());
    }
    return PcScrollbar.wrap(
      context,
      controller: _scrollController,
      top: 4,
      page: _buildVerticalGrid(),
    );
  }

  /// Posters are three across on an upright phone, or as near to it as the
  /// poster size picked has them.
  int _minColumns(double width) {
    if (_vm.imageType == ImageType.banner) return width < 600 ? 1 : 2;
    if (!_usesPhoneLayout ||
        width >= 600 ||
        _gridBaseAspectRatio() != 2 / 3) {
      return 2;
    }
    return switch (_vm.posterSize) {
      PosterSize.small => 4,
      PosterSize.medium || PosterSize.large => 3,
      PosterSize.extraLarge || PosterSize.grandparents => 2,
    };
  }

  Widget _buildVerticalGrid() {
    final cardWidth = _cardWidth();
    final cardFocusExpansion = _prefs.get(UserPreferences.cardFocusExpansion);
    final watchedBehavior = _prefs.get(
      UserPreferences.watchedIndicatorBehavior,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        _scheduleViewportFillCheck();
        final l10n = AppLocalizations.of(context);
        final isMobile = _isCompact(context);
        final gridPadding = isMobile ? 16.0 : _horizontalPadding;
        // The letters stand in this margin.
        final gridEnd = isMobile ? 16.0 : libraryPageInset;
        final spacing = cardFocusExpansion && !isMobile
            ? MediaCard.focusGap(cardWidth)
            : 12.0;
        final minClamp = _minColumns(constraints.maxWidth);
        final crossAxisCount =
            ((constraints.maxWidth - gridPadding - gridEnd + spacing) /
                    (cardWidth + spacing))
                .floor()
                .clamp(minClamp, 20);

        final cellWidth =
            (constraints.maxWidth -
                gridPadding -
                gridEnd -
                (crossAxisCount - 1) * spacing) /
            crossAxisCount;
        final ar = _gridBaseAspectRatio();
        final desktopTextScale = MediaQuery.textScalerOf(context).scale(1.0);
        final textHeight = _showCardTitles
            ? (_hasSubtitles ? 50.0 : 26.0) * desktopTextScale
            : 0.0;
        final imageHeight = cellWidth / ar;
        final cellHeight = imageHeight + textHeight;
        final childAspectRatio = cellWidth / cellHeight;
        // Artwork scales upward from the bottomCenter anchor, so reserve the full
        // upward growth in top padding and row spacing so focused cards clear
        // the filter header and previous row metadata lines.
        final upwardGrowth = cardFocusExpansion && !isMobile
            ? (imageHeight * (MediaCard.focusScale - 1))
            : 0.0;
        final baseRowSpacing = 16.0;
        final rowSpacing = baseRowSpacing + upwardGrowth;
        final baseTopPadding = _usesPhoneLayout ? 8.0 : 18.0;
        final topPadding = baseTopPadding + upwardGrowth;
        _gridGeometry = (
          perLine: crossAxisCount,
          lineExtent: cellHeight,
          lineSpacing: rowSpacing,
          leadingPad: topPadding,
        );

        final focusColor = _vm.isFilterBrowse
            ? ThemeRegistry.active.borders.focusBorder.color
            : Color(
                _prefs.get(UserPreferences.focusColor).colorValue,
              );

        // Grouping and the type checkboxes both move cards around, so focus
        // nodes key on a card's place in the full list to stay with it.
        final gridItems = _vm.visiblePlaylists;
        final indexInItems = _vm.isPlaylistBrowse
            ? <String, int>{
                for (var i = 0; i < _vm.items.length; i++) _vm.items[i].id: i,
              }
            : const <String, int>{};

        if (_vm.isPlaylistBrowse && _vm.groupByType) {
          final groupedMap = _vm.groupedPlaylists;
          final groupEntries = groupedMap.entries.toList();
          final sectionLengths = [
            for (final entry in groupEntries) entry.value.length,
          ];
          final slivers = <Widget>[];

          for (var s = 0; s < groupEntries.length; s++) {
            final categoryKey = groupEntries[s].key;
            final categoryItems = groupEntries[s].value;

            final categoryTitle = _playlistSectionTitle(l10n, categoryKey);

            slivers.add(
              SliverPadding(
                padding: EdgeInsets.fromLTRB(gridPadding, 16, gridEnd, 8),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    categoryTitle,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppColorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            );

            slivers.add(
              SliverPadding(
                padding: EdgeInsets.fromLTRB(gridPadding, topPadding, gridEnd, 16),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    mainAxisSpacing: rowSpacing,
                    crossAxisSpacing: spacing,
                    childAspectRatio: childAspectRatio,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final item = categoryItems[index];
                      final itemAspectRatio = _itemAspectRatio(item);

                      GridSectionCell? cell({required bool down}) =>
                          gridSectionTarget(
                            sectionLengths: sectionLengths,
                            crossAxisCount: crossAxisCount,
                            section: s,
                            index: index,
                            down: down,
                          );
                      VoidCallback? focusCell(GridSectionCell? target) {
                        if (target == null) return null;
                        final cards = groupEntries[target.section].value;
                        final node = indexInItems[cards[target.index].id];
                        if (node == null) return null;
                        return () => getGridItemFocusNode(node).requestFocus();
                      }

                      final upCell = cell(down: false);
                      final onTvUp = upCell == null
                          ? _focusAboveGrid
                          : focusCell(upCell);
                      // Nothing below leaves the bottom edge to the pagination
                      // the card falls through to.
                      final onTvDown = focusCell(cell(down: true));

                      return _buildGridCard(
                        item: item,
                        index: indexInItems[item.id] ?? index,
                        positionInSection: index,
                        sectionCount: categoryItems.length,
                        crossAxisCount: crossAxisCount,
                        cellWidth: cellWidth,
                        itemAspectRatio: itemAspectRatio,
                        focusColor: focusColor,
                        watchedBehavior: watchedBehavior,
                        isMobile: isMobile,
                        onTvUp: onTvUp,
                        onTvDown: onTvDown,
                      );
                    },
                    childCount: categoryItems.length,
                  ),
                ),
              ),
            );
          }

          if (_vm.loadingMore) {
            slivers.add(
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: EmbxSpinner(),
                  ),
                ),
              ),
            );
          }
          if (_usesDockedBar) {
            slivers.add(
              SliverToBoxAdapter(child: SizedBox(height: _gridBottomPadding(0))),
            );
          }

          return CustomScrollView(
            controller: _scrollController,
            scrollCacheExtent: _gridScrollCacheExtent(
              cellExtent: cellHeight,
              spacing: rowSpacing,
            ),
            slivers: slivers,
          );
        }

        return CustomScrollView(
          controller: _scrollController,
          scrollCacheExtent: _gridScrollCacheExtent(
            cellExtent: cellHeight,
            spacing: rowSpacing,
          ),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                gridPadding,
                topPadding,
                gridEnd,
                _gridBottomPadding(math.max(16.0, upwardGrowth)),
              ),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  mainAxisSpacing: rowSpacing,
                  crossAxisSpacing: spacing,
                  childAspectRatio: childAspectRatio,
                ),
                delegate: SliverChildBuilderDelegate((context, index) {
                  final item = gridItems[index];
                  final itemAspectRatio = _itemAspectRatio(item);
                  return _buildGridCard(
                    item: item,
                    index: indexInItems[item.id] ?? index,
                    positionInSection: index,
                    sectionCount: gridItems.length,
                    crossAxisCount: crossAxisCount,
                    cellWidth: cellWidth,
                    itemAspectRatio: itemAspectRatio,
                    focusColor: focusColor,
                    watchedBehavior: watchedBehavior,
                    isMobile: isMobile,
                  );
                }, childCount: gridItems.length),
              ),
            ),
            if (_vm.loadingMore)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: EmbxSpinner(),
                  ),
                ),
              ),
          ],
        );

      },
    );
  }

  /// The alphabet bar sits directly above the grid, so it takes focus from the
  /// top row, and the header button covers a page that shows no bar. Nothing
  /// sits above the grid in Docked, so the panel takes it there.
  void _focusAboveGrid() {
    if (_usesDockedPanel) {
      _focusDockedPanel();
    } else if (_alphabetBarShown) {
      _allLetterFocusNode.requestFocus();
    } else if (_usesBkTvLayout) {
      _bkFirstPillFocus.requestFocus();
    } else {
      _homeButtonFocusNode.requestFocus();
    }
  }

  /// [index] keys the focus node and is the card's place in the full item list,
  /// so it stays put as more pages arrive. [positionInSection] and
  /// [sectionCount] describe the grid it's drawn in, which is one category once
  /// the playlists page groups by type.
  ///
  /// [paginateOnEdge] is false for sections that already hold every item they
  /// will ever hold, so the edge keys stay free to move focus instead of being
  /// swallowed by a fetch that has nothing left to fetch.
  Widget _buildGridCard({
    required AggregatedItem item,
    required int index,
    required int positionInSection,
    required int sectionCount,
    required int crossAxisCount,
    required double cellWidth,
    required double itemAspectRatio,
    required Color focusColor,
    required WatchedIndicatorBehavior watchedBehavior,
    required bool isMobile,
    VoidCallback? onCardFocused,
    bool paginateOnEdge = true,
    VoidCallback? onTvUp,
    VoidCallback? onTvDown,
  }) {
    // Section headers throw off the uniform row maths in _scrollToGridRow, so a
    // grouped card asks the viewport to reveal it and needs its own context.
    // Every other grid keeps the row scrolling and skips the extra element.
    final isGrouped = _vm.isPlaylistBrowse && _vm.groupByType;

    Widget card(BuildContext? revealContext) {
      return MediaCard(
        animeMarkerItemId: item.id,
        posterBadgeItemId: item.id,
        recordingItemId: item.id,
        imageOverlays: mergedServerCountOverlays(context, item),
        title: formatInlineTitle(
          item.name,
          item.originalTitle,
          _prefs.get(UserPreferences.libraryOriginalTitleMode),
        ),
        subtitle: _cardSubtitle(item),
        showLabel: _showCardTitles,
        imageUrl: _imageUrl(item, cellWidth: cellWidth),
        width: double.infinity,
        aspectRatio: itemAspectRatio,
        isBanner: _vm.imageType == ImageType.banner,
        focusColor: focusColor,
        focusNode: getGridItemFocusNode(index),
        cardFocusExpansion: _prefs.get(UserPreferences.cardFocusExpansion),
        isPlayed: item.isPlayed,
        isFavorite: item.isFavorite,
        item: item,
        unplayedCount: item.unplayedItemCount,
        playedPercentage:
            _hideWatchProgress ? null : _displayPlayedPercentage(item),
        watchedBehavior: watchedBehavior,
        itemType: item.type,
        onFocus: isMobile
            ? null
            : () {
                _onItemFocused(item);
                if (onCardFocused != null) {
                  onCardFocused();
                } else if (revealContext == null) {
                  _scrollToGridRow(positionInSection);
                } else if (revealContext.mounted) {
                  unawaited(
                    Scrollable.ensureVisible(
                      revealContext,
                      alignment: 0.15,
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                    ),
                  );
                }
              },
        onHoverStart: isMobile ? null : () => _onItemFocused(item),
        onHoverEnd: isMobile ? null : () => _vm.setFocusedItem(null),
        onKeyEvent: (_, event) {
          final played = onCardPlayKey(context, item, event);
          if (played != KeyEventResult.ignored) return played;
          if (event.isActionable &&
              event.logicalKey.isLeftKey &&
              positionInSection % crossAxisCount == 0 &&
              _usesDockedPanel) {
            _focusDockedPanel();
            return KeyEventResult.handled;
          }
          if (PlatformDetection.isTV &&
              event.isActionable &&
              event.logicalKey.isUpKey) {
            if (onTvUp != null) {
              onTvUp();
              return KeyEventResult.handled;
            } else if (positionInSection < crossAxisCount) {
              _focusAboveGrid();
              return KeyEventResult.handled;
            }
          }
          if (PlatformDetection.isTV &&
              event.isActionable &&
              event.logicalKey.isDownKey &&
              onTvDown != null) {
            onTvDown();
            return KeyEventResult.handled;
          }
          if (event.isActionable && event.logicalKey.isRightKey) {
            // Measured against the section the card sits in, so the end of a
            // ragged last row holds focus instead of jumping to the next
            // category's first card.
            final isLastColumn =
                (positionInSection % crossAxisCount) == crossAxisCount - 1;
            final isLastInSection = positionInSection == sectionCount - 1;
            if (isLastColumn || isLastInSection) {
              // A fresh press, so holding Right stops at the row's end.
              if (_showsLetterRail && event is KeyDownEvent) {
                _letterRailFocus.requestFocus();
              }
              return KeyEventResult.handled;
            }
          }

          if (!paginateOnEdge || (!_vm.hasMore && !_vm.loadingMore)) {
            return KeyEventResult.ignored;
          }
          if (!event.isActionable || !event.logicalKey.isDownKey) {
            return KeyEventResult.ignored;
          }

          final nextRowIndex = index + crossAxisCount;
          final atBottomLoadedRow = nextRowIndex >= _vm.items.length;
          if (!atBottomLoadedRow) {
            return KeyEventResult.ignored;
          }

          _vm.loadMore();
          return KeyEventResult.handled;
        },
        onLongPress: () =>
            showContextMenu(context, item, onChanged: () => setState(() {})),
        onTap: () => _onItemTap(item),
      );
    }

    return isGrouped ? Builder(builder: card) : card(null);
  }

  Widget _buildGroupedHorizontalRows(
    Map<String, List<AggregatedItem>> categories,
  ) {
    if (categories.isEmpty) {
      return _buildNothingFound();
    }

    final cardWidth = _cardWidth() * _kGroupedRowCardScale;
    final isMobile = _isCompact(context);
    final gridPadding = isMobile ? 16.0 : _horizontalPadding;
    final ar = _gridBaseAspectRatio();
    final watchedBehavior = _prefs.get(UserPreferences.watchedIndicatorBehavior);
    final desktopTextScale = MediaQuery.textScalerOf(context).scale(1.0);
    final textHeight = _showCardTitles
        ? (_hasSubtitles ? 42.0 : 24.0) * desktopTextScale
        : 0.0;
    final rowCardHeight = cardWidth / ar + textHeight;
    final rowContainerHeight = rowCardHeight + _kGroupedRowFocusPadding;

    final focusColor = _vm.isFilterBrowse
        ? ThemeRegistry.active.borders.focusBorder.color
        : Color(_prefs.get(UserPreferences.focusColor).colorValue);

    final keys = categories.keys.toList();

    // Focus nodes are cached by index alone, so hand each row a slice of the
    // numbering wide enough for its own cards. A running total keeps the slices
    // packed and, unlike a fixed stride, can't overflow into the next row.
    final focusOffsets = List<int>.filled(keys.length, 0);
    var runningOffset = 0;
    for (var i = 0; i < keys.length; i++) {
      focusOffsets[i] = runningOffset;
      runningOffset += categories[keys[i]]!.length;
    }

    return FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: ListView.builder(
        controller: _scrollController,
        padding: EdgeInsets.only(
          top: gridPadding,
          bottom: _gridBottomPadding(gridPadding),
        ),
        itemCount: keys.length,
        itemBuilder: (context, idx) {
          final key = keys[idx];
          final catItems = categories[key]!;

          return _GroupedCategoryRow(
            categoryKey: key,
            items: catItems,
            focusIndexOffset: focusOffsets[idx],
            cardWidth: cardWidth,
            rowContainerHeight: rowContainerHeight,
            gridPadding: gridPadding,
            focusColor: focusColor,
            watchedBehavior: watchedBehavior,
            isMobile: isMobile,
            buildGridCard: _buildGridCard,
            getItemAspectRatio: _itemAspectRatio,
          );
        },
      ),
    );
  }

  Widget _buildHorizontalGrid() {
    if (_vm.isPlaylistBrowse && _vm.groupByType) {
      final l10n = AppLocalizations.of(context);
      return _buildGroupedHorizontalRows({
        for (final entry in _vm.groupedPlaylists.entries)
          _playlistSectionTitle(l10n, entry.key): entry.value,
      });
    }
    final items = _vm.visiblePlaylists;
    final cardFocusExpansion = _prefs.get(UserPreferences.cardFocusExpansion);
    final watchedBehavior = _prefs.get(UserPreferences.watchedIndicatorBehavior);
    final focusColor = Color(_prefs.get(UserPreferences.focusColor).colorValue);

    return LayoutBuilder(
      builder: (context, constraints) {
        _scheduleViewportFillCheck();
        final isMobile = _isCompact(context);
        final horizPadding = isMobile ? 16.0 : _horizontalPadding;
        final vertPadding = isMobile ? 12.0 : 20.0;
        final bottomPadding = _gridBottomPadding(vertPadding);
        final ar = _gridBaseAspectRatio();
        final desktopTextScale = MediaQuery.textScalerOf(context).scale(1.0);
        final textHeight = _showCardTitles
            ? (_hasSubtitles ? 46.0 : 30.0) * desktopTextScale
            : 0.0;

        final cellWidth = _cardWidth();
        final spacing = cardFocusExpansion && !isMobile
            ? MediaCard.focusGap(cellWidth)
            : 12.0;
        final targetImageHeight = cellWidth / ar;
        final targetCellHeight = targetImageHeight + textHeight;

        final availableHeight =
            constraints.maxHeight - vertPadding - bottomPadding;
        final rawRows = (availableHeight + spacing) / (targetCellHeight + spacing);
        final rowCount = (rawRows >= _kHorizontalRowRoundUpThreshold
                ? rawRows.round()
                : rawRows.floor())
            .clamp(1, _kMaxHorizontalRows);

        final double actualCellHeight;
        final double actualImageHeight;
        if (rowCount == 1 && targetCellHeight < availableHeight) {
          actualCellHeight = targetCellHeight;
          actualImageHeight = targetImageHeight;
        } else {
          actualCellHeight = (availableHeight - (rowCount - 1) * spacing) / rowCount;
          actualImageHeight = (actualCellHeight - textHeight).clamp(40.0, 1000.0);
        }
        final actualCellWidth = actualImageHeight * ar;
        final childAspectRatio = actualCellHeight / actualCellWidth;
        _gridGeometry = (
          perLine: rowCount,
          lineExtent: actualCellWidth,
          lineSpacing: spacing,
          leadingPad: horizPadding,
        );

        return Listener(
          onPointerSignal: (signal) {
            // A sideways notch is left to the scroll view, and passing on its
            // zero here would cut a glide short.
            if (signal is PointerScrollEvent &&
                signal.scrollDelta.dy != 0 &&
                _scrollController.hasClients) {
              _scrollController.position.pointerScroll(signal.scrollDelta.dy);
            }
          },
          child: CustomScrollView(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            scrollCacheExtent: _gridScrollCacheExtent(
              cellExtent: actualCellWidth,
              spacing: spacing,
            ),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  horizPadding, vertPadding, horizPadding, bottomPadding,
                ),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: rowCount,
                    mainAxisSpacing: spacing,
                    crossAxisSpacing: spacing,
                    childAspectRatio: childAspectRatio,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      // No childCount on this delegate, so returning null is
                      // what tells the sliver where the list ends.
                      if (index >= items.length) return null;
                      final item = items[index];
                      return MediaCard(
                        posterBadgeItemId: item.id,
                        recordingItemId: item.id,
                        imageOverlays: mergedServerCountOverlays(context, item),
                        title: formatInlineTitle(
                          item.name,
                          item.originalTitle,
                          _prefs.get(UserPreferences.libraryOriginalTitleMode),
                        ),
                        subtitle: _cardSubtitle(item),
                        showLabel: _showCardTitles,
                        imageUrl: _imageUrl(item, cellWidth: actualCellWidth),
                        width: double.infinity,
                        aspectRatio: _itemAspectRatio(item),
                        focusColor: focusColor,
                        focusNode: getGridItemFocusNode(index),
                        cardFocusExpansion: cardFocusExpansion,
                        isPlayed: item.isPlayed,
                        isFavorite: item.isFavorite,
                        item: item,
                        unplayedCount: item.unplayedItemCount,
                        playedPercentage: _hideWatchProgress
                            ? null
                            : _displayPlayedPercentage(item),
                        watchedBehavior: watchedBehavior,
                        itemType: item.type,
                        onFocus: () => _onItemFocused(item),
                        onHoverStart: () => _onItemFocused(item),
                        onHoverEnd: () => _vm.setFocusedItem(null),
                        onKeyEvent: (_, event) {
                          final played = onCardPlayKey(context, item, event);
                          if (played != KeyEventResult.ignored) return played;
                          if (event.isActionable &&
                              event.logicalKey.isLeftKey &&
                              index < rowCount &&
                              _usesDockedPanel) {
                            _focusDockedPanel();
                            return KeyEventResult.handled;
                          }
                          if (!_vm.hasMore && !_vm.loadingMore) {
                            return KeyEventResult.ignored;
                          }
                          if (!event.isActionable ||
                              !event.logicalKey.isRightKey) {
                            return KeyEventResult.ignored;
                          }
                          final col = index ~/ rowCount;
                          final isLastCol =
                              (col + 1) * rowCount >= items.length;
                          if (!isLastCol) return KeyEventResult.ignored;
                          _vm.loadMore();
                          return KeyEventResult.handled;
                        },
                        onLongPress: () => showContextMenu(
                          context,
                          item,
                          onChanged: () => setState(() {}),
                        ),
                        onTap: () => _onItemTap(item),
                      );
                    },
                    childCount: items.length,
                  ),
                ),
              ),
              if (_vm.loadingMore)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Center(
                      child: EmbxSpinner(),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  String? _cardSubtitle(AggregatedItem item) {
    // A collection is a folder of titles, so its own year and rating say
    // nothing true about what is inside.
    if (item.type == 'BoxSet') return null;
    if (item.type == 'Playlist') {
      final count = item.childCount ?? item.recursiveItemCount;
      if (count != null) {
        return AppLocalizations.of(context).itemCountLabel(count);
      }
      return null;
    }

    // An episode or season title alone doesn't say which show it's from.
    if (widget.favoriteTabs && item.type == 'Season') return item.seriesName;
    if (_showsEpisodes) {
      return [?item.seriesName, ?item.seasonEpisodeCode].join(' · ');
    }
    if (_showsPeople) return null;
    // Three across leaves no room for more.
    if (_usesPhoneLayout && const {'Movie', 'Series'}.contains(item.type)) {
      return item.productionYear?.toString();
    }

    final parts = <String>[];
    if (item.type == 'MusicAlbum') {
      if (item.artists.isNotEmpty) return item.artists.join(', ');
      if (item.albumArtists.isNotEmpty) {
        return item.albumArtists
            .map((a) => a['Name'] as String? ?? '')
            .where((n) => n.isNotEmpty)
            .join(', ');
      }
      final albumArtist = item.albumArtist;
      if (albumArtist != null && albumArtist.isNotEmpty) {
        return albumArtist;
      }
    }

    if (_vm.isNavigableFolder(item)) {
      if (item.childCount != null) {
        parts.add(
          AppLocalizations.of(context).itemCountLabel(item.childCount!),
        );
      }
      return parts.isEmpty
          ? AppLocalizations.of(context).folder
          : parts.join('  ');
    }

    if (_vm.isPlaylistBrowse) {
      final count = item.childCount ?? item.recursiveItemCount;
      if (count != null) {
        parts.add(AppLocalizations.of(context).itemCountLabel(count));
      }
      return parts.isEmpty ? null : parts.join('  ');
    }

    final useDetailed = _prefs.get(UserPreferences.useDetailedSubHeadings);
    if (!useDetailed) {
      return item.productionYear != null ? '${item.productionYear}' : null;
    }

    if (item.productionYear != null) parts.add('${item.productionYear}');
    if (item.officialRating != null) parts.add(item.officialRating!);
    final rt = item.runtime;
    if (rt != null) {
      final h = rt.inHours;
      final m = rt.inMinutes % 60;
      if (h > 0) {
        parts.add('${h}h ${m}m');
      } else {
        parts.add('${m}m');
      }
    }
    final resolution = item.videoResolution;
    if (resolution != null) parts.add('• $resolution');
    if (item.communityRating != null) {
      parts.add('★ ${item.communityRating!.toStringAsFixed(1)}');
    }
    return parts.isEmpty ? null : parts.join('  ');
  }

  void _showFilterSortDialog(BuildContext context, {String? initialSection}) {
    showFocusRestoringDialog(
      context: context,
      useRootNavigator: false,
      builder: (_) =>
          _FilterSortDialog(vm: _vm, initialSection: initialSection),
    ).whenComplete(_restoreGridFocusAfterDialog);
  }

  void _showSettingsDialog(BuildContext context) {
    showFocusRestoringDialog(
      context: context,
      useRootNavigator: false,
      builder: (_) => _SettingsDialog(vm: _vm),
    ).whenComplete(_restoreGridFocusAfterDialog);
  }

  // Sorting or filtering can rebuild the grid while the dialog is open, which
  // disposes the row the dialog restores focus to. Once the dialog is gone,
  // point focus back at a valid grid row.
  void _restoreGridFocusAfterDialog() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _restoreGridFocusIfLost();
      _focusClearIfNothingLeft();
    });
  }

  /// Puts focus back on the remembered card once the grid has rebuilt, only
  /// when the rebuild took it away. Pages keep loading in the background, and
  /// each one used to pull focus back off the pills, the letters or the top
  /// bar.
  void _restoreGridFocusIfLost() {
    if (_focusLost || _gridAreaFocusNode.hasFocus) restoreGridFocusIfNeeded();
  }

  bool get _focusLost {
    final primary = FocusManager.instance.primaryFocus;
    return primary == null ||
        primary is FocusScopeNode ||
        primary.context == null;
  }
}

class _LibraryHeader extends StatelessWidget {
  final String libraryName;
  final int totalCount;
  final AggregatedItem? focusedItem;
  final Map<String, double> focusedRatings;
  final bool enableAdditionalRatings;
  final String enabledRatings;
  final bool showLabels;
  final bool showBadges;
  final bool showMediaDetails;
  final bool alphabetApplies;
  final String letterFilter;
  final FocusNode? allLetterFocusNode;
  final bool isMusicBrowse;
  final bool showSettings;
  final VoidCallback onBack;
  final VoidCallback onSort;
  final VoidCallback onSettings;
  final ValueChanged<String> onLetterChanged;
  final FocusNode? homeFocusNode;
  final KeyEventResult Function(FocusNode, KeyEvent)? onTvSearchKey;
  final TextEditingController? searchController;
  final FocusNode? searchFocusNode;
  final ValueChanged<String>? onSearchChanged;

  const _LibraryHeader({
    required this.libraryName,
    required this.totalCount,
    this.focusedItem,
    this.focusedRatings = const {},
    this.enableAdditionalRatings = false,
    this.enabledRatings = 'tomatoes,stars',
    this.showLabels = true,
    this.showBadges = true,
    required this.showMediaDetails,
    required this.alphabetApplies,
    required this.letterFilter,
    this.allLetterFocusNode,
    this.homeFocusNode,
    this.onTvSearchKey,
    this.isMusicBrowse = false,
    this.showSettings = false,
    required this.onBack,
    required this.onSort,
    required this.onSettings,
    required this.onLetterChanged,
    this.searchController,
    this.searchFocusNode,
    this.onSearchChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = _isCompact(context);
    final desktopScale = _desktopUiScaleFactor();
    final prefs = GetIt.instance<UserPreferences>();
    final showAlpha =
        alphabetApplies && prefs.get(UserPreferences.showAlphabeticalFilters);
    // Phones draw the scrub rail along the grid instead.
    final showInlineAlpha = showAlpha && !isMobile;
    final topPad = (isMobile ? MediaQuery.of(context).padding.top : 0.0) + 8.0;
    final hPad = isMobile ? 16.0 : _horizontalPadding * desktopScale;

    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, topPad, hPad, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildTitleAndSearch(context, isMobile: isMobile, desktopScale: desktopScale),
          if (showMediaDetails && !isMobile) ...[
            const SizedBox(height: 2),
            _FocusedItemHud(
              item: focusedItem,
              ratings: focusedRatings,
              enableAdditionalRatings: enableAdditionalRatings,
              enabledRatings: enabledRatings,
              showLabels: showLabels,
              showBadges: showBadges,
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: isMobile
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              if (PlatformDetection.isTV)
                FocusableToolbarButton(
                  focusNode: homeFocusNode,
                  icon: Icons.home,
                  size: 30 * desktopScale,
                  iconSize: 20 * desktopScale,
                  unfocusedIconAlpha: 128,
                  onTap: () => context.go(Destinations.home),
                  onUpKey: _focusSearch,
                )
              else
                FocusableToolbarButton(
                  focusNode: homeFocusNode,
                  icon: Icons.arrow_back,
                  size: 30 * desktopScale,
                  iconSize: 20 * desktopScale,
                  unfocusedIconAlpha: 128,
                  onTap: onBack,
                  onUpKey: _focusSearch,
                ),
              SizedBox(width: 2 * desktopScale),
              FocusableToolbarButton(
                icon: Icons.sort,
                size: 30 * desktopScale,
                iconSize: 20 * desktopScale,
                unfocusedIconAlpha: 128,
                onTap: onSort,
                onUpKey: _focusSearch,
              ),
              if (showSettings) ...[
                SizedBox(width: 2 * desktopScale),
                FocusableToolbarButton(
                  icon: Icons.settings,
                  size: 30 * desktopScale,
                  iconSize: 20 * desktopScale,
                  unfocusedIconAlpha: 128,
                  onTap: onSettings,
                  onUpKey: _focusSearch,
                ),
              ],
              if (showInlineAlpha) ...[
                SizedBox(width: 10 * desktopScale),
                Expanded(
                  child: AlphaPickerBar(
                    onChanged: onLetterChanged,
                    allFocusNode: allLetterFocusNode,
                    onUpKey: _focusSearch,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  void _focusSearch() => searchFocusNode?.requestFocus();

  Widget _buildTitleAndSearch(
    BuildContext context, {
    required bool isMobile,
    required double desktopScale,
  }) {
    final titleWidget = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          libraryName,
          style: TextStyle(
            fontSize: 26 * desktopScale,
            fontWeight: FontWeight.w300,
            color: Colors.white,
          ),
        ),
        if (totalCount > 0) ...[
          SizedBox(width: 12 * desktopScale),
          Text(
            AppLocalizations.of(context).itemCountLabel(totalCount),
            style: TextStyle(
              fontSize: 12 * desktopScale,
              color: Colors.white.withAlpha(102),
            ),
          ),
        ],
      ],
    );

    if (searchController == null || searchFocusNode == null) {
      return Center(child: titleWidget);
    }

    if (!isMobile) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final desiredSearchWidth = 320 * desktopScale;
          final maxSearchWidth = (constraints.maxWidth - 220 * desktopScale) / 2;
          final searchWidth = (desiredSearchWidth < maxSearchWidth
                  ? desiredSearchWidth
                  : maxSearchWidth)
              .clamp(160.0, 400.0);

          return Row(
            children: [
              SizedBox(width: searchWidth),
              Expanded(child: Center(child: titleWidget)),
              SizedBox(
                width: searchWidth,
                child: LocalSearchField(
                  controller: searchController!,
                  focusNode: searchFocusNode!,
                  onChanged: onSearchChanged,
                  onTvKeyEvent: onTvSearchKey,
                ),
              ),
            ],
          );
        },
      );
    }

    return Column(
      children: [
        Center(child: titleWidget),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.center,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: LocalSearchField(
              controller: searchController!,
              focusNode: searchFocusNode!,
              onChanged: onSearchChanged,
              onTvKeyEvent: onTvSearchKey,
            ),
          ),
        ),
      ],
    );
  }
}

class _FocusedItemHud extends StatelessWidget {
  final AggregatedItem? item;
  final Map<String, double> ratings;
  final bool enableAdditionalRatings;
  final String enabledRatings;
  final bool showLabels;
  final bool showBadges;

  const _FocusedItemHud({
    this.item,
    this.ratings = const {},
    this.enableAdditionalRatings = false,
    this.enabledRatings = 'tomatoes,stars',
    this.showLabels = true,
    this.showBadges = true,
  });

  static double heightFor(bool showLabels) =>
      (showLabels ? 105.0 : 86.0) * _desktopUiScaleFactor();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: heightFor(showLabels),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: item == null
            ? const SizedBox.shrink(key: ValueKey('empty'))
            : Column(
                key: ValueKey(item!.id),
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    formatInlineTitle(
                      item!.name,
                      item!.originalTitle,
                      GetIt.instance<UserPreferences>().get(
                        UserPreferences.libraryOriginalTitleMode,
                      ),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  // The HUD's height is fixed, so these rows shrink to fit a
                  // narrow panel instead of wrapping out of it.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: _MetadataRow(item: item!),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: RatingsRow(
                      ratings: ratings,
                      communityRating: item!.communityRating,
                      criticRating: item!.criticRating,
                      personalRating: item!.personalRating,
                      enableAdditionalRatings: enableAdditionalRatings,
                      enabledRatings: enabledRatings,
                      showLabels: showLabels,
                      showBadges: showBadges,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
              ),
      ),
    );
  }
}

class _MetadataRow extends StatelessWidget {
  final AggregatedItem item;

  const _MetadataRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];

    if (item.productionYear != null) {
      children.add(_infoText('${item.productionYear}'));
    }

    if (item.type != 'Series') {
      final rt = item.runtime;
      if (rt != null) {
        final h = rt.inHours;
        final m = rt.inMinutes % 60;
        final timeStr = h > 0 ? '${h}h ${m}m' : '${m}m';
        children.add(_infoText(timeStr));
      }
    }

    if (item.type == 'Series' && item.status != null) {
      final continuing = item.status == 'Continuing';
      children.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: continuing
                ? const Color(0xFF22C55E)
                : const Color(0xFFEF4444),
            borderRadius: AppRadius.circular(4),
          ),
          child: Text(
            continuing ? 'Continuing' : 'Ended',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ),
      );
    }

    if (item.officialRating != null && item.type != 'Playlist') {
      children.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(38),
            borderRadius: AppRadius.circular(4),
          ),
          child: Text(
            item.officialRating!,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );
  }

  Widget _infoText(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: Colors.white.withAlpha(179),
      ),
    );
  }
}

class _FilterSortDialog extends StatefulWidget {
  final LibraryBrowseViewModel vm;

  /// The group to open on, the sort group when null.
  final String? initialSection;

  const _FilterSortDialog({required this.vm, this.initialSection});

  @override
  State<_FilterSortDialog> createState() => _FilterSortDialogState();
}

class _FilterSortDialogState extends State<_FilterSortDialog> {
  /// Only one group stays open at a time, and every group starts closed as a
  /// heading unless the panel was opened for one.
  late String? _expandedSection = widget.initialSection;

  /// Shorter lists are quicker to scroll through than to search.
  static const _searchableMinimum = 10;

  final _headingFocus = <String, FocusNode>{};
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.vm.addListener(_rebuild);
    unawaited(widget.vm.ensureFacetValuesLoaded());
  }

  @override
  void dispose() {
    widget.vm.removeListener(_rebuild);
    for (final node in _headingFocus.values) {
      node.dispose();
    }
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  FocusNode _headingNode(String key) =>
      _headingFocus.putIfAbsent(key, FocusNode.new);

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final isBookBrowse = vm.isBookLibrary;
    final accent = _jellyfinBlue;
    final l10n = AppLocalizations.of(context);
    final surfaceColor = AppColorScheme.surface.withValues(alpha: 0.92);
    final onSurface = AppColorScheme.onSurface;
    final dividerColor = onSurface.withValues(alpha: 0.12);
    final sectionColor = onSurface.withValues(alpha: 0.72);
    final dialogWidth = (MediaQuery.sizeOf(context).width - 32).clamp(
      280.0,
      380.0,
    );

    // Every label is read twice, once for its own row and once for the summary
    // the closed heading carries.
    String sortLabel(LibrarySortBy option) =>
        _librarySortLabel(vm, option, l10n);

    String playedLabel(PlayedStatusFilter status) =>
        _playedStatusLabel(vm, status, l10n);

    String likedLabel(LikedStatusFilter status) => switch (status) {
      LikedStatusFilter.all => l10n.all,
      LikedStatusFilter.liked => l10n.like,
      LikedStatusFilter.disliked => l10n.dislike,
    };

    String seriesLabel(SeriesStatusFilter status) => switch (status) {
      SeriesStatusFilter.all => l10n.all,
      SeriesStatusFilter.continuing => l10n.continuing,
      SeriesStatusFilter.ended => l10n.ended,
      SeriesStatusFilter.unreleased => l10n.filterUnreleased,
    };

    String featureLabel(LibraryFeatureFilter option) => switch (option) {
      LibraryFeatureFilter.subtitles => l10n.subtitles,
      LibraryFeatureFilter.trailer => l10n.filterTrailers,
      LibraryFeatureFilter.extras => l10n.filterExtras,
      LibraryFeatureFilter.themeSong => l10n.filterThemeSongs,
      LibraryFeatureFilter.themeVideo => l10n.filterThemeVideos,
    };

    String qualityLabel(LibraryVideoQualityFilter option) => switch (option) {
      LibraryVideoQualityFilter.sd => 'SD',
      LibraryVideoQualityFilter.hd => 'HD',
      LibraryVideoQualityFilter.uhd => '4K',
      LibraryVideoQualityFilter.threeD => '3D',
    };

    String? countSummary(int count) => count > 0 ? '$count' : null;

    String? selectedLibraryName() {
      final id = vm.libraryFilter;
      if (id == null) return null;
      for (final lib in vm.libraries) {
        if (lib['Id']?.toString() == id) return lib['Name'] as String?;
      }
      return null;
    }

    // The body is a callback, so a closed group builds none of its rows, which
    // matters for the facets that run to hundreds of values. The key is what
    // tracks the open group, so a translated title never closes one behind the
    // user.
    List<Widget> section({
      required String key,
      required String title,
      required String? summary,
      required List<Widget> Function() body,
    }) {
      final expanded = _expandedSection == key;
      return [
        Divider(color: dividerColor),
        _DialogExpanderTile(
          label: title,
          summary: summary,
          expanded: expanded,
          focusNode: _headingNode(key),
          onTap: () {
            _searchController.clear();
            setState(() => _expandedSection = expanded ? null : key);
          },
          sectionColor: sectionColor,
          accent: accent,
        ),
        if (expanded) ...body(),
      ];
    }

    // The tile goes away once its group is empty, so focus moves to the
    // heading first rather than being left on nothing.
    Widget clearGroupTile(String key, LibraryFilterGroup group) =>
        _DialogActionTile(
          label: l10n.clear,
          icon: Icons.filter_alt_off,
          onTap: () {
            _headingNode(key).requestFocus();
            unawaited(vm.clearFilterGroup(group));
          },
          accent: accent,
        );

    List<Widget> facetSection({
      required String key,
      required String title,
      required LibraryFilterGroup group,
      required List<String> values,
      required Set<String> selected,
      required Future<void> Function(String) onToggle,
      Map<String, String> labels = const {},
    }) {
      if (values.isEmpty) return const [];
      return section(
        key: key,
        title: title,
        summary: countSummary(values.where(selected.contains).length),
        body: () {
          final query = foldForSearch(_searchController.text.trim());
          final shown = query.isEmpty
              ? values
              : values
                    .where((v) => foldForSearch(labels[v] ?? v).contains(query))
                    .toList();
          return [
            if (selected.isNotEmpty) clearGroupTile(key, group),
            if (values.length >= _searchableMinimum)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                child: LocalSearchField(
                  controller: _searchController,
                  focusNode: _searchFocus,
                  hint: title,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            for (final value in shown)
              _DialogCheckboxTile(
                label: labels[value] ?? value,
                checked: selected.contains(value),
                onTap: () => onToggle(value),
                accent: accent,
                onSurface: onSurface,
              ),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                child: Text(
                  l10n.noResults,
                  style: TextStyle(fontSize: 15, color: sectionColor),
                ),
              ),
          ];
        },
      );
    }

    return Dialog(
      backgroundColor: surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.circular(20),
        side: ThemeRegistry.active.borders.chipBorder.copyWith(
          color: onSurface.withValues(alpha: 0.18),
        ),
      ),
      child: SizedBox(
        width: dialogWidth,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 20),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Text(
                l10n.sortAndFilter,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: onSurface,
                ),
              ),
            ),
            _DialogCheckboxTile(
              label: l10n.showAlphabeticalFilters,
              checked: GetIt.instance<UserPreferences>().get(
                UserPreferences.showAlphabeticalFilters,
              ),
              onTap: () {
                final prefs = GetIt.instance<UserPreferences>();
                final val = prefs.get(UserPreferences.showAlphabeticalFilters);
                prefs.set(UserPreferences.showAlphabeticalFilters, !val);
                setState(() {});
              },
              accent: accent,
              onSurface: onSurface,
            ),
            if (vm.canFolderView)
              _DialogCheckboxTile(
                label: l10n.libraryFolderView,
                checked: vm.folderView,
                onTap: () => vm.setFolderView(!vm.folderView),
                accent: accent,
                onSurface: onSurface,
              ),
            if (vm.canSort)
              ...section(
                key: 'sort',
                title: l10n.sortBy,
                summary: sortLabel(vm.sortBy),
                body: () => [
                  for (final option in vm.sortOptions)
                    _DialogRadioTile(
                      label: sortLabel(option),
                      selected: vm.sortBy == option,
                      trailing: vm.sortBy == option
                          ? Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: Icon(
                                vm.sortDirection == SortDirection.ascending
                                    ? Icons.arrow_upward
                                    : Icons.arrow_downward,
                                color: accent,
                                size: 18,
                              ),
                            )
                          : null,
                      onTap: () {
                        if (vm.sortBy == option) {
                          vm.toggleSortDirection();
                        } else {
                          vm.setSortBy(option);
                        }
                      },
                      accent: accent,
                      onSurface: onSurface,
                    ),
                ],
              ),
            if (vm.imageType != ImageType.banner)
              ...section(
                key: 'posterSize',
                title: l10n.posterSize,
                summary: _posterSizeLabel(vm.posterSize, l10n),
                body: () => [
                  for (final size in PosterSize.values)
                    _DialogRadioTile(
                      label: _posterSizeLabel(size, l10n),
                      selected: vm.posterSize == size,
                      onTap: () => vm.setPosterSize(size),
                      accent: accent,
                      onSurface: onSurface,
                    ),
                ],
              ),
            if (!vm.favoritesOnly)
              ...section(
                key: 'favorites',
                title: l10n.filters,
                summary: vm.favoriteFilter ? l10n.favorites : null,
                body: () => [
                  _DialogCheckboxTile(
                    label: l10n.favorites,
                    checked: vm.favoriteFilter,
                    onTap: () => vm.setFavoriteFilter(!vm.favoriteFilter),
                    accent: accent,
                    onSurface: onSurface,
                  ),
                ],
              ),
            if (!vm.isMusicBrowse)
              ...section(
                key: 'played',
                title: isBookBrowse ? l10n.readingStatus : l10n.playedStatus,
                summary: vm.playedFilter == PlayedStatusFilter.all
                    ? null
                    : playedLabel(vm.playedFilter),
                body: () => [
                  for (final status in PlayedStatusFilter.values)
                    _DialogRadioTile(
                      label: playedLabel(status),
                      selected: vm.playedFilter == status,
                      onTap: () => vm.setPlayedFilter(status),
                      accent: accent,
                      onSurface: onSurface,
                    ),
                ],
              ),
            if (vm.supportsExtraFilters)
              ...section(
                key: 'liked',
                title: l10n.personalRatingMine,
                summary: vm.likedFilter == LikedStatusFilter.all
                    ? null
                    : likedLabel(vm.likedFilter),
                body: () => [
                  for (final status in LikedStatusFilter.values)
                    _DialogRadioTile(
                      label: likedLabel(status),
                      selected: vm.likedFilter == status,
                      onTap: () => vm.setLikedFilter(status),
                      accent: accent,
                      onSurface: onSurface,
                    ),
                ],
              ),
            if (vm.isSeriesLibrary && vm.supportsExtraFilters)
              ...section(
                key: 'series',
                title: l10n.seriesStatus,
                summary: vm.seriesFilter == SeriesStatusFilter.all
                    ? null
                    : seriesLabel(vm.seriesFilter),
                body: () => [
                  for (final status in SeriesStatusFilter.values)
                    if (status != SeriesStatusFilter.unreleased ||
                        vm.supportsUnreleasedSeriesFilter)
                      _DialogRadioTile(
                        label: seriesLabel(status),
                        selected: vm.seriesFilter == status,
                        onTap: () => vm.setSeriesFilter(status),
                        accent: accent,
                        onSurface: onSurface,
                      ),
                ],
              ),
            if (vm.supportsVideoFilters) ...[
              if (vm.supportsExtraFilters)
                ...section(
                  key: 'features',
                  title: l10n.features,
                  summary: countSummary(vm.featureFilters.length),
                  body: () => [
                    if (vm.featureFilters.isNotEmpty)
                      clearGroupTile('features', LibraryFilterGroup.features),
                    for (final option in LibraryFeatureFilter.values)
                      _DialogCheckboxTile(
                        label: featureLabel(option),
                        checked: vm.featureFilters.contains(option),
                        onTap: () => vm.toggleFeatureFilter(option),
                        accent: accent,
                        onSurface: onSurface,
                      ),
                  ],
                ),
              ...section(
                key: 'quality',
                title: l10n.quality,
                summary: countSummary(vm.videoQualityFilters.length),
                body: () => [
                  if (vm.videoQualityFilters.isNotEmpty)
                    clearGroupTile('quality', LibraryFilterGroup.quality),
                  for (final option in LibraryVideoQualityFilter.values)
                    if ((option != LibraryVideoQualityFilter.uhd ||
                            vm.supportsUhdFilter) &&
                        (option != LibraryVideoQualityFilter.threeD ||
                            vm.supportsExtraFilters))
                      _DialogCheckboxTile(
                        label: qualityLabel(option),
                        checked: vm.videoQualityFilters.contains(option),
                        onTap: () => vm.toggleVideoQualityFilter(option),
                        accent: accent,
                        onSurface: onSurface,
                      ),
                ],
              ),
              if (vm.supportsExtraFilters)
                ...section(
                  key: 'source',
                  title: l10n.source,
                  summary: countSummary(vm.videoSourceFilters.length),
                  body: () => [
                    if (vm.videoSourceFilters.isNotEmpty)
                      clearGroupTile('source', LibraryFilterGroup.source),
                    for (final option in LibraryVideoSourceFilter.values)
                      _DialogCheckboxTile(
                        label: option.displayName,
                        checked: vm.videoSourceFilters.contains(option),
                        onTap: () => vm.toggleVideoSourceFilter(option),
                        accent: accent,
                        onSurface: onSurface,
                      ),
                  ],
                ),
            ],
            ...facetSection(
              key: 'genres',
              group: LibraryFilterGroup.genres,
              title: l10n.genres,
              values: vm.facetValues.genres,
              selected: vm.genreFilters,
              onToggle: vm.toggleGenreFilter,
            ),
            ...facetSection(
              key: 'ratings',
              group: LibraryFilterGroup.ratings,
              title: l10n.groupByParentalRating,
              values: vm.facetValues.officialRatings,
              selected: vm.officialRatingFilters,
              onToggle: vm.toggleOfficialRatingFilter,
            ),
            ...facetSection(
              key: 'tags',
              group: LibraryFilterGroup.tags,
              title: l10n.tags,
              values: vm.facetValues.tags,
              selected: vm.tagFilters,
              onToggle: vm.toggleTagFilter,
            ),
            ...facetSection(
              key: 'years',
              group: LibraryFilterGroup.years,
              title: l10n.years,
              values: vm.facetValues.years.map((e) => e.toString()).toList(),
              selected: vm.yearFilters,
              onToggle: vm.toggleYearFilter,
            ),
            if (vm.hasActiveFilters) ...[
              Divider(color: dividerColor),
              // Closing hands focus back to the grid. Leaving the dialog open
              // would drop the remote on a tile that just removed itself.
              _DialogActionTile(
                label: l10n.clearFilters,
                icon: Icons.filter_alt_off,
                onTap: () {
                  Navigator.of(context).pop();
                  vm.clearFilters();
                },
                accent: accent,
              ),
            ],
            if (vm.isGenreBrowse && vm.libraries.isNotEmpty)
              ...section(
                key: 'library',
                title: l10n.library,
                summary: selectedLibraryName(),
                body: () => [
                  _DialogRadioTile(
                    label: l10n.allLibraries,
                    selected: vm.libraryFilter == null,
                    onTap: () => vm.setLibraryFilter(null),
                    accent: accent,
                    onSurface: onSurface,
                  ),
                  for (final lib in vm.libraries)
                    _DialogRadioTile(
                      label: lib['Name'] as String? ?? '',
                      selected: vm.libraryFilter == lib['Id'],
                      onTap: () =>
                          vm.setLibraryFilter(lib['Id']?.toString() ?? ''),
                      accent: accent,
                      onSurface: onSurface,
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _DialogRadioTile extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailing;
  final Color? accent;
  final Color onSurface;

  const _DialogRadioTile({
    required this.label,
    required this.selected,
    required this.onTap,
    this.trailing,
    this.accent,
    required this.onSurface,
  });

  @override
  State<_DialogRadioTile> createState() => _DialogRadioTileState();
}

class _DialogRadioTileState extends State<_DialogRadioTile> with FocusStateMixin {
  @override
  Widget build(BuildContext context) {
    final effectiveAccent = widget.accent ?? AppColorScheme.accent;
    final showActive = focused || hovered;
    final color = showActive ? focusColor : widget.onSurface;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setHovered(true),
      onExit: (_) => setHovered(false),
      child: Focus(
        onFocusChange: (f) => setFocused(f),
        onKeyEvent: (_, event) {
          if (isActivateKey(event)) {
            widget.onTap();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            color: showActive ? focusColor.withValues(alpha: 0.12) : Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: AccentRing.of(
                      ThemeRegistry.active.borders.focusBorder.copyWith(
                        color: widget.selected
                            ? effectiveAccent
                            : color.withValues(alpha: 0.5),
                        width: 2,
                      ),
                    ),
                    color: widget.selected ? effectiveAccent : Colors.transparent,
                  ),
                  child: widget.selected
                      ? Center(
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: widget.onSurface,
                            ),
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: 15,
                      color: widget.selected
                          ? color
                          : color.withValues(alpha: 0.72),
                    ),
                  ),
                ),
                if (widget.trailing != null) widget.trailing!,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DialogCheckboxTile extends StatefulWidget {
  final String label;
  final bool checked;
  final VoidCallback onTap;
  final Color accent;
  final Color onSurface;

  const _DialogCheckboxTile({
    required this.label,
    required this.checked,
    required this.onTap,
    required this.accent,
    required this.onSurface,
  });

  @override
  State<_DialogCheckboxTile> createState() => _DialogCheckboxTileState();
}

class _DialogCheckboxTileState extends State<_DialogCheckboxTile> with FocusStateMixin {
  @override
  Widget build(BuildContext context) {
    final showActive = focused || hovered;
    final color = showActive ? focusColor : widget.onSurface;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setHovered(true),
      onExit: (_) => setHovered(false),
      child: Focus(
        onFocusChange: (f) => setFocused(f),
        onKeyEvent: (_, event) {
          if (isActivateKey(event)) {
            widget.onTap();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            color: showActive ? focusColor.withValues(alpha: 0.12) : Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    borderRadius: AppRadius.circular(4),
                    border: AccentRing.of(
                      ThemeRegistry.active.borders.focusBorder.copyWith(
                        color: widget.checked ? widget.accent : color.withValues(alpha: 0.5),
                        width: 2,
                      ),
                    ),
                    color: widget.checked ? widget.accent : Colors.transparent,
                  ),
                  child: widget.checked
                      ? Center(
                          child: Text(
                            '✓',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: widget.onSurface,
                            ),
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: 15,
                    color: widget.checked ? color : color.withValues(alpha: 0.72),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DialogExpanderTile extends StatefulWidget {
  final String label;
  final String? summary;
  final bool expanded;
  final FocusNode? focusNode;
  final VoidCallback onTap;
  final Color sectionColor;
  final Color accent;

  const _DialogExpanderTile({
    required this.label,
    required this.summary,
    required this.expanded,
    this.focusNode,
    required this.onTap,
    required this.sectionColor,
    required this.accent,
  });

  @override
  State<_DialogExpanderTile> createState() => _DialogExpanderTileState();
}

class _DialogExpanderTileState extends State<_DialogExpanderTile>
    with FocusStateMixin {
  @override
  Widget build(BuildContext context) {
    final showActive = focused || hovered;
    final color = showActive ? focusColor : widget.sectionColor;
    final summary = widget.summary;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setHovered(true),
      onExit: (_) => setHovered(false),
      child: Focus(
        focusNode: widget.focusNode,
        onFocusChange: (f) => setFocused(f),
        onKeyEvent: (_, event) {
          if (isActivateKey(event)) {
            widget.onTap();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            color: showActive
                ? focusColor.withValues(alpha: 0.12)
                : Colors.transparent,
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: color,
                    ),
                  ),
                ),
                // A tag or a library name can run long, so the summary takes
                // a fixed slice and the title keeps the rest.
                if (summary != null && summary.isNotEmpty)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 140),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        summary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: widget.accent,
                        ),
                      ),
                    ),
                  ),
                Icon(
                  widget.expanded ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                  color: color,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DialogActionTile extends StatefulWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color accent;

  const _DialogActionTile({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.accent,
  });

  @override
  State<_DialogActionTile> createState() => _DialogActionTileState();
}

class _DialogActionTileState extends State<_DialogActionTile>
    with FocusStateMixin {
  @override
  Widget build(BuildContext context) {
    final showActive = focused || hovered;
    final color = showActive ? focusColor : widget.accent;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setHovered(true),
      onExit: (_) => setHovered(false),
      child: Focus(
        onFocusChange: (f) => setFocused(f),
        onKeyEvent: (_, event) {
          if (isActivateKey(event)) {
            widget.onTap();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            color: showActive
                ? focusColor.withValues(alpha: 0.12)
                : Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Row(
              children: [
                Icon(widget.icon, size: 18, color: color),
                const SizedBox(width: 12),
                Text(
                  widget.label,
                  style: TextStyle(fontSize: 15, color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsDialog extends StatefulWidget {
  final LibraryBrowseViewModel vm;

  const _SettingsDialog({required this.vm});

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  @override
  void initState() {
    super.initState();
    widget.vm.addListener(_rebuild);
  }

  @override
  void dispose() {
    widget.vm.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final l10n = AppLocalizations.of(context);
    final surfaceColor = AppColorScheme.surface.withValues(alpha: 0.92);
    final onSurface = AppColorScheme.onSurface;
    final dividerColor = onSurface.withValues(alpha: 0.12);
    final sectionColor = onSurface.withValues(alpha: 0.72);
    final dialogWidth = (MediaQuery.sizeOf(context).width - 32).clamp(
      280.0,
      340.0,
    );
    return Dialog(
      backgroundColor: surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.circular(20),
        side: ThemeRegistry.active.borders.chipBorder.copyWith(
          color: onSurface.withValues(alpha: 0.18),
        ),
      ),
      child: SizedBox(
        width: dialogWidth,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 20),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Text(
                l10n.display,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: onSurface,
                ),
              ),
            ),
            Divider(color: dividerColor),
            if (vm.isPlaylistBrowse) ...[
              Divider(color: dividerColor),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
                child: Text(
                  l10n.grouping,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: sectionColor,
                  ),
                ),
              ),
              _DialogCheckboxTile(
                label: l10n.groupByType,
                checked: vm.groupByType,
                onTap: () => vm.setGroupByType(!vm.groupByType),
                accent: _jellyfinBlue,
                onSurface: onSurface,
              ),
              Divider(color: dividerColor),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
                child: Text(
                  l10n.playlistTypes,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: sectionColor,
                  ),
                ),
              ),
              for (final typeOption in [
                ('Video', l10n.playlistTypeVideo),
                ('MusicVideo', l10n.playlistTypeMusicVideo),
                ('Audio', l10n.playlistTypeAudio),
                ('AudioBook', l10n.playlistTypeAudiobook),
                ('Book', l10n.playlistTypeBook),
                ('Photo', l10n.playlistTypePhoto),
                ('Mixed', l10n.playlistTypeMixed),
              ])
                _DialogCheckboxTile(
                  label: typeOption.$2,
                  checked: vm.playlistTypeFilters.contains(typeOption.$1),
                  onTap: () => vm.togglePlaylistTypeFilter(typeOption.$1),
                  accent: _jellyfinBlue,
                  onSurface: onSurface,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GroupedCategoryRow extends StatefulWidget {
  final String categoryKey;
  final List<AggregatedItem> items;

  /// Where this row's cards start in the screen-wide focus node numbering.
  /// Nodes are cached by index alone, so every card across every category needs
  /// a distinct index or two rows end up sharing a node.
  final int focusIndexOffset;
  final double cardWidth;
  final double rowContainerHeight;
  final double gridPadding;
  final Color focusColor;
  final WatchedIndicatorBehavior watchedBehavior;
  final bool isMobile;
  final Widget Function({
    required AggregatedItem item,
    required int index,
    required int positionInSection,
    required int sectionCount,
    required int crossAxisCount,
    required double cellWidth,
    required double itemAspectRatio,
    required Color focusColor,
    required WatchedIndicatorBehavior watchedBehavior,
    required bool isMobile,
    VoidCallback? onCardFocused,
    bool paginateOnEdge,
  }) buildGridCard;
  final double Function(AggregatedItem item) getItemAspectRatio;

  const _GroupedCategoryRow({
    required this.categoryKey,
    required this.items,
    required this.focusIndexOffset,
    required this.cardWidth,
    required this.rowContainerHeight,
    required this.gridPadding,
    required this.focusColor,
    required this.watchedBehavior,
    required this.isMobile,
    required this.buildGridCard,
    required this.getItemAspectRatio,
  });

  @override
  State<_GroupedCategoryRow> createState() => _GroupedCategoryRowState();
}

class _GroupedCategoryRowState extends State<_GroupedCategoryRow> {
  late final ScrollController _horizontalController = ScrollController();

  @override
  void dispose() {
    _horizontalController.dispose();
    super.dispose();
  }

  void _scrollToItemIndex(int itemIndex) {
    if (!_horizontalController.hasClients) return;
    final itemExtent = widget.cardWidth + _kGroupedRowCardGap;
    final maxOffset = _horizontalController.position.maxScrollExtent;
    final target = (itemIndex * itemExtent).clamp(0.0, maxOffset);
    _horizontalController.animateTo(
      target,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(widget.gridPadding, 12, widget.gridPadding, 8),
          child: Row(
            children: [
              Text(
                widget.categoryKey,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '(${widget.items.length})',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white.withAlpha(128),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: widget.rowContainerHeight,
          child: ListView.builder(
            controller: _horizontalController,
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: widget.gridPadding, vertical: 12),
            itemCount: widget.items.length,
            // The row's own context is what ensureVisible below needs, so the
            // builder's is left unnamed rather than shadowing it.
            itemBuilder: (_, itemIdx) {
              final item = widget.items[itemIdx];
              final itemAspectRatio = widget.getItemAspectRatio(item);
              return Padding(
                padding: const EdgeInsets.only(right: _kGroupedRowCardGap),
                child: SizedBox(
                  width: widget.cardWidth,
                  child: widget.buildGridCard(
                    item: item,
                    index: widget.focusIndexOffset + itemIdx,
                    positionInSection: itemIdx,
                    sectionCount: widget.items.length,
                    crossAxisCount: widget.items.length,
                    cellWidth: widget.cardWidth,
                    itemAspectRatio: itemAspectRatio,
                    focusColor: widget.focusColor,
                    watchedBehavior: widget.watchedBehavior,
                    isMobile: widget.isMobile,
                    paginateOnEdge: false,
                    onCardFocused: () {
                      _scrollToItemIndex(itemIdx);
                      if (!mounted) return;
                      unawaited(
                        Scrollable.ensureVisible(
                          context,
                          alignment: 0.05,
                          duration: const Duration(milliseconds: 160),
                          curve: Curves.easeOutCubic,
                        ),
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
