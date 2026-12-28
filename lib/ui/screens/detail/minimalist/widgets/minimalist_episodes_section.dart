import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:embx/util/season_queue_context.dart';

import '../../../../../data/services/clean_backdrop_service.dart';
import '../../../../../data/models/aggregated_item.dart';
import '../../../../../data/models/episode_gap.dart';
import '../../../../../data/viewmodels/item_detail_view_model.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../../../preference/user_preferences.dart';
import '../../../../../util/artwork_request_size.dart';
import '../../../../../util/overview_text.dart';
import '../../../../navigation/destinations.dart';
import '../../../../widgets/focus/context_menu_sheet.dart';
import '../../../../widgets/focus/hub_focus_memory.dart';
import '../../../../../util/focus/scroll_utils.dart';
import '../../../../widgets/focus/locked_focus_row.dart';
import '../../../../widgets/scroll_edge_arrows.dart';
import '../../../../widgets/sliding_pill_tabs.dart';
import '../../detail_episode_images.dart';
import '../../detail_layout_metrics.dart';
import '../../phone/phone_detail_parts.dart';
import '../../phone/phone_episode_row.dart';
import '../../play_item_on_screen.dart';
import 'minimalist_episode_card.dart';
import 'episode_gap_card.dart';

/// The gap between the season tabs and the rail under them.
const double _kTabsToRail = 18;

/// Season tabs over a rail of episodes, and nothing else.
///
/// The flow is one way on purpose: a tab picks the season and the rail follows.
class MinimalistEpisodesSection extends StatefulWidget {
  final ItemDetailViewModel viewModel;
  final UserPreferences prefs;

  /// Which shape of rail to draw. The layout around it has already decided,
  /// so the section takes the answer rather than asking again.
  final bool landscape;

  /// The height the section is sized to, when whatever holds it has a fixed
  /// amount to give. The still is what shrinks to make room for the title,
  /// since the buttons above it aren't negotiable. The descriptions come on
  /// top of it unless [fixedHeight] says it's a ceiling.
  final double? maxHeight;

  /// Whether [maxHeight] is a hard ceiling. A page that scrolls lets the rail
  /// grow by the descriptions, while a fixed screen drops them when they
  /// don't fit.
  final bool fixedHeight;

  /// Whether the cards carry each episode's description, runtime and
  /// progress. Minimalist leaves them off unless the viewer turns them on,
  /// while the styles that borrow this rail always show them.
  final bool details;

  /// Whatever sits at the top of this section, which is the season tabs when
  /// there are seasons to choose between and the episode rail when there are
  /// not. Coming down from the play button aims at this, so it has to belong
  /// to a widget that's actually on screen.
  final FocusNode? episodesFocusNode;

  /// Where the page's focus starts. A page opened for one episode moves on
  /// from it to that episode.
  final FocusNode? entryFocusNode;

  /// Up out of the section, usually back to the play button.
  final bool Function(bool isUp)? onVerticalNavigation;

  /// Left off the first tab or the first episode, for a layout that has
  /// something to its left.
  final VoidCallback? onLeftEdge;

  /// EmbX's look: separate season pills, and cards that carry the season and
  /// episode, the date and the runtime under the still.
  final bool embx;

  /// Draws a sliver for a phone's page in place of the rail: the season
  /// pills over the season's episodes in a list.
  final bool phone;

  const MinimalistEpisodesSection({
    super.key,
    required this.viewModel,
    required this.prefs,
    required this.landscape,
    this.maxHeight,
    this.fixedHeight = false,
    this.details = false,
    this.episodesFocusNode,
    this.entryFocusNode,
    this.onVerticalNavigation,
    this.onLeftEdge,
    this.embx = false,
    this.phone = false,
  });

  @override
  State<MinimalistEpisodesSection> createState() =>
      _MinimalistEpisodesSectionState();
}

class _MinimalistEpisodesSectionState extends State<MinimalistEpisodesSection> {
  final _railKey = GlobalKey<LockedFocusRowState<EpisodeRailEntry>>();
  final _railController = ScrollController();
  int? _selectedSeason;
  Timer? _browseTimer;
  bool _loadStarted = false;
  bool _startedOnEpisode = false;

  /// The season the rail opened on its start episode in. Kept, so a next up
  /// that moves on (an episode marked watched) doesn't switch the season
  /// under the viewer.
  int? _openedIn;

  /// The order last drawn, to open the rail afresh when it's flipped.
  bool? _drawnNewestFirst;

  /// Set by a flip to newest first, which starts at the newest episode rather
  /// than where the viewer once left the rail.
  bool _toNewest = false;

  /// One card and the gap after it, from the last layout.
  double _railStride = 0;

  ItemDetailViewModel get _vm => widget.viewModel;
  bool get _isSeries => _vm.item?.type == 'Series';
  bool get _isSeason => _vm.item?.type == 'Season';
  bool get _isEpisode => _vm.item?.type == 'Episode';

  /// The episode the rail opens on: the page's own, or on a series the one
  /// up next.
  AggregatedItem? get _startEpisode =>
      _isEpisode ? _vm.item : _vm.playEpisode;

