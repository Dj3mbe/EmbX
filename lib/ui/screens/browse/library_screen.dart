import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:embx_design/embx_design.dart';
import 'package:playback_core/playback_core.dart';
import 'package:server_core/server_core.dart';

import '../../../data/services/row_data_source.dart';
import '../../../l10n/app_localizations.dart';
import '../../../preference/library_page_layout.dart';
import '../../../preference/user_preferences.dart';
import '../../../util/platform_detection.dart';
import '../../../util/tv_ui_scale.dart';
import '../../navigation/destinations.dart';
import '../../navigation/route_lifecycle_observer.dart';
import '../../util/error_message.dart';
import '../../widgets/navigation_layout.dart';
import '../../widgets/quick_return_wrapper.dart';
import '../../widgets/top_toolbar.dart';
import '../detail/phone/phone_detail_parts.dart';
import '../home/home_backdrop.dart';
import '../home/home_row_look.dart';
import '../home/home_row_selection.dart';
import '../home/home_screen.dart';
import 'library_bk_panels.dart';
import 'library_browse_screen.dart';
import 'library_rows_view_model.dart';
import 'phone/phone_library_header.dart';

/// A movie or TV library: its Recommended rows and its grid, with a button for
/// each at the top.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.libraryId,
    required this.collectionType,
    this.serverId,
    this.view,
  });

  final String libraryId;
  final String collectionType;
  final String? serverId;

  /// The page to open, or null for the one picked in Home Sections. Phones
  /// open on the grid.
  final LibraryPageView? view;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  late LibraryPageView _view =
      widget.view ??
      (PlatformDetection.useMobileUi
          ? LibraryPageView.browse
          : GetIt.instance<UserPreferences>()
                .libraryPage(widget.libraryId)
                .opensOn);

  void _open(LibraryPageView view) {
    if (view != _view) setState(() => _view = view);
  }

  @override
  Widget build(BuildContext context) => switch (_view) {
    LibraryPageView.recommended => _RecommendedPage(
      libraryId: widget.libraryId,
      collectionType: widget.collectionType,
      serverId: widget.serverId,
      onOpen: _open,
    ),
    LibraryPageView.browse => LibraryBrowseScreen(
      libraryId: widget.libraryId,
      serverId: widget.serverId,
      onOpenPage: _open,
    ),
  };
}

/// Home's rows, info band and backdrop, holding one library's rows.
class _RecommendedPage extends StatefulWidget {
  const _RecommendedPage({
    required this.libraryId,
    required this.collectionType,
    required this.serverId,
    required this.onOpen,
  });

  final String libraryId;
  final String collectionType;
  final String? serverId;
  final ValueChanged<LibraryPageView> onOpen;

  @override
  State<_RecommendedPage> createState() => _RecommendedPageState();
}

class _RecommendedPageState extends State<_RecommendedPage> with RouteAware {
  /// The buttons hang into the empty top of the info band. The rows give up a
  /// little room for them, and a two-line title is drawn smaller.
  static const _pageButtonsExtent = 32.0;

  final _prefs = GetIt.instance<UserPreferences>();
  final _rowsKey = GlobalKey<HomeRowListState>();
  final _pageButtonFocus = FocusNode(debugLabel: 'library_recommended');
  final _retryFocus = FocusNode(debugLabel: 'library_retry');
  bool _failed = false;
  final _hoverPaused = ValueNotifier(false);
  final _atTop = ValueNotifier(true);
  final _selection = HomeRowSelection();

  /// How far the rows have scrolled, which a phone's buttons go along with.
  final _scrolled = ValueNotifier(0.0);
  late final LibraryRowsViewModel _viewModel;
  ModalRoute<dynamic>? _observedRoute;

  String get _route =>
      Destinations.library(widget.libraryId, serverId: widget.serverId);

