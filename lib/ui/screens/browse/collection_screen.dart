import 'dart:async';

import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../data/models/aggregated_item.dart';
import '../../../data/services/clean_backdrop_service.dart';
import '../../../data/services/media_server_client_factory.dart';
import '../../../data/viewmodels/collection_view_model.dart';
import '../../../l10n/app_localizations.dart';
import '../../../preference/user_preferences.dart';
import '../../../util/artwork_request_size.dart';
import '../../../util/focus/dpad_keys.dart';
import '../../../util/platform_detection.dart';
import '../../../util/playback_time_label.dart';
import '../../../util/tv_ui_scale.dart';
import '../../../util/wheel_scroll_controller.dart';
import '../../navigation/destinations.dart';
import '../../navigation/route_lifecycle_observer.dart';
import '../../theme/focus_foreground.dart';
import '../../util/error_message.dart';
import '../../widgets/baked_gradient.dart';
import '../../widgets/focus/card_play_key.dart';
import '../../widgets/focus/context_menu_sheet.dart';
import '../../widgets/focus/hub_focus_memory.dart';
import '../../widgets/focus/locked_focus_row.dart';
import '../../widgets/focus/request_initial_focus.dart';
import '../../widgets/media_card.dart';
import '../../widgets/merged_copy_picker.dart';
import '../../widgets/navigation_layout.dart';
import '../../widgets/offline_aware_image.dart';
import '../../widgets/pc_pointed.dart';
import '../../widgets/pc_row_arrows.dart';
import '../../widgets/pc_scrollbar.dart';
import '../../widgets/top_toolbar.dart';
import '../detail/detail_backdrop.dart';
import '../detail/detail_layout_metrics.dart';
import '../detail/minimalist/widgets/embx_synopsis.dart';
import '../detail/phone/phone_detail_parts.dart';
import 'library_browse_screen.dart';

/// A collection on TV, as BK's box set page (TvBoxSetScreen.kt): artwork,
/// title, facts and description, Play on the next film to watch, then the
/// films, oldest first. Focus opens on Play, Down reaches the films and Up
/// comes back. A phone gets the same page for touch, the films in a list. A list
/// of more than [CollectionViewModel.maxFilms] opens as the library grid, and
/// so does any collection in Kids Mode or on a desktop.
class CollectionScreen extends StatefulWidget {
  const CollectionScreen({
    super.key,
    required this.collectionId,
    this.serverId,
    this.card,
  });

  final String collectionId;
  final String? serverId;

  /// The collection as the card that opened it held it.
  final AggregatedItem? card;

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

// BK's measures, in px on a 1920 wide panel; the hero is shorter so the
// films' titles and years fit under it.
double get _inset => pageSide(tvPx(100));
final _textWidth = tvPx(1000);
final _heroHeight = tvPx(500);
final _cardWidth = tvPx(260);
final _cardGap = tvPx(40);

class _CollectionScreenState extends State<CollectionScreen> with RouteAware {
  final _prefs = GetIt.instance<UserPreferences>();
  final _scroll = PlatformDetection.isPc
      ? WheelScrollController()
      : ScrollController();
  final _playFocus = FocusNode(debugLabel: 'collection_play');
  final _synopsisFocus = FocusNode(debugLabel: 'collection_synopsis');
  final _filmsRow = GlobalKey<LockedFocusRowState<AggregatedItem>>();
  bool _synopsisFocusable = false;
  CollectionViewModel? _vm;
  ModalRoute<dynamic>? _route;
  String? _artUrl;
  bool _artAsked = false;

  String get _hubKey => 'collection:${widget.collectionId}';

  @override
  void initState() {
    super.initState();
    if (!(PlatformDetection.isTV || PlatformDetection.useMobileUi) ||
        _prefs.get(UserPreferences.kidsModeEnabled)) {
      return;
    }
    HubFocusMemory.clear(_hubKey);
    _vm = CollectionViewModel(
      collectionId: widget.collectionId,
      client: GetIt.instance<MediaServerClientFactory>()
          .clientForServerOrActive(widget.serverId),
      serverId: widget.serverId,
      card: widget.card,
      withOverviews: PlatformDetection.useMobileUi,
    )..addListener(_onChanged);
    unawaited(_vm!.load());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (_vm == null || route == null || route == _route) return;
    routeLifecycleObserver.unsubscribe(this);
    _route = route;
    routeLifecycleObserver.subscribe(this, route);
  }

  @override
  void didPopNext() => unawaited(_vm?.syncUserDataIfStale());