  bool get _newestFirst => widget.embx && _vm.newestFirst;

  @override
  void initState() {
    super.initState();
    _beginEpisodesLoad();
    if (_arrival != null) _watchEntry();
  }

  @override
  void dispose() {
    _browseTimer?.cancel();
    _entry?.removeListener(_onEntryFocus);
    _railController.dispose();
    super.dispose();
  }

  /// A Season already carries its own episodes. A Series, or one episode of
  /// one, has to ask for every season's worth, once, so the tabs can filter a
  /// list that's already here.
  void _beginEpisodesLoad() {
    if (_loadStarted || !(_isSeries || _isEpisode)) return;
    _loadStarted = true;
    final viewModel = _vm;
    if (viewModel.seriesEpisodes.isNotEmpty) return;
    unawaited(
      viewModel
          .loadAllSeriesEpisodes(seasonFirst: widget.embx && !widget.phone)
          .whenComplete(() {
            if (!mounted || !identical(_vm, viewModel)) return;
            setState(() {});
          }),
    );
  }

  List<AggregatedItem> get _allEpisodes => _isSeason
      ? _vm.episodes
      : _onSeasonAhead
      ? _vm.seasonAhead
      : _vm.seriesEpisodes;

  /// A long show's rail is drawn from the season up next alone, while the
  /// rest of its episodes are on their way.
  bool get _onSeasonAhead =>
      widget.embx && !widget.phone && _isSeries && _vm.seasonAhead.isNotEmpty;

  bool _drewSeasonAhead = false;

  /// The tabs under [_onSeasonAhead], from the show's seasons: a season's
  /// episodes come with the whole list.
  List<int> get _seasonsAhead => {
    for (final season in _vm.seasons)
      if (season.childCount != 0) ?season.indexNumber,
    ?_vm.seasonAhead.first.parentIndexNumber,
  }.toList()..sort();