  @override
  void initState() {
    super.initState();
    _viewModel = LibraryRowsViewModel(
      libraryId: widget.libraryId,
      collectionType: widget.collectionType,
      dataSource: GetIt.instance<RowDataSource>(),
      prefs: _prefs,
      client: GetIt.instance<MediaServerClient>(),
    );
    _viewModel.addListener(_onRowsChanged);
    unawaited(_viewModel.load());
    if (PlatformDetection.useMobileUi) return;
    // Holds focus until the rows have a card to take it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _claimBelowTopBar();
      _pageButtonFocus.requestFocus();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == null || route == _observedRoute) return;
    if (_observedRoute != null) routeLifecycleObserver.unsubscribe(this);
    _observedRoute = route;
    routeLifecycleObserver.subscribe(this, route);
  }

  @override
  void dispose() {
    if (_observedRoute != null) routeLifecycleObserver.unsubscribe(this);
    final belowTopBar = NavigationLayout.focusDetailsPlayButtonNotifier;
    if (identical(belowTopBar.value, _pageButtonFocus)) {
      belowTopBar.value = null;
    }
    _viewModel.dispose();
    _selection.dispose();
    _hoverPaused.dispose();
    _atTop.dispose();
    _scrolled.dispose();
    _pageButtonFocus.dispose();
    _retryFocus.dispose();
    super.dispose();
  }

  void _claimBelowTopBar() =>
      NavigationLayout.focusDetailsPlayButtonNotifier.value = _pageButtonFocus;

  @override
  void didPushNext() {
    if (routeLifecycleObserver.lastPushed is! PopupRoute) _selection.cover();
  }

  @override
  void didPopNext() {
    _selection.uncover();
    if (!PlatformDetection.useMobileUi) _claimBelowTopBar();
    unawaited(_refreshWatching());
  }

  bool get _retryShown => _retryFocus.context?.mounted ?? false;

  /// The retry button stands in for the rows, so it takes the focus the page
  /// buttons were holding for them, or that went with the rows.
  void _onRowsChanged() {
    final failed = _viewModel.error != null;
    if (failed == _failed) return;
    _failed = failed;
    if (!failed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          _retryShown &&
          (_pageButtonFocus.hasFocus ||
              FocusManager.instance.primaryFocus is FocusScopeNode) &&
          (ModalRoute.of(context)?.isCurrent ?? true)) {
        _retryFocus.requestFocus();
      }
    });
  }

  void _focusBelowPageButtons() {
    if (_retryShown) {
      _retryFocus.requestFocus();
    } else {
      _rowsKey.currentState?.focusRows();
    }
  }

  Widget _buildNoRows(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = _viewModel.error;
    if (error == null) return Center(child: Text(l10n.noItemsFound));
    if (!PlatformDetection.useMobileUi) {
      return LibraryLoadFailed(
        error: error,
        retryFocusNode: _retryFocus,
        onRetry: () {
          // The button goes away with the error, so focus moves first.
          _pageButtonFocus.requestFocus();
          unawaited(_viewModel.retry());
        },
        onUp: _pageButtonFocus.requestFocus,
      );
    }
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Text(
            describeError(error, l10n),
            textAlign: TextAlign.center,
            style: TextStyle(color: PhoneDetail.soft, fontSize: 16),
          ),
          PhonePill(
            icon: Icons.refresh,
            label: l10n.retry,
            onTap: () => unawaited(_viewModel.retry()),
          ),
        ],
      ),
    );
  }

  Future<void> _refreshWatching() async {
    // Lets the way back finish, and the server hear where playback stopped.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    try {
      await GetIt.instance<PlaybackManager>().lastStopReport.timeout(
        const Duration(seconds: 2),
        onTimeout: () {},
      );
    } catch (_) {}
    if (!mounted) return;
    await _viewModel.refreshWatching();
    if (!mounted) return;
    _rowsKey.currentState?.ensureFocusAfterReturnRefresh();
  }

  HomeRowList _rows({
    required double topBarExtent,
    VoidCallback? onUpFromTop,
    bool phoneTop = false,
  }) => HomeRowList(
    key: _rowsKey,
    viewModel: _viewModel,
    mediaBarViewModel: null,
    prefs: _prefs,
    selectedItemNotifier: _selection.item,
    onItemSelected: _selection.select,
    isHoverPausedNotifier: _hoverPaused,
    isScrolledToTopNotifier: _atTop,
    hostRoute: _route,
    onUpFromTop: onUpFromTop,
    topBarExtent: topBarExtent,
    showRowSubtitles: false,
    focusMemoryPrefix: 'library_${widget.libraryId}_',
    phoneTop: phoneTop,
    emptyBuilder: _buildNoRows,
  );

  /// Home's page with the library's buttons under the crown.
  Widget _buildPhone(BuildContext context) {
    final tvMenu = NavigationLayout.showsPhoneTvMenu;
    final header = PhoneLibraryHeader(
      underTopBar: tvMenu,
      title: '',
      pills: phoneLibraryPagePills(
        AppLocalizations.of(context),
        open: LibraryPageView.recommended,
        onOpen: widget.onOpen,
      ),
    );
    final headerHeight = PhoneLibraryHeader.heightOf(context);
    final page = QuickReturnWrapper(
      isAtStart: _atTop,
      onReturn: () => _rowsKey.currentState?.returnToTop(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          NotificationListener<ScrollUpdateNotification>(
            onNotification: (scroll) {
              if (scroll.depth <= 1 && scroll.metrics.axis == Axis.vertical) {
                _scrolled.value = scroll.metrics.pixels;
              }
              return false;
            },
            child: PhoneScrollShade(
              height: 12,
              child: _rows(
                topBarExtent: PhoneDetail.isShort(context)
                    ? 0
                    : PhoneLibraryHeader.pillLine,
                phoneTop: HomeRowLook.phoneTop(_prefs.homeRowsSettings),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ValueListenableBuilder(
              valueListenable: _scrolled,
              builder: (_, offset, child) => Transform.translate(
                offset: Offset(0, -offset.clamp(0.0, headerHeight)),
                child: child,
              ),
              child: header,
            ),
          ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: AppColorScheme.background,
      body: tvMenu
          ? NavigationLayout(
              activeRoute: _route,
              showsPhoneTopBar: true,
              child: page,
            )
          : page,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (PlatformDetection.useMobileUi) return _buildPhone(context);
    final backdropStyle = _prefs.resolveHomeBackdropStyle();
    return Scaffold(
      backgroundColor: AppColorScheme.background,
      body: NavigationLayout(
        activeRoute: _route,
        pinTopToolbar: true,
        child: QuickReturnWrapper(
          isAtStart: _atTop,
          onReturn: () => _rowsKey.currentState?.returnToTop(takeFocus: true),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (backdropStyle != UserPreferences.homeBackdropOff)
                ValueListenableBuilder<String?>(
                  valueListenable: _selection.backdropUrl,
                  builder: (_, url, _) => HomeBackdrop(
                    url: url,
                    blurAmount: _prefs
                        .get(UserPreferences.browsingBackgroundBlurAmount)
                        .toDouble(),
                    style: backdropStyle,
                  ),
                ),
              HomeGradientScrim(style: backdropStyle),
              Positioned.fill(
                child: _rows(
                  topBarExtent: _pageButtonsExtent,
                  onUpFromTop: _pageButtonFocus.requestFocus,
                ),
              ),
              Positioned(
                left: pageSide(libraryPageInset),
                top: TopToolbar.heightFor(context) + 6,
                child: LibraryPageButtons(
                  open: LibraryPageView.recommended,
                  openFocusNode: _pageButtonFocus,
                  onOpen: widget.onOpen,
                  onUp: NavigationLayout.focusNavbar,
                  onDown: _focusBelowPageButtons,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