  @override
  void dispose() {
    routeLifecycleObserver.unsubscribe(this);
    _vm?.dispose();
    _scroll.dispose();
    _playFocus.dispose();
    _synopsisFocus.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() {});
    if (_vm!.state == CollectionPageState.ready && !_artAsked) {
      _artAsked = true;
      unawaited(_loadArt(_vm!));
    }
  }

  /// TMDB's textless picture of the set, then of the next film, and the
  /// server's own only when TMDB has neither, since it can carry a rating
  /// overlay.
  Future<void> _loadArt(CollectionViewModel vm) async {
    final set = vm.collection;
    final next = vm.next;
    final tmdb = CleanBackdropService.instance;
    final apiKey = _prefs.effectiveTmdbApiKey;
    String? url;
    if (apiKey.isNotEmpty) {
      final id = set == null
          ? null
          : CleanBackdropService.tmdbIdOf(set.rawData);
      if (id != null) {
        final art = await tmdb.lookup(
          type: 'collection',
          tmdbId: id,
          apiKey: apiKey,
        );
        url = art?.backdrop;
      }
      if (url == null && next != null) {
        url = (await tmdb.forItem(next, apiKey))?.backdrop;
      }
    }
    if (!mounted) return;
    url ??= [?set, ?next]
        .where((item) => item.backdropImageTags.isNotEmpty)
        .map(
          (item) => vm.imageApi.getBackdropImageUrl(
            item.id,
            maxWidth: 1280,
            tag: item.backdropImageTags.first,
          ),
        )
        .firstOrNull;
    setState(() => _artUrl = _sizedForHero(url));
  }

  /// The picture fills two thirds of the screen, so a 1080p TV loads TMDB's
  /// 1280 wide copy rather than the original.
  String? _sizedForHero(String? url) =>
      View.of(context).physicalSize.width > 1920
      ? url
      : url?.replaceFirst('/t/p/original/', '/t/p/w1280/');

  void _openFilm(AggregatedItem film) => openPickedCopy(context, film, (copy) {
    context
        .push(
          Destinations.itemOrPhoto(
            copy.id,
            serverId: copy.serverId,
            type: copy.type,
          ),
          extra: copy,
        )
        .then((deleted) {
          if (deleted == true && mounted) unawaited(_vm?.load());
        });
  });

  void _play(AggregatedItem film) => openPickedCopy(
    context,
    film,
    (copy) => context.push(
      Destinations.item(copy.id, serverId: copy.serverId, autoPlay: true),
    ),
  );