  /// The whole list takes over from the season up next. The rail stays on the
  /// card it was on, and a season picked meanwhile gets its episodes.
  void _followWholeList() {
    final ahead = _onSeasonAhead;
    final landed = _drewSeasonAhead && !ahead;
    _drewSeasonAhead = ahead;
    if (!landed) return;
    final focused = _focusedKey;
    if (focused != null) return _holdFocusedCard(focused);
    final picked = _selectedSeason;
    if (picked == null) return;
    _showRememberedEpisode(picked);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _selectedSeason == picked) _vm.browseSeason(picked);
    });
  }

  List<int> _seasonNumbers(List<AggregatedItem> episodes) => episodes
      .map((episode) => episode.parentIndexNumber)
      .whereType<int>()
      .toSet()
      .toList()
    ..sort();

  String _seasonLabel(AppLocalizations l10n, int number) =>
      number == 0 ? l10n.specials : l10n.seasonNumber(number);

  /// Each season's rail remembers its own place, in each order.
  String _hubKey(int? season) =>
      'minimalist-episodes-${_vm.item?.id ?? ''}-$season'
      '${_newestFirst ? '-newest' : ''}';

  /// The rail opens again for the order just picked.
  void _followOrder() {
    final newestFirst = _newestFirst;
    final flipped =
        _drawnNewestFirst != null && _drawnNewestFirst != newestFirst;
    _drawnNewestFirst = newestFirst;
    if (!flipped) return;
    _selectedSeason = null;
    _openedIn = null;
    _startedOnEpisode = false;
    _toNewest = newestFirst;
  }

  /// Newest first, a show opens on its newest episode.
  void _startOnNewest(List<EpisodeRailEntry> rail, int? season) {
    if (_startedOnEpisode) return;
    _startedOnEpisode = true;
    _openedIn = season;
    final newest = rail.indexWhere((entry) => entry is EpisodeEntry);
    final hubKey = _hubKey(season);
    if (newest >= 0 && (_toNewest || HubFocusMemory.peek(hubKey) == null)) {
      HubFocusMemory.set(hubKey, newest);
    }
    _toNewest = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _railKey.currentState?.showFromMemory();
    });
  }

  void _selectSeason(int number) {
    if (_selectedSeason == number) return;
    setState(() => _selectedSeason = number);
    if (widget.embx && _isSeries) _vm.browseSeason(number);
    // The rail shows where Down from the tabs will land, its start unless the
    // viewer left that season's rail somewhere else, but the tabs keep focus.
    // Left and right change the season as you pass over it, so pulling focus
    // down here would strand you on the first season you touched.
    _showRememberedEpisode(number);
  }

  /// Scrolls the rail, once it's laid out, to the episode [season]'s rail
  /// will focus.
  void _showRememberedEpisode(int? season) {
    final index = HubFocusMemory.peek(_hubKey(season)) ?? 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      scrollListToIndex(
        _railController,
        index,
        itemExtent: _railStride,
        animate: false,
      );
    });
  }

  /// The episode a show's page was opened for.
  ({int season, int number})? get _arrival =>
      widget.embx && _isSeries ? _vm.arrival : null;

  /// The page's first focus, watched until the rail takes over from it.
  FocusNode? _entry;
  bool _entryFocused = false;
  bool _arrived = false;

  void _watchEntry() {
    _entry = widget.entryFocusNode?..addListener(_onEntryFocus);
    _entryFocused = _entry?.hasFocus ?? false;
  }

  void _onEntryFocus() {
    if (_entry?.hasFocus ?? false) {
      _entryFocused = true;
      if (_arrived) _focusArrival();
    } else if (_entryFocused) {
      // The viewer has moved on, so the page leaves focus with them.
      _forgetEntry();
    }
  }

  void _forgetEntry() {
    _entry?.removeListener(_onEntryFocus);
    _entry = null;
  }

  void _focusArrival() {
    _forgetEntry();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _railKey.currentState?.requestFocusFromMemory();
    });
  }

  /// Takes the rail, and focus with it, to the episode the page was opened
  /// for. One the server doesn't have comes with its season's TMDB list.
  void _startOnArrival(
    List<EpisodeRailEntry> rail,
    int? season,
    ({int season, int number}) arrival,
  ) {
    final number = arrival.number;
    final index = season != arrival.season
        ? -1
        : rail.indexWhere(
            (entry) => switch (entry) {
              EpisodeEntry(:final episode) =>
                episode.indexNumber != null &&
                    number >= episode.indexNumber! &&
                    number <= (episode.indexNumberEnd ?? episode.indexNumber!),
              GapEntry(:final gap) => gap.number == number,
              StackEntry(:final run) =>
                number >= run.first.number && number <= run.last.number,
              FoldEntry() => false,
            },
          );
    if (index < 0) {
      final waiting =
          season == arrival.season &&
          _stills.containsKey(season) &&
          _stills[season] == null;
      if (!waiting) {
        _vm.endArrival();
        _forgetEntry();
      }
      return;
    }
    _vm.endArrival();
    _startedOnEpisode = true;
    _openedIn = season;
    _arrived = true;
    HubFocusMemory.set(_hubKey(season), index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _railKey.currentState?.showFromMemory();
    });
    if (_entry?.hasFocus ?? false) _focusArrival();
  }

  /// On an episode, or a series with one up next, the rail opens on it
  /// rather than on the season's first, both where it's scrolled to and
  /// where focus lands coming down into it. Once only, and not over a place
  /// the viewer already left the rail at.
  void _startOnEpisode(List<EpisodeRailEntry> rail, int? season) {
    if (_arrival case final arrival?) {
      return _startOnArrival(rail, season, arrival);
    }
    if (_newestFirst && !_isEpisode) return _startOnNewest(rail, season);
    final start = _startEpisode;
    if (_startedOnEpisode || start == null) return;
    // Next up can arrive after the viewer has picked a season of their own.
    if (!_isEpisode && _selectedSeason != null) return;
    final current = rail.indexWhere(
      (entry) => entry is EpisodeEntry && entry.episode.id == start.id,
    );
    // Not in this list yet, while the series' episodes are still arriving.
    if (current < 0) return;
    _startedOnEpisode = true;
    _openedIn = season;
    final hubKey = _hubKey(season);
    if (current > 0 && HubFocusMemory.peek(hubKey) == null) {
      HubFocusMemory.set(hubKey, current);
    }
    // A rail built before next up arrived still holds the first episode.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _railKey.currentState?.showFromMemory();
    });
  }

  /// The arrival's season. One with nothing on the server has no tab, so the
  /// page opens as it always does.
  int? _arrivalSeasonIn(List<int> seasons) {
    final season = _arrival?.season;
    if (season == null || seasons.contains(season)) return season;
    _vm.endArrival();
    _forgetEntry();
    return null;
  }

  void _showEpisodeMenu(BuildContext context, AggregatedItem episode) {
    showContextMenu(
      context,
      episode,
      withDetails: widget.embx && _isSeries,
      onChanged: () {
        setState(() {});
        _refocusFirstUnwatched();
      },
    );
  }

  /// Long press on a season tab: the season's own menu, which carries
  /// watched and unwatched for the whole season.
  void _showSeasonMenu(BuildContext context, int number) {
    final season = _vm.seasons
        .where((s) => s.indexNumber == number)
        .firstOrNull;
    if (season == null) return;
    showContextMenu(
      context,
      season,
      onChanged: () {
        setState(() {});
        _refocusFirstUnwatched();
      },
    );
  }

  /// After something is marked watched the rail moves on to the first episode
  /// still to watch, so the next one is already under the cursor. The server's
  /// answer lands a moment after the change. Newest first has no next one to
  /// move on to, so it stays put.
  void _refocusFirstUnwatched() {
    if (_newestFirst) return;
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      final number = _selectedSeason;
      final season = _allEpisodes
          .where((e) => number == null || e.parentIndexNumber == number)
          .toList()
        ..sort(ItemDetailViewModel.compareEpisodes);
      final next = _railFor(season, number).indexWhere(
        (entry) => entry is EpisodeEntry && !entry.episode.isPlayed,
      );
      if (next < 0) return;
      HubFocusMemory.set(_hubKey(number), next);
      _railKey.currentState?.showFromMemory();
    });
  }

  // From an episode the one picked takes its page, so Back leaves the run of
  // episodes in one press.
  /// TMDB's stills by season, for a show's cards: the server's own are often
  /// missing or a title card. Null while a season is on its way.
  final _stills = <int, Map<int, TmdbEpisode>?>{};

  /// TMDB's still for [episode], or an empty address while its season is
  /// being asked for, so a card waits rather than swapping pictures.
  String? _tmdbStill(AggregatedItem episode) {
    if (!_usesTmdb) return null;
    final season = episode.parentIndexNumber;
    final number = episode.indexNumber;
    if (season == null || number == null) return null;
    if (!_stills.containsKey(season)) _askStills(season);
    if (!_stills.containsKey(season)) return null;
    final stills = _stills[season];
    return stills == null ? '' : stills[number]?.still;
  }

  bool get _usesTmdb => widget.embx && (_isSeries || _isSeason || _isEpisode);

  /// The show's TMDB id, once a season lookup has found it: its backdrop
  /// stands in on a gap card with no still.
  String? _tmdbShowId;

  /// The missing runs the viewer has unfolded, by key.
  final _unfolded = <String>{};

  /// The rail last built and its memory key, to keep focus on the same card
  /// when it changes.
  List<EpisodeRailEntry> _rail = const [];
  String _railHub = '';

  /// [episodes] (one season, in order) with the season's upcoming and missing
  /// episodes placed among them, as on BK. They come from the season lookup
  /// the cards already make, so they cost no extra call.
  List<EpisodeRailEntry> _railFor(List<AggregatedItem> episodes, int? season) {
    final rail = EpisodeRail.build(
      episodes,
      _gapsIn(episodes, season),
      _unfolded,
    );
    return _newestFirst ? rail.reversed.toList() : rail;
  }

  /// TMDB's episodes of [season] that no file in [episodes] covers. A season
  /// with nothing on the server gets none, as on BK.
  List<EpisodeGap> _gapsIn(List<AggregatedItem> episodes, int? season) {
    if (!_usesTmdb || season == null || episodes.isEmpty) return const [];
    if (!_stills.containsKey(season)) _askStills(season);
    final tmdb = _stills[season];
    if (tmdb == null || tmdb.isEmpty) return const [];
    final onServer = <int>{
      for (final e in episodes)
        if (e.indexNumber case final first?)
          for (var n = first; n <= (e.indexNumberEnd ?? first); n++) n,
    };
    return EpisodeGap.fromTmdb(season, tmdb, onServer, EpisodeGap.today());
  }

  /// A gap card's art: its TMDB still, else the show's clean backdrop the page
  /// has already looked up. A gap is never watched, so Settings' spoiler blur
  /// skips its still.
  String? _gapImage(EpisodeGap gap) {
    final hideStill = widget.prefs.get(
      UserPreferences.hideUnwatchedEpisodeImages,
    );
    if (gap.still case final still? when !hideStill) return still;
    final show = _tmdbShowId;
    if (show == null) return null;
    return CleanBackdropService.instance
        .answered(type: 'tv', tmdbId: show)
        ?.backdrop;
  }

  /// Unfolds a missing run, or folds it back. Folding from the run's end
  /// card, whose slot goes away, takes focus to the stack.
  void _toggleRun(MissingRun run, {required bool fromEnd}) {
    setState(() {
      if (!_unfolded.remove(run.key)) _unfolded.add(run.key);
    });
    if (!fromEnd) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final index = _rail.indexWhere((entry) => entry.key == run.key);
      if (mounted && index >= 0) _railKey.currentState?.requestFocusAt(index);
    });
  }

  /// Keeps the rail on the card it was on when the season's gaps land among
  /// the cards before it.
  void _holdFocusedCard(String? key) {
    if (key == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _railKey.currentState;
      if (!mounted || row == null) return;
      final index = _rail.indexWhere((entry) => entry.key == key);
      if (index < 0 || index == row.focusedIndex) return;
      if (row.hasFocusedItem) {
        row.requestFocusAt(index);
      } else {
        HubFocusMemory.set(_railHub, index);
        row.showFromMemory();
      }
    });
  }

  /// The card the rail is on, by identity.
  String? get _focusedKey {
    final index = _railKey.currentState?.focusedIndex;
    if (index == null || index < 0 || index >= _rail.length) return null;
    return _rail[index].key;
  }

  /// TMDB's score for [episode], once its season is in: the same source on
  /// every show, where the server's are often missing.
  double? _tmdbScore(AggregatedItem episode) {
    final season = episode.parentIndexNumber;
    final number = episode.indexNumber;
    if (season == null || number == null) return null;
    return _stills[season]?[number]?.score;
  }

  void _askStills(int season) {
    final page = _vm.item;
    final apiKey = widget.prefs.effectiveTmdbApiKey;
    if (page == null || apiKey.isEmpty) return;
    _stills[season] = null;
    final size = CleanBackdropService.stillSize(
      View.of(context).physicalSize.width,
    );
    _fetchStills(page, season, apiKey, size)
        .timeout(const Duration(seconds: 2), onTimeout: () => null)
        .then((stills) {
          if (!mounted) return;
          final focused = _focusedKey;
          setState(() => _stills[season] = stills ?? const {});
          _holdFocusedCard(focused);
        });
  }

  /// A season's or episode's page finds its show through the server, once.
  Future<Map<int, TmdbEpisode>?> _fetchStills(
    AggregatedItem page,
    int season,
    String apiKey,
    String size,
  ) async {
    final tmdb = CleanBackdropService.instance;
    final ref = await tmdb.refFor(page);
    if (ref == null) return null;
    _tmdbShowId = ref.id;
    return tmdb.seasonEpisodes(
      tmdbId: ref.id,
      season: season,
      apiKey: apiKey,
      size: size,
    );
  }

  /// The page follows the card the rail rests on, once moving stops, so
  /// passing over cards doesn't rebuild it at every step.
  void _browseAfterPause(EpisodeRailEntry entry) {
    _browseTimer?.cancel();
    _browseTimer = Timer(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      switch (entry) {
        case EpisodeEntry(:final episode):
          _vm.browseEpisode(episode);
        case GapEntry(:final gap):
          _vm.browseGaps([gap]);
        case StackEntry(:final run) || FoldEntry(:final run):
          _vm.browseGaps(run.gaps);
      }
    });
  }

  /// Drops the header's upcoming or missing episodes, and any about to land,
  /// when focus leaves one of their cards. True when the header was showing
  /// them.
  bool _leaveGapCard() {
    final index = _railKey.currentState?.focusedIndex;
    if (index == null || index >= _rail.length || _rail[index] is EpisodeEntry) {
      return false;
    }
    _browseTimer?.cancel();
    return _vm.leaveGaps();
  }

  /// Select on a card: an episode opens or plays, a stack unfolds and a Fold
  /// card folds its run back. A single upcoming or missing card does nothing,
  /// as on BK.
  void _select(BuildContext context, EpisodeRailEntry entry) {
    switch (entry) {
      case EpisodeEntry(:final episode):
        _openEpisode(context, episode);
      case StackEntry(:final run):
        _toggleRun(run, fromEnd: false);
      case FoldEntry(:final run, :final atEnd):
        _toggleRun(run, fromEnd: atEnd);
      case GapEntry():
        break;
    }
  }

  void _openEpisode(BuildContext context, AggregatedItem episode) {
    if (episode.id == _vm.item?.id) {
      playItemOnScreen(context);
      return;
    }
    // A show's page plays the episode, like BK's; its details are a long
    // press away.
    final play = _vm.playPicked;
    if (widget.embx && _isSeries && play != null) {
      _browseTimer?.cancel();
      _vm.browseEpisode(episode);
      unawaited(_playFromCard(play));
      return;
    }
    _openEpisodePage(context, episode);
  }

  void _openEpisodePage(BuildContext context, AggregatedItem episode) {
    if (episode.id == _vm.item?.id) return;
    final location = Destinations.item(
      episode.id,
      serverId: episode.serverId,
      seasonContext: seasonContextParam(
        contextSeasonId: _isSeason ? _vm.item?.id : null,
        episodeSeasonId: episode.seasonId,
      ),
    );
    _isEpisode ? context.pushReplacement(location) : context.push(location);
  }

  /// Focus comes back from the player to the Play button. Left on the card,
  /// it would pick the episode just watched again over the one up next.
  Future<void> _playFromCard(Future<void> Function() play) async {
    await play();
    if (!mounted || !(ModalRoute.isCurrentOf(context) ?? true)) return;
    _browseTimer?.cancel();
    widget.entryFocusNode?.requestFocus();
  }

  /// Whether the cards want their descriptions, before any ceiling has a say.
  bool get _wantsDescriptions =>
      widget.details &&
      !hidesMediaDescription(itemType: 'Episode', prefs: widget.prefs);

  /// Whether the cards carry their descriptions at [cardWidth]. Asked of the
  /// settings and the room alone, so the rail keeps its height while the
  /// episodes are still on their way.
  bool _showDescriptions(
    BuildContext context,
    double cardWidth,
    bool showTabs,
  ) {
    if (widget.embx || !_wantsDescriptions) return false;
    final budget = widget.maxHeight;
    if (!widget.fixedHeight || budget == null || !budget.isFinite) return true;
    final chrome = showTabs ? SlidingPillTabs.height + _kTabsToRail : 0.0;
    return chrome + _railHeight(context, cardWidth, description: true) <=
        budget;
  }

  /// The room under the still. Measured rather than guessed, or a larger user
  /// scale clips the second line of the title.
  double _textBlockHeight(
    BuildContext context,
    double cardWidth, {
    required bool description,
  }) => MinimalistEpisodeCard.textHeight(
    MediaQuery.textScalerOf(context),
    cardWidth,
    description: description,
    embx: widget.embx,
  );

  double _railHeight(
    BuildContext context,
    double cardWidth, {
    required bool description,
  }) =>
      cardWidth * 9 / 16 +
      _textBlockHeight(context, cardWidth, description: description);

  /// How tall the still may be, once the tabs and the text have taken their
  /// share of whatever the layout allowed.
  ///
  /// The text is reserved at the larger of the two faces, since the width it
  /// will be drawn at is the thing this is working out. Reserving the smaller
  /// one would leave the second line nowhere to go on any card wide enough to
  /// step up. With [description] the descriptions are reserved as well.
  double? _stillBudget(
    BuildContext context,
    bool showTabs, {
    required bool description,
  }) {
    final budget = widget.maxHeight;
    if (budget == null || !budget.isFinite) return null;
    final chrome = showTabs ? SlidingPillTabs.height + _kTabsToRail : 0.0;
    return budget -
        chrome -
        _textBlockHeight(context, double.infinity, description: description);
  }

  /// A rail that may grow sizes its stills from the title alone, so the
  /// descriptions add to it. A fixed one has nowhere to grow, so its stills
  /// shrink to make room for them, unless even that can't fit them.
  double _cardWidth(
    BuildContext context,
    BoxConstraints constraints,
    bool showTabs,
  ) {
    double width({required bool description}) => minimalistEpisodeCardWidth(
      constraints.maxWidth,
      landscape: widget.landscape,
      maxStillHeight: _stillBudget(
        context,
        showTabs,
        description: description,
      ),
      prefs: widget.prefs,
      descriptions: _wantsDescriptions,
    );
    if (widget.fixedHeight && _wantsDescriptions) {
      final described = width(description: true);
      if (_showDescriptions(context, described, showTabs)) return described;
    }
    return width(description: false);
  }

  /// The seasons whose earlier episodes the viewer has asked for.
  final _wholeSeasons = <int?>{};

  Widget _buildPhone(
    BuildContext context, {
    required List<int> seasons,
    required int? selected,
    required List<EpisodeRailEntry> rail,
  }) {
    final l10n = AppLocalizations.of(context);
    final current = _isEpisode ? _vm.item?.id : _vm.upNextEpisode?.id;
    final at = rail.indexWhere(
      (entry) => entry is EpisodeEntry && entry.episode.id == current,
    );
    // Kept once the page has opened on it, so a next up that moves on doesn't
    // switch the season under the viewer.
    if (at >= 0) _openedIn ??= selected;
    // The list opens a row before the episode up next, as the TV's rail does,
    // with the ones before it a tap away.
    final hidden = at > 2 && !_wholeSeasons.contains(selected) ? at - 1 : 0;
    final side = PhoneDetail.sideOf(context);
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 22, bottom: 12),
            child: seasons.isEmpty
                ? Padding(
                    padding: EdgeInsets.symmetric(horizontal: side),
                    child: Text(
                      l10n.episodes,
                      style: PhoneDetail.headingStyle,
                    ),
                  )
                : PhonePillRow(
                    children: [
                      for (final season in seasons)
                        PhonePill(
                          label: _seasonLabel(l10n, season),
                          selected: season == selected,
                          onTap: () => _selectSeason(season),
                          onLongPress: () => _showSeasonMenu(context, season),
                        ),
                    ],
                  ),
          ),
        ),
        if (hidden > 0)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(side, 0, side, 12),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: PhonePill(
                  icon: Icons.expand_less_rounded,
                  label:
                      '${l10n.episodes} ${_numberOf(rail.first)}'
                      '–${_numberOf(rail[hidden - 1])}',
                  onTap: () => setState(() => _wholeSeasons.add(selected)),
                ),
              ),
            ),
          ),
        SliverPadding(
          // The row's own margin lines its still up with the page.
          padding: EdgeInsets.symmetric(horizontal: side - 6),
          sliver: SliverList.builder(
            itemCount: rail.length - hidden,
            itemBuilder: (context, index) =>
                _phoneRow(context, rail[index + hidden], current),
          ),
        ),
      ],
    );
  }

  static int _numberOf(EpisodeRailEntry entry) => switch (entry) {
    EpisodeEntry(:final episode) => episode.indexNumber ?? 0,
    GapEntry(:final gap) => gap.number,
    StackEntry(:final run) || FoldEntry(:final run) => run.last.number,
  };

  Widget _phoneRow(
    BuildContext context,
    EpisodeRailEntry entry,
    String? current,
  ) {
    final key = ValueKey(entry.key);
    if (entry is! EpisodeEntry) {
      final gap = switch (entry) {
        GapEntry(:final gap) => gap,
        StackEntry(:final run) || FoldEntry(:final run) => run.first,
        EpisodeEntry() => null,
      };
      return PhoneGapRow(
        key: key,
        entry: entry,
        imageUrl: gap == null ? null : _gapImage(gap),
        onTap: entry is GapEntry ? null : () => _select(context, entry),
      );
    }
    final episode = entry.episode;
    return PhoneEpisodeRow(
      key: key,
      episode: episode,
      isCurrent: episode.id == current,
      blurImage: hidesUnwatchedEpisodeImage(episode, widget.prefs),
      imageUrl:
          _tmdbStill(episode) ??
          minimalistEpisodeImageUrl(
            episode,
            _vm,
            prefs: widget.prefs,
            cardWidth: PhoneEpisodeRow.stillWidth,
            devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
          ),
      onTap: () => _openEpisodePage(context, episode),
      onPlay: () => _openEpisode(context, episode),
      onLongPress: () => _showEpisodeMenu(context, episode),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final all = _allEpisodes;
    _followWholeList();
    if (all.isEmpty) {
      // The card's copy may already have started the load, so the model, not
      // this widget's own call, says whether it's done.
      if (!_loadStarted ||
          _vm.seriesEpisodesLoaded ||
          _vm.seriesEpisodesFailed) {
        return widget.phone
            ? const SliverToBoxAdapter()
            : const SizedBox.shrink();
      }
      if (widget.phone) return const SliverToBoxAdapter();
      // Holds the rail's room while a show's episodes are on their way, so
      // the title and buttons above it don't jump up when they land.
      // Until the seasons are in, the show's season count says whether
      // there'll be tabs.
      final seasonCount = _vm.seasonsLoaded
          ? _vm.seasons.length
          : (_vm.item?.childCount ?? 0);
      final showTabs = seasonCount > 1;
      return LayoutBuilder(
        builder: (context, constraints) {
          final cardWidth = _cardWidth(context, constraints, showTabs);
          return SizedBox(
            height:
                (showTabs ? SlidingPillTabs.height + _kTabsToRail : 0) +
                _railHeight(
                  context,
                  cardWidth,
                  description: _showDescriptions(context, cardWidth, showTabs),
                ),
          );
        },
      );
    }

    _followOrder();
    final newestFirst = _newestFirst;
    final numbers = _onSeasonAhead ? _seasonsAhead : _seasonNumbers(all);
    final seasons = newestFirst ? numbers.reversed.toList() : numbers;
    // Landing on an episode opens its own season rather than the first one,
    // and a series opens the season of the episode up next, or its newest
    // season when that's the order.
    final arrivedIn =
        _openedIn ??
        _arrivalSeasonIn(seasons) ??
        (newestFirst && !_isEpisode
            ? null
            : _startEpisode?.parentIndexNumber);
    final fallback = arrivedIn != null && seasons.contains(arrivedIn)
        ? arrivedIn
        : (seasons.isEmpty ? null : seasons.first);
    final selected = _selectedSeason != null && seasons.contains(_selectedSeason)
        ? _selectedSeason!
        : fallback;
    _vm.pickSeason(selected);

    // The server lists specials where they aired among the seasons, so the
    // Specials tab would come out of number order without this.
    final episodes = selected == null
        ? all
        : (all.where((e) => e.parentIndexNumber == selected).toList()
            ..sort(ItemDetailViewModel.compareEpisodes));
    final hubKey = _hubKey(selected);

    // One season is no choice at all, so the strip only earns its space when
    // there's somewhere else to go, and the rail takes over as the way in.
    final showTabs = seasons.length > 1;

    if (widget.phone) {
      return _buildPhone(
        context,
        seasons: showTabs ? seasons : const [],
        selected: selected,
        rail: _rail = _railFor(episodes, selected),
      );
    }

    // Sized from the width the rail actually has, after whatever insets the
    // layout put either side of it, rather than the width of the screen.
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = _cardWidth(context, constraints, showTabs);
        final descriptions = _showDescriptions(context, cardWidth, showTabs);
        final railHeight = _railHeight(
          context,
          cardWidth,
          description: descriptions,
        );
        _railStride =
            cardWidth + minimalistEpisodeRailGap(landscape: widget.landscape);
        final rail = _rail = _railFor(episodes, selected);
        _railHub = hubKey;
        _startOnEpisode(rail, selected);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showTabs) ...[
              SlidingPillTabs(
                key: const ValueKey('minimalist-season-tabs'),
                labels: [for (final n in seasons) _seasonLabel(l10n, n)],
                selectedIndex: selected == null ? 0 : seasons.indexOf(selected),
                onChanged: (index) => _selectSeason(seasons[index]),
                onLongPress: (index) => _showSeasonMenu(context, seasons[index]),
                separated: widget.embx,
                focusNode: widget.episodesFocusNode,
                onExitLeft: widget.onLeftEdge,
                onVerticalNavigation: (isUp) {
                  if (!isUp) {
                    _railKey.currentState?.requestFocusFromMemory();
                    return true;
                  }
                  return widget.onVerticalNavigation?.call(true) ?? false;
                },
              ),
              const SizedBox(height: _kTabsToRail),
            ],
            SizedBox(
              key: const ValueKey('minimalist-episode-rail'),
              height: railHeight,
              child: ScrollEdgeArrows(
                controller: _railController,
                child: LockedFocusRow<EpisodeRailEntry>(
                  key: _railKey,
                  items: rail,
                  itemKey: (entry, _) => entry.key,
                  hubKey: hubKey,
                  itemExtent: cardWidth,
                  itemSpacing: minimalistEpisodeRailGap(
                    landscape: widget.landscape,
                  ),
                  height: railHeight,
                  // Room after the last card, so a late episode can sit at
                  // the left like any other.
                  padding: widget.embx
                      ? EdgeInsets.only(
                          right: math.max(0, constraints.maxWidth - cardWidth),
                        )
                      : EdgeInsets.zero,
                  controller: _railController,
                  focusNode: showTabs ? null : widget.episodesFocusNode,
                  // Once the viewer is in the rail, a late next up leaves it
                  // alone.
                  onFocusChange: (has) {
                    if (!has || _startedOnEpisode) return;
                    _startedOnEpisode = true;
                    _openedIn = selected;
                  },
                  onLeftEdge: widget.onLeftEdge,
                  clipBehavior: Clip.none,
                  // The row handles the remote's select and hold. The card
                  // below handles the pointer, so both have to agree.
                  onTap: (_, entry) => _select(context, entry),
                  onLongPress: (_, entry) {
                    if (entry is EpisodeEntry) {
                      _showEpisodeMenu(context, entry.episode);
                    }
                  },
                  onIndexChanged: widget.embx && _isSeries
                      ? (_, entry) => _browseAfterPause(entry)
                      : null,
                  onVerticalNavigation: (isUp) {
                    bool leave() {
                      if (isUp && showTabs) {
                        widget.episodesFocusNode?.requestFocus();
                        return true;
                      }
                      return widget.onVerticalNavigation?.call(isUp) ?? false;
                    }

                    // Up from an upcoming or missing card leaves it, as on
                    // BK: the header and its buttons come back first, then
                    // focus goes up to them.
                    if (isUp && _leaveGapCard()) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) leave();
                      });
                      return true;
                    }
                    return leave();
                  },
                  itemBuilder: (context, entry, index, isFocused) {
                    if (entry is! EpisodeEntry) {
                      final first = switch (entry) {
                        GapEntry(:final gap) => gap,
                        StackEntry(:final run) || FoldEntry(:final run) =>
                          run.first,
                        EpisodeEntry() => null,
                      };
                      return GestureDetector(
                        onTap: () => _select(context, entry),
                        child: EpisodeGapCard(
                          entry: entry,
                          imageUrl: first == null ? null : _gapImage(first),
                          width: cardWidth,
                          isFocused: isFocused,
                        ),
                      );
                    }
                    final episode = entry.episode;
                    return MinimalistEpisodeCard(
                      episode: episode,
                      width: cardWidth,
                      isFocused: isFocused,
                      // On a show, the episode up next keeps a mark while
                      // the others are browsed.
                      isCurrent: _isEpisode
                          ? episode.id == _vm.item?.id
                          : widget.embx &&
                                episode.id == _vm.upNextEpisode?.id,
                      description: descriptions
                          ? spoilerSafeOverview(episode, widget.prefs)
                          : null,
                      blurImage: hidesUnwatchedEpisodeImage(
                        episode,
                        widget.prefs,
                      ),
                      showDetails: widget.details,
                      embx: widget.embx,
                      score: widget.embx && _isSeries
                          ? _tmdbScore(episode)
                          : null,
                      imageUrl: _tmdbStill(episode) ?? minimalistEpisodeImageUrl(
                        episode,
                        _vm,
                        prefs: widget.prefs,
                        cardWidth: cardWidth,
                        devicePixelRatio: MediaQuery.devicePixelRatioOf(
                          context,
                        ),
                      ),
                      onTap: () => _openEpisode(context, episode),
                      onLongPress: () => _showEpisodeMenu(context, episode),
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The picture for one episode card.
///
/// Specials are the case worth knowing about: an episode outside a numbered
/// season often has no still of its own, so the series thumb is all there is.
String? minimalistEpisodeImageUrl(
  AggregatedItem episode,
  ItemDetailViewModel viewModel, {
  required UserPreferences prefs,
  required double cardWidth,
  required double devicePixelRatio,
}) {
  final imageApi = viewModel.imageApi;
  // Stepped rather than doubled. The card width is a share of the screen, so
  // a bare multiple would mint a fresh server encode and cache file for every
  // window size the rail is ever drawn at.
  final maxWidth = artworkRequestWidth(
    cardWidth,
    devicePixelRatio,
    ArtworkShape.landscape,
  );

  if (prefs.effectiveDetailUseSeriesThumbnails) {
    final series = resolveSeriesLandscapeThumbnailUrl(
      episode,
      imageApi,
      maxWidth: maxWidth,
    );
    if (series != null) return series;
  }

  final ownTag = episode.primaryImageTag;
  if (ownTag != null && ownTag.isNotEmpty) {
    return imageApi.getPrimaryImageUrl(
      episode.id,
      maxWidth: maxWidth,
      tag: ownTag,
    );
  }

  return resolveSeriesLandscapeThumbnailUrl(
    episode,
    imageApi,
    maxWidth: maxWidth,
  );
}