  void _scrollTo(double offset) {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final target = offset.clamp(0.0, position.maxScrollExtent);
    if ((target - position.pixels).abs() < 1) return;
    unawaited(
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  /// The page holds still when the films already fit under the header, and
  /// otherwise moves only as far as their titles need.
  void _showFilms() {
    final films = _filmsRow.currentContext?.findRenderObject();
    if (films == null) return;
    _scrollTo(RenderAbstractViewport.of(films).getOffsetToReveal(films, 1).offset);
  }

  @override
  Widget build(BuildContext context) {
    final vm = _vm;
    if (vm == null || vm.state == CollectionPageState.large) {
      return LibraryBrowseScreen(
        libraryId: widget.collectionId,
        serverId: widget.serverId,
        includeItemTypes: const ['Movie', 'Series'],
        collectionName: vm?.collection?.name,
      );
    }
    final l10n = AppLocalizations.of(context);
    final hasFilms =
        vm.state == CollectionPageState.ready && vm.films.isNotEmpty;
    return RequestInitialFocus(
      targetNode: hasFilms || vm.state == CollectionPageState.loading
          ? _playFocus
          : null,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: NavigationLayout(
          showNavigationChrome: PlatformDetection.isPc,
          pinTopToolbar: PlatformDetection.isPc,
          // The phone's page brings its own once it's drawn.
          showBackButton:
              PlatformDetection.useMobileUi &&
              (vm.state == CollectionPageState.error ||
                  vm.state == CollectionPageState.ready && !hasFilms),
          child: switch (vm.state) {
            CollectionPageState.error => _message(
              describeError(vm.error!, l10n),
              onRetry: vm.retry,
            ),
            CollectionPageState.ready =>
              hasFilms ? _page(vm) : _message(l10n.noItemsFound),
            _ => _page(vm),
          },
        ),
      ),
    );
  }

  Widget _message(String text, {VoidCallback? onRetry}) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          text,
          style: TextStyle(
            color: AppColorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        if (onRetry != null) ...[
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onRetry,
            child: Text(AppLocalizations.of(context).retry),
          ),
        ],
      ],
    ),
  );

  Widget _page(CollectionViewModel vm) =>
      PlatformDetection.useMobileUi ? _phonePage(vm) : _tvPage(vm);

  Widget _phonePage(CollectionViewModel vm) {
    final l10n = AppLocalizations.of(context);
    final set = vm.collection;
    final next = vm.next;
    final overview = set?.overview?.trim() ?? '';
    final runtime = vm.runtime;
    final side = PhoneDetail.sideOf(context);
    return PhoneDetailPage(
      prefs: _prefs,
      artUrl: _artUrl,
      titleAt: 0.24,
      titleHeight: 46,
      trailing: set == null
          ? null
          : PhoneRoundButton(
              icon: Icons.more_horiz,
              label: l10n.spotlightMoreActions,
              onTap: () => showContextMenu(context, set),
            ),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            set?.name ?? '',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: PhoneTitle.titleStyle,
          ),
          const SizedBox(height: 10),
          PhoneFacts(
            facts: [
              ..._facts(vm),
              if (runtime != null) formatRuntimeShort(runtime),
            ],
          ),
          if (overview.isNotEmpty) ...[
            const SizedBox(height: 10),
            PhoneSynopsis(text: overview, maxLines: 3),
          ],
          if (next != null) ...[
            const SizedBox(height: 16),
            PhonePlayButton(
              label: _playLabel(vm, next),
              focusNode: _playFocus,
              onTap: () => _play(next),
            ),
          ],
          const SizedBox(height: 26),
        ],
      ),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: side - 6),
          sliver: SliverList.builder(
            itemCount: vm.films.length,
            itemBuilder: (context, index) {
              final film = vm.films[index];
              return _PhoneFilmRow(
                key: ValueKey(film.id),
                film: film,
                imageUrl: film.primaryImageTag == null
                    ? null
                    : vm.imageApi.getPrimaryImageUrl(
                        film.id,
                        maxWidth: artworkRequestWidth(
                          _PhoneFilmRow.posterWidth,
                          MediaQuery.devicePixelRatioOf(context),
                          ArtworkShape.poster,
                        ),
                        tag: film.primaryImageTag,
                      ),
                onTap: () => _openFilm(film),
                onLongPress: () => showContextMenu(context, film),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _tvPage(CollectionViewModel vm) => PcScrollbar.wrap(
    context,
    controller: _scroll,
    fades: true,
    page: _tvContent(vm),
  );

  /// What sits over the title: nothing on a TV, the top bar in a window.
  double get _heroTop => PlatformDetection.isPc
      ? TopToolbar.heightFor(context) + tvPx(20)
      : tvPx(40);

  Widget _tvContent(CollectionViewModel vm) => SingleChildScrollView(
    controller: _scroll,
    child: Stack(
      children: [
        Positioned(
          top: 0,
          right: 0,
          width: tvPx(1229),
          height: tvPx(756),
          child: _art(),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: _heroHeight),
              child: Padding(
                padding: EdgeInsets.fromLTRB(_inset, _heroTop, _inset, 0),
                child: _hero(vm),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(left: _inset),
              child: Text(
                _onlyFilms(vm)
                    ? AppLocalizations.of(context).collectionFilms
                    : AppLocalizations.of(context).titles,
                style: TextStyle(
                  color: AppColorScheme.onSurface,
                  fontSize: tvPx(42),
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SizedBox(height: tvPx(30)),
            PcRowArrows.wrap(_films(vm), below: 48),
            SizedBox(height: tvPx(PlatformDetection.isPc ? 60 : 260)),
          ],
        ),
      ],
    ),
  );

  Widget _art() => RepaintBoundary(
    child: Stack(
      fit: StackFit.expand,
      children: [
        DetailBackdropImage(url: _artUrl, prefs: _prefs, fit: false),
        const BakedGradient(
          gradient: LinearGradient(
            colors: [Colors.black, Color(0x00000000)],
            stops: [0, 0.62],
          ),
        ),
        const BakedGradient(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Colors.black, Color(0x00000000)],
            stops: [0.05, 0.65],
          ),
        ),
      ],
    ),
  );

  static bool _onlyFilms(CollectionViewModel vm) =>
      vm.films.every((film) => film.type == 'Movie');

  /// How many films, their years, and how many of them are watched.
  List<String> _facts(CollectionViewModel vm) {
    final l10n = AppLocalizations.of(context);
    final count = vm.films.length;
    final years = vm.years;
    final watched = vm.watchedCount;
    return [
      if (count > 0)
        _onlyFilms(vm)
            ? l10n.marqueeFilmCount(count)
            : l10n.shufflePickTitleCount(count),
      if (years != null)
        years.first == years.last
            ? '${years.first}'
            : '${years.first} – ${years.last}',
      if (watched > 0) l10n.collectionWatched(watched, count),
    ];
  }

  String _playLabel(CollectionViewModel vm, AggregatedItem next) {
    final l10n = AppLocalizations.of(context);
    return vm.isStarted
        ? '${l10n.continueAction} · ${next.name}'
        : l10n.playTitle(next.name);
  }

  Widget _hero(CollectionViewModel vm) {
    final next = vm.next;
    final overview = vm.collection?.overview?.trim() ?? '';
    final name = vm.collection?.name ?? '';
    final onSurface = AppColorScheme.onSurface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: _textWidth,
          child: Text(
            name.toUpperCase(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: onSurface,
              fontSize: tvPx(84),
              height: 1.05,
              letterSpacing: -1.2,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        SizedBox(height: tvPx(24)),
        if (vm.films.isNotEmpty)
          Text(
            _facts(vm).join('  ·  '),
            style: TextStyle(
              color: onSurface,
              fontSize: tvPx(30),
              fontWeight: FontWeight.w600,
            ),
          ),
        if (overview.isNotEmpty) ...[
          SizedBox(height: tvPx(20)),
          // The text lines up with the title; its highlight grows around it.
          Transform.translate(
            offset: const Offset(-EmbxSynopsis.inset, 0),
            child: SizedBox(
              width: _textWidth + EmbxSynopsis.inset * 2,
              child: EmbxSynopsis(
                preview: overview,
                fullText: overview,
                dialogTitle: name,
                maxLines: 2,
                focusNode: _synopsisFocus,
                onFocusableChanged: (focusable) {
                  if (mounted && focusable != _synopsisFocusable) {
                    setState(() => _synopsisFocusable = focusable);
                  }
                },
                onArrowDown: _playFocus.requestFocus,
                style: TextStyle(
                  color: onSurface.withValues(alpha: 0.82),
                  fontSize: tvPx(28),
                  height: 40 / 28,
                ),
              ),
            ),
          ),
        ],
        SizedBox(height: tvPx(32)),
        if (next != null)
          _PlayButton(
            focusNode: _playFocus,
            label: _playLabel(vm, next),
            onPressed: () => _play(next),
            onFocused: () => _scrollTo(0),
            onUp: _synopsisFocusable
                ? _synopsisFocus.requestFocus
                : PlatformDetection.isPc
                ? NavigationLayout.focusNavbar
                : null,
            onDown: () => _filmsRow.currentState?.requestFocusFromMemory(),
          ),
        SizedBox(height: tvPx(32)),
      ],
    );
  }

  Widget _films(CollectionViewModel vm) {
    final aspectRatio = MediaCard.aspectRatioForType('Movie');
    if (vm.films.isEmpty) {
      return SizedBox(
        height:
            detailRowRingRoom * 2 +
            MediaCard.layoutHeight(
              context,
              width: _cardWidth,
              aspectRatio: aspectRatio,
              hasSubtitle: true,
            ),
      );
    }
    final focusColor = Color(_prefs.get(UserPreferences.focusColor).colorValue);
    final watchedBehavior = _prefs.get(
      UserPreferences.watchedIndicatorBehavior,
    );
    final imageWidth = artworkRequestWidth(
      _cardWidth,
      MediaQuery.devicePixelRatioOf(context),
      ArtworkShape.poster,
    );
    return LockedFocusRow<AggregatedItem>(
      key: _filmsRow,
      items: vm.films,
      itemKey: (film, _) => film.id,
      hubKey: _hubKey,
      height:
          detailRowRingRoom * 2 +
          MediaCard.layoutHeight(
            context,
            width: _cardWidth,
            aspectRatio: aspectRatio,
            hasSubtitle: true,
          ),
      itemExtent: _cardWidth,
      itemSpacing: _cardGap,
      padding: EdgeInsets.symmetric(
        horizontal: _inset,
        vertical: detailRowRingRoom,
      ),
      clipBehavior: Clip.none,
      onFocusChange: (focused) {
        if (focused) _showFilms();
      },
      onVerticalNavigation: (isUp) {
        if (isUp) _playFocus.requestFocus();
        return true;
      },
      onItemKey: (film, event) => onCardPlayKey(context, film, event),
      onTap: (_, film) => _openFilm(film),
      onLongPress: (_, film) => showContextMenu(context, film),
      itemBuilder: (context, film, _, isFocused) => MediaCard(
        posterBadgeItemId: film.id,
        title: film.name,
        subtitle: film.productionYear?.toString(),
        imageUrl: film.primaryImageTag == null
            ? null
            : vm.imageApi.getPrimaryImageUrl(
                film.id,
                maxWidth: imageWidth,
                tag: film.primaryImageTag,
              ),
        width: _cardWidth,
        aspectRatio: aspectRatio,
        focusColor: focusColor,
        cardFocusExpansion: detailCardFocusExpansion,
        externalIsFocused: isFocused,
        item: film,
        isPlayed: film.isPlayed,
        isFavorite: film.isFavorite,
        unplayedCount: film.unplayedItemCount,
        playedPercentage: film.playedPercentage,
        watchedBehavior: watchedBehavior,
        itemType: film.type,
        onTap: () => _openFilm(film),
      ),
    );
  }
}

/// One film of a set on a phone: its poster, then its facts and description.
class _PhoneFilmRow extends StatelessWidget {
  const _PhoneFilmRow({
    super.key,
    required this.film,
    required this.imageUrl,
    required this.onTap,
    required this.onLongPress,
  });

  final AggregatedItem film;
  final String? imageUrl;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  static const posterWidth = 78.0;

  @override
  Widget build(BuildContext context) {
    final blank = ColoredBox(color: AppColorScheme.surfaceVariant);
    final runtime = film.runtime;
    final rating = film.officialRating;
    final overview = film.overview?.trim() ?? '';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: posterWidth,
                  height: posterWidth * 1.5,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (imageUrl case final url?)
                        OfflineAwareImage(
                          imageUrl: url,
                          fit: BoxFit.cover,
                          placeholder: (_, _) => blank,
                          errorWidget: (_, _, _) => blank,
                        )
                      else
                        blank,
                      if (film.isPlayed)
                        const Positioned(
                          top: 6,
                          right: 6,
                          child: PhoneWatchedMark(),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Text(
                      film.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: PhoneDetail.text,
                        fontSize: 16,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (film.productionYear case final year?) '$year',
                        if (runtime != null && runtime > Duration.zero)
                          formatRuntimeShort(runtime),
                        if (rating != null && rating.isNotEmpty) rating,
                      ].join(' · '),
                      style: TextStyle(color: PhoneDetail.faint, fontSize: 13),
                    ),
                    if (overview.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        overview,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: PhoneDetail.soft,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// BK's primary pill, in the theme's button colours.
class _PlayButton extends StatefulWidget {
  const _PlayButton({
    required this.focusNode,
    required this.label,
    required this.onPressed,
    required this.onFocused,
    required this.onDown,
    this.onUp,
  });

  final FocusNode focusNode;
  final String label;
  final VoidCallback onPressed;
  final VoidCallback onFocused;
  final VoidCallback onDown;
  final VoidCallback? onUp;

  @override
  State<_PlayButton> createState() => _PlayButtonState();
}

class _PlayButtonState extends State<_PlayButton> {
  bool _focused = false;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (isActivateKey(event) ||
        (event is KeyDownEvent && isPlayKey(event.logicalKey))) {
      widget.onPressed();
      return KeyEventResult.handled;
    }
    if (!event.isActionable || !event.logicalKey.isDirectional) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey.isDownKey) widget.onDown();
    if (event.logicalKey.isUpKey) widget.onUp?.call();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_focused, _build);

  Widget _build(bool lit) {
    final fill = lit
        ? AppColorScheme.buttonFocused
        : Colors.white.withValues(alpha: 0.12);
    final ink = lit
        ? readableOnFocusFill(fill)
        : AppColorScheme.onSurface;
    return Focus(
      focusNode: widget.focusNode,
      onFocusChange: (focused) {
        setState(() => _focused = focused);
        if (focused) widget.onFocused();
      },
      onKeyEvent: _onKey,
      child: GestureDetector(
        onTap: widget.onPressed,
        child: Semantics(
          button: true,
          child: Container(
            height: tvPx(76),
            constraints: BoxConstraints(maxWidth: _textWidth),
            padding: EdgeInsets.symmetric(horizontal: tvPx(30) + 1.2),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(999),
            ),
            // Over the button, so its size stays the same as focus comes and goes.
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: lit
                    ? AppColorScheme.accent
                    : Colors.white.withValues(alpha: 0.06),
                width: lit ? 2.4 : 1.2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.play_arrow_rounded, size: tvPx(34), color: ink),
                SizedBox(width: tvPx(12)),
                Flexible(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ink,
                      fontSize: tvPx(30),
                      fontWeight: FontWeight.w600,
                    ),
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
