import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:embx_design/embx_design.dart';
import 'package:playback_core/playback_core.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/models/episode_gap.dart';
import '../../../../data/services/clean_backdrop_service.dart';
import '../../../../data/services/rating_icon_provider.dart';
import '../../../../data/services/ratings_service.dart';
import '../../../../data/viewmodels/item_detail_view_model.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../preference/detail_section_layout.dart';
import '../../../../preference/user_preferences.dart';
import '../../../../util/tv_ui_scale.dart';
import '../../../navigation/destinations.dart';
import '../../../navigation/playback_launcher.dart';
import '../../../widgets/backdrop_tint.dart';
import '../../../widgets/corner_picture.dart';
import '../../../widgets/live_tv/incomplete_recording.dart';
import '../../../widgets/logo_view.dart';
import '../../../widgets/navigation_layout.dart';
import '../../../widgets/offline_aware_image.dart';
import '../../../widgets/pc_page_hold.dart';
import '../../../widgets/pc_scrollbar.dart';
import '../../../widgets/rating_display.dart';
import '../detail_backdrop.dart';
import '../detail_buttons.dart';
import '../detail_extras.dart';
import '../detail_layout_metrics.dart';
import '../detail_logo.dart';
import '../detail_page.dart';
import '../item_detail_screen.dart';
import '../phone/phone_detail_parts.dart';
import '../spotlight/widgets/spotlight_modal_grids.dart';
import '../spotlight/widgets/spotlight_section_modal.dart';
import 'minimalist_landscape_layout.dart';
import 'minimalist_portrait_layout.dart';
import 'embx_detail_sections.dart';
import 'widgets/embx_synopsis.dart';
import 'widgets/episode_gap_card.dart';
import 'widgets/minimalist_episodes_section.dart';
import '../../../../util/detail_track_highlight.dart';
import '../../../../util/lab_timer.dart';
import '../../../../util/media_source_summary.dart';
import '../../../../util/original_title.dart';
import '../../../../util/item_watch_state.dart';
import '../../../../util/platform_detection.dart';
import '../../../../util/playback_time_label.dart';
import '../../../../util/advisory_age.dart';
import '../../../../util/overview_text.dart';
import '../../../../util/wheel_scroll_controller.dart';
import '../detail_hold.dart';

/// The smallest detail screen: artwork, the title, one play button and the
/// episodes. No cast, no chapters, no recommendations. Extras and collections
/// each sit behind a button, and so do a collection's own titles.
///
/// Kids Mode shows this one for everything but shows and movies, which get
/// their own page. Outside Kids Mode it's an ordinary style, for anyone who
/// wants the screen to get out of the way.
class MinimalistDetailContent extends StatefulWidget {
  final ItemDetailViewModel viewModel;
  final UserPreferences prefs;
  final ValueListenable<String?> backdropUrl;
  final String? selectedMediaSourceId;
  final ValueChanged<String?> onSelectedMediaSourceChanged;
  final FocusNode? initialFocusNode;
  final bool autoPlay;
  final bool actionsExpanded;
  final ValueChanged<bool> onActionsExpandedChanged;

  /// Draws the EmbX page: the BK layout with every detail on show, in place
  /// of Minimalist's bare one.
  final bool embx;

  const MinimalistDetailContent({
    super.key,
    required this.viewModel,
    required this.prefs,
    required this.backdropUrl,
    this.selectedMediaSourceId,
    required this.onSelectedMediaSourceChanged,
    this.initialFocusNode,
    this.autoPlay = false,
    required this.actionsExpanded,
    required this.onActionsExpandedChanged,
    this.embx = false,
  });

  @override
  State<MinimalistDetailContent> createState() =>
      _MinimalistDetailContentState();
}

class _MinimalistDetailContentState extends State<MinimalistDetailContent> {
  final _episodesFocusNode = FocusNode(debugLabel: 'MinimalistEpisodes');
  final _synopsisFocusNode = FocusNode(debugLabel: 'EmbxSynopsis');
  // Up from the buttons lands on the description only when it's clipped.
  bool _synopsisFocusable = false;
  // EmbX's page: its first screen, and the scroll that keeps it at the top.
  final _firstScreenKey = GlobalKey();
  final _pageHold = PcPageHold();
  late final _embxScroll = _FirstScreenScroll(_firstScreenKey, _pageHold);
  final _phoneActions = GlobalKey<DetailActionButtonsState>();

  /// EmbX's page on a phone or a tablet, laid out for touch.
  bool get _phone => widget.embx && PlatformDetection.useMobileUi;

  // EmbX's backdrop, taken from TMDB where the server's has an overlay on it.
  String? _cleanFor;
  String? _cleanUrl;
  String? _tmdbLogo;
  double? _tmdbScore;
  bool _cleanResolved = false;

  // MDBList's scores for the title, asked once through the helper.
  String? _ratingsFor;
  List<TitleRating>? _ratings;

  void _loadRatings(AggregatedItem item) {
    final key = '${item.type}:${item.id}';
    if (_ratingsFor == key) return;
    _ratingsFor = key;
    _ratings = null;
    // A show's line carries the focused episode's score instead.
    final imdbId = item.type == 'Movie'
        ? RatingsService.imdbIdOf(item.rawData)
        : null;
    if (imdbId == null) return;
    final service = RatingsService.instance;
    _ratings = service.answered(imdbId);
    if (_ratings != null) return;
    service.lookup(imdbId).then((ratings) {
      LabTimer.note(service.summary, replacing: 'Ratings');
      if (!mounted || _ratingsFor != key || ratings == null) return;
      setState(() => _ratings = ratings);
    });
  }

  // TMDB's score for the episode the rail rests on, from the season lookup
  // the episode cards already made.
  String? _episodeScoreFor;
  double? _episodeScore;

  double? _episodeTmdbScore(AggregatedItem show, AggregatedItem episode) {
    final season = episode.parentIndexNumber;
    final number = episode.indexNumber;
    if (season == null || number == null) return null;
    final key = '${show.id}:$season:$number';
    if (_episodeScoreFor == key) return _episodeScore;
    _episodeScoreFor = key;
    _episodeScore = null;
    final apiKey = widget.prefs.effectiveTmdbApiKey;
    if (apiKey.isEmpty) return null;
    // The size the episode cards asked with, so this is the same lookup.
    final size = CleanBackdropService.stillSize(
      View.of(context).physicalSize.width,
    );
    final tmdb = CleanBackdropService.instance;
    unawaited(() async {
      final ref = await tmdb.refFor(show);
      if (ref == null) return;
      final episodes = await tmdb.seasonEpisodes(
        tmdbId: ref.id,
        season: season,
        apiKey: apiKey,
        size: size,
      );
      final score = episodes?[number]?.score;
      if (!mounted || _episodeScoreFor != key || score == null) return;
      setState(() => _episodeScore = score);
    }());
    return null;
  }

  // MDBList's scores for the episode the rail rests on, asked by the
  // episode's own IMDb id.
  String? _episodeRatingsFor;
  List<TitleRating>? _episodeRatings;

  List<TitleRating>? _episodeMdbRatings(AggregatedItem episode) {
    final imdbId = RatingsService.imdbIdOf(episode.rawData);
    if (imdbId == null) return null;
    if (_episodeRatingsFor == imdbId) return _episodeRatings;
    _episodeRatingsFor = imdbId;
    final service = RatingsService.instance;
    _episodeRatings = service.answered(imdbId);
    if (_episodeRatings != null) return _episodeRatings;
    service.lookup(imdbId).then((ratings) {
      LabTimer.note(service.summary, replacing: 'Ratings');
      if (!mounted || _episodeRatingsFor != imdbId || ratings == null) return;
      setState(() => _episodeRatings = ratings);
    });
    return null;
  }

  ItemDetailViewModel get _vm => widget.viewModel;

  void _loadCleanBackdrop(AggregatedItem item) {
    final key = '${item.type}:${item.id}';
    if (_cleanFor == key) return;
    _cleanFor = key;
    _cleanUrl = null;
    _tmdbLogo = null;
    _tmdbScore = null;
    _cleanResolved = true;
    final type = switch (item.type) {
      'Movie' => 'movie',
      'Series' => 'tv',
      _ => null,
    };
    final tmdbId = CleanBackdropService.tmdbIdOf(item.rawData);
    final apiKey = widget.prefs.effectiveTmdbApiKey;
    void show(TmdbArt? art) {
      if (!mounted || _cleanFor != key) return;
      setState(() {
        _cleanUrl = art?.backdrop;
        _tmdbLogo = art?.logo;
        _tmdbScore = art?.score;
        _cleanResolved = true;
      });
    }

    // A season or an episode opens under its show's picture: always on a phone,
    // elsewhere when it has none of its own.
    if (type == null &&
        apiKey.isNotEmpty &&
        _hasEpisodes(item) &&
        (_phone || item.backdropImageTags.isEmpty)) {
      _cleanResolved = false;
      unawaited(
        CleanBackdropService.instance
            .forItem(item, apiKey)
            .then(
              (art) => show(
                art == null
                    ? null
                    : (
                        backdrop: art.backdrop,
                        logo: _phone ? art.logo : null,
                        score: null,
                      ),
              ),
            ),
      );
      return;
    }
    if (type == null || tmdbId == null || tmdbId.isEmpty || apiKey.isEmpty) {
      return;
    }
    // Home already asked when the card was picked: no wait, no swap.
    final known = CleanBackdropService.instance.answered(
      type: type,
      tmdbId: tmdbId,
    );
    if (known != null) {
      _cleanUrl = known.backdrop;
      _tmdbLogo = known.logo;
      _tmdbScore = known.score;
      return;
    }
    _cleanResolved = false;
    CleanBackdropService.instance
        .lookup(type: type, tmdbId: tmdbId, apiKey: apiKey)
        .then(show);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pageHold.follow(context);
  }

  @override
  void dispose() {
    _pageHold.dispose();
    _embxScroll.dispose();
    _episodesFocusNode.dispose();
    _synopsisFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = _vm.item;
    if (item == null) return const SizedBox.shrink();
    if (_phone) return _buildPhone(item);
    if (widget.embx) return _buildEmbx(item);

    final landscape = detailUsesLandscapeLayout(context);
    final branding = _buildBranding(context, item, landscape);
    final actions = _buildActions(landscape);
    final ratings = RatingsRow.forDetailScreen(
      item: item,
      extraRatings: _vm.ratings,
      prefs: widget.prefs,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        _buildBackdrop(landscape),
        if (landscape)
          DetailHold(
            child: MinimalistLandscapeLayout(
              branding: branding,
              actions: actions,
              ratings: ratings,
              episodes: _hasEpisodes(item)
                  ? (maxHeight) =>
                        _buildEpisodes(item, landscape, maxHeight: maxHeight)!
                  : null,
              aside: _buildEpisodeStill(context, item),
            ),
          )
        else
          MinimalistPortraitLayout(
            branding: branding,
            actions: actions,
            ratings: ratings,
            episodes: _buildEpisodes(item, landscape),
            compact: detailIsCompact(context),
          ),
      ],
    );
  }

  /// The EmbX page: title, info line, description, who stars, the version,
  /// audio and subtitles in play, the buttons, then the episodes.
  Widget _buildEmbx(AggregatedItem item) {
    final height = MediaQuery.sizeOf(context).height;
    // The cards take the Poster Size's width, so the header gives them room.
    final episodes = _hasEpisodes(item) ? _buildEpisodes(item, true) : null;
    final bottomGap =
        widget.prefs.get(UserPreferences.posterSize).wideCardWidth > 216
        ? 8.0
        : 24.0;
    return Stack(
      fit: StackFit.expand,
      children: [
        _buildCornerBackdrop(item),
        DetailHold(
          child: PcScrollbar.wrap(
            context,
            controller: _embxScroll,
            top: pcBackRoom,
            fades: true,
            page: SingleChildScrollView(
            controller: _embxScroll,
            physics: const ClampingScrollPhysics(),
            child: Column(
              children: [
                // The first screen: title, buttons and episodes. What is
                // below it scrolls up into view.
                KeyedSubtree(
                  key: _firstScreenKey,
                  child: episodes == null
                      // No episode row: the header sits higher so the first
                      // cast row shows whole under it, names and roles, as
                      // on BK's movie page. Its height follows the header,
                      // so a tall one pushes the cast down, never over it.
                      ? Container(
                          constraints: BoxConstraints(
                            minHeight: height - _castPeek,
                          ),
                          alignment: Alignment.bottomLeft,
                          padding: EdgeInsets.fromLTRB(
                            pageSide(64),
                            PlatformDetection.isPc ? pcBackRoom : 24,
                            pageSide(64),
                            4,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _embxHeader(item),
                              const SizedBox(height: 16),
                              _embxActions(item),
                            ],
                          ),
                        )
                      : PlatformDetection.isPc
                      // Under the back arrow, and taller than a short window
                      // rather than over it: the wheel shows the rest.
                      ? Container(
                          width: double.infinity,
                          constraints: BoxConstraints(minHeight: height),
                          padding: EdgeInsets.fromLTRB(
                            pcPageSide,
                            pcBackRoom,
                            pcPageSide,
                            bottomGap,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.end,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _embxHeader(item),
                              const SizedBox(height: 16),
                              _embxActions(item),
                              const SizedBox(height: 16),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: height * 0.34,
                                ),
                                child: episodes,
                              ),
                            ],
                          ),
                        )
                      : SizedBox(
                          height: height,
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(64, 0, 64, bottomGap),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // A tall header runs off the top rather
                                // than pushing the episodes off the screen.
                                Expanded(
                                  child: OverflowBox(
                                    alignment: Alignment.bottomLeft,
                                    minHeight: 0,
                                    maxHeight: double.infinity,
                                    child: _embxHeader(item),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: _embxActions(item),
                                ),
                                const SizedBox(height: 16),
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: height * 0.34,
                                  ),
                                  child: episodes,
                                ),
                              ],
                            ),
                          ),
                        ),
                ),
                EmbxDetailSections(
                  viewModel: _vm,
                  prefs: widget.prefs,
                ),
              ],
            ),
          )),
        ),
      ],
    );
  }

  /// EmbX's page for a phone: the title and facts over the artwork, Play and
  /// its buttons, the description, a show's episodes, then the TV's sections.
  Widget _buildPhone(AggregatedItem item) {
    _loadCleanBackdrop(item);
    _loadRatings(item);
    final l10n = AppLocalizations.of(context);
    final isMovie = !_hasEpisodes(item);
    final lead = _phoneLead(item);
    final own = spoilerSafeOverview(item, widget.prefs);
    final leadOverview = lead == null
        ? null
        : spoilerSafeOverview(lead, widget.prefs);
    final overview = leadOverview ?? own;
    final directors = _credit(item, 'Director', 2);
    final synopsis = overview == null
        ? null
        : PhoneSynopsis(
            lead: leadOverview == null ? null : lead!.name,
            text: overview,
            maxLines: isMovie ? 4 : 3,
          );
    final actions = _buildActions(false);
    return ValueListenableBuilder<String?>(
      valueListenable: widget.backdropUrl,
      builder: (context, shared, header) => PhoneDetailPage(
        prefs: widget.prefs,
        artUrl:
            _cleanUrl ??
            (_cleanResolved ? _serverBackdrop(item) ?? shared : null),
        titleAt: isMovie ? 0.33 : 0.27,
        trailing: PhoneRoundButton(
          icon: Icons.more_horiz,
          label: l10n.spotlightMoreActions,
          onTap: () => _phoneActions.currentState?.openOverflowMenu(),
        ),
        slivers: [
          if (!isMovie)
            MinimalistEpisodesSection(
              viewModel: _vm,
              prefs: widget.prefs,
              landscape: false,
              embx: true,
              phone: true,
            ),
          EmbxPhoneSections(
            viewModel: _vm,
            prefs: widget.prefs,
            about: leadOverview == null ? null : own,
          ),
        ],
        header: header!,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PhoneTitle(
            title: _showTitle(item),
            logo: switch (_logoUrl(item)) {
              final url? => LogoView(
                imageUrl: url,
                maxWidth: PhoneTitle.logoWidth,
                maxHeight: PhoneTitle.logoHeightOf(context),
              ),
              null => null,
            },
          ),
          if (item.type == 'Episode' || item.type == 'Season') ...[
            Text(
              item.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: PhoneDetail.text,
                fontSize: 20,
                height: 1.2,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
          ],
          PhoneFacts(facts: _phoneFacts(item)),
          if (item.type != 'Series')
            if (_phoneScores(item) case final scores when scores.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: PhoneFacts(facts: scores),
              ),
          if (!isMovie && synopsis != null) ...[
            const SizedBox(height: 10),
            synopsis,
          ],
          const SizedBox(height: 16),
          actions,
          if (isMovie && synopsis != null) ...[
            const SizedBox(height: 16),
            synopsis,
          ],
          if (isMovie && directors.isNotEmpty) ...[
            const SizedBox(height: 9),
            Text(
              l10n.detailDirectedBy(directors),
              style: TextStyle(color: PhoneDetail.soft, fontSize: 13.5),
            ),
          ],
        ],
      ),
    );
  }

  /// The episode a show's page opens on: the one Play is on, once the viewer
  /// has started the show or picked another season.
  AggregatedItem? _phoneLead(AggregatedItem item) {
    if (item.type != 'Series') return null;
    final started = !watchStateOf(item).isFullyUnwatched;
    return started || _vm.browsingOtherSeason ? _vm.playEpisode : null;
  }

  List<Object> _phoneFacts(AggregatedItem item) {
    final l10n = AppLocalizations.of(context);
    final rating = item.officialRating;
    final age = rating != null && widget.prefs.get(UserPreferences.showAdvisoryAge)
        ? advisoryAge(rating)
        : null;
    final runtime = item.type == 'Series'
        ? null
        : detailRuntimeForItem(
            item,
            selectedMediaSourceForItem(item, widget.selectedMediaSourceId),
            episodes: _vm.episodes,
          );
    final date = item.premiereDate;
    final isEpisode = item.type == 'Episode';
    return [
      if (isEpisode)
        'S${item.parentIndexNumber ?? 0} · E${item.indexNumber ?? 0}',
      if (isEpisode && date != null)
        DateFormat.yMMMd().format(date.toUtc())
      else if (item.productionYear != null)
        item.productionYear!,
      if (rating != null && rating.isNotEmpty) PhoneAgeRating(rating),
      ?age,
      if (runtime != null) formatRuntimeShort(runtime),
      if (item.type == 'Series' && _vm.seasons.isNotEmpty)
        l10n.seasonCount(_seasonCount),
      if (item.genres.isNotEmpty) item.genres.take(2).join(', '),
      if (item.type == 'Series') ..._embxScores(item, PhoneFacts.style),
    ];
  }

  /// The scores, then what plays: "1080p · English · 5.1".
  List<Object> _phoneScores(AggregatedItem item) {
    final tracks = _phoneTracks(item);
    return [
      ..._embxScores(item, PhoneFacts.style),
      if (tracks != null && tracks.brief.isNotEmpty)
        Text(
          tracks.brief,
          style: PhoneFacts.style.copyWith(color: PhoneDetail.soft),
        ),
    ];
  }

  _TrackTexts? _phoneTracks(AggregatedItem item) {
    final source = selectedMediaSourceForItem(
      item.type == 'Series' ? (_vm.playEpisode ?? item) : item,
      widget.selectedMediaSourceId,
    );
    return source == null ? null : _trackTexts(item, source);
  }

  /// The upcoming or missing episodes the rail rests on, which the header
  /// shows in place of an episode, as BK's does.
  List<EpisodeGap> _focusedGaps(AggregatedItem item) =>
      item.type == 'Series' ? _vm.focusedGaps : const [];

  /// The buttons, or while the rail rests on an upcoming or missing episode,
  /// only what BK's header offers for it: the air date for one episode still
  /// to come, else nothing, since every button would act on another episode.
  /// The row keeps its room so the page doesn't move.
  Widget _embxActions(AggregatedItem item) {
    final gaps = _focusedGaps(item);
    final actions = _buildActions(true);
    if (gaps.isEmpty) return actions;
    final airing = gaps.length == 1 && gaps.single.upcoming
        ? gaps.single
        : null;
    return Stack(
      alignment: Alignment.centerLeft,
      children: [
        Visibility(
          visible: false,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: actions,
        ),
        if (airing != null) _AirsPill(date: gapDate(airing.airDate)),
      ],
    );
  }

  /// "Title · description" for one gap, as an episode reads; a run's count and
  /// air dates.
  String _gapOverview(List<EpisodeGap> gaps) {
    if (gaps.length > 1) {
      final run = MissingRun(gaps);
      final l10n = AppLocalizations.of(context);
      return '${runCount(run, l10n)} · ${runAired(run, l10n)}';
    }
    final gap = gaps.single;
    final name = gap.name?.trim() ?? '';
    final about = widget.prefs.get(UserPreferences.hideUnwatchedEpisodeOverviews)
        ? ''
        : gap.overview?.trim() ?? '';
    if (about.isEmpty) return name.isEmpty ? gapTitle(gap) : name;
    return name.isEmpty ? about : '$name · $about';
  }

  /// The episode a show's header describes: the one Play is on, once the
  /// viewer has moved to a season or an episode. Until then, and after More >
  /// Show Series Info, the header is the show's own, as BK's is.
  AggregatedItem? _headerEpisode(AggregatedItem item) =>
      item.type == 'Series' && !_vm.showsSeriesInfo ? _vm.playEpisode : null;

  /// What of the sections shows under a movie's header on the first
  /// screen: the Cast & Crew title and one whole row of cards.
  static const _castPeek = 262.0;

  static const _overviewLines = 3;
  static const _overviewFontSize = 15.0;
  static const _overviewLineHeight = 1.35;
  static const _synopsisHighlightPad = 6.0;

  Widget _embxHeader(AggregatedItem item) {
    final l10n = AppLocalizations.of(context);
    final width = MediaQuery.sizeOf(context).width * 0.52;
    final gaps = _focusedGaps(item);
    final episode = _headerEpisode(item);
    final episodeOverview = episode == null
        ? null
        : spoilerSafeOverview(episode, widget.prefs);
    final overview = gaps.isNotEmpty
        ? _gapOverview(gaps)
        : episodeOverview != null
        ? '${episode!.name} · $episodeOverview'
        : spoilerSafeOverview(item, widget.prefs);
    // The box OK opens names what it describes, with the text alone.
    final synopsisTitle = gaps.isNotEmpty || episodeOverview == null
        ? null
        : episode!.name;
    final synopsisText = episodeOverview ?? overview;
    // A movie names its director, as BK's page does; a show its stars.
    final isMovie = item.type == 'Movie';
    final credit = _credit(
      item,
      isMovie ? 'Director' : 'Actor',
      isMovie ? 2 : 4,
    );
    final soft = AppColorScheme.onSurface.withValues(alpha: 0.78);
    const shadow = [Shadow(blurRadius: 6, color: Color(0x66000000))];
    final title = _showTitle(item);
    final logoUrl = _logoUrl(item);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: width,
          child: _embxHeaderText(
            item,
            logoUrl: logoUrl,
            // Smaller on a movie, so its cast fits on the first screen.
            logoHeight: isMovie
                ? 96
                : PlatformDetection.isPc
                ? (MediaQuery.sizeOf(context).height - 548).clamp(72.0, 130.0)
                : 130,
            title: title,
            overview: overview,
            synopsisTitle: synopsisTitle ?? item.name,
            synopsisText: synopsisText,
            credit: credit.isEmpty
                ? null
                : isMovie
                ? l10n.detailDirectedBy(credit)
                : l10n.detailStarring(credit),
            soft: soft,
            shadow: shadow,
          ),
        ),
        const SizedBox(height: 10),
        // Nothing plays from an upcoming or missing episode.
        Visibility(
          visible: gaps.isEmpty,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: _embxTrackLine(item),
        ),
      ],
    );
  }

  String _credit(AggregatedItem item, String job, int most) => [
    for (final person in item.people)
      if (person['Type'] == job && person['Name'] != null)
        person['Name'] as String,
  ].take(most).join(', ');

  /// The title, or the show's for one of its seasons or episodes.
  String _showTitle(AggregatedItem item) =>
      item.type == 'Episode' || item.type == 'Season'
      ? (item.seriesName ?? item.name)
      : detailHeading(widget.prefs, item);

  /// TMDB's logo from the lookup the backdrop already made: the server's can
  /// carry a rating overlay, and many titles have none on the server.
  String? _logoUrl(AggregatedItem item) {
    final sections = DetailSectionVisibility.of(widget.prefs);
    if (sections.shows(DetailSection.logo) && _tmdbLogo != null) {
      return _tmdbLogo;
    }
    final logo = detailLogoRef(item, sections);
    return logo == null
        ? null
        : _vm.imageApi.getLogoImageUrl(logo.id, maxWidth: 700, tag: logo.tag);
  }

  /// The header above the track line: title art, info and score lines, the
  /// description and the credit line.
  Widget _embxHeaderText(
    AggregatedItem item, {
    required String? logoUrl,
    required double logoHeight,
    required String title,
    required String? overview,
    required String synopsisTitle,
    required String? synopsisText,
    required String? credit,
    required Color soft,
    required List<Shadow> shadow,
  }) {
    final width = MediaQuery.sizeOf(context).width * 0.52;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (logoUrl != null)
          LogoView(
            imageUrl: logoUrl,
            maxWidth: width * 0.8,
            maxHeight: logoHeight,
          )
        else
          Text(
            title.toUpperCase(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: _titleStyle(true).copyWith(
              fontSize: 48,
              letterSpacing: -1.2,
              height: 1.0,
              fontWeight: FontWeight.w900,
            ),
          ),
        if (item.type == 'Episode') ...[
          const SizedBox(height: 6),
          Text(
            item.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColorScheme.onSurface,
              fontSize: 20,
              fontWeight: FontWeight.w600,
              shadows: shadow,
            ),
          ),
        ],
        const SizedBox(height: 8),
        _embxInfoRow(item, soft, shadow),
        // A show's one episode score sits on the info line instead.
        if (item.type != 'Series') ...[
          const SizedBox(height: 6),
          _embxScoresRow(item, soft, shadow),
        ],
        const SizedBox(height: 8),
        // Three lines are always reserved: the header sits at the bottom of
        // the screen, so a shorter description would pull the title art,
        // info row and buttons down as the focused episode changes.
        SizedBox(
          height: _overviewLines * _overviewFontSize * _overviewLineHeight,
          child: overview == null
              ? null
              // Shifted by the highlight's padding, so the text stays in
              // line with the title and the highlight grows around it.
              : Transform.translate(
                  offset: const Offset(
                    -EmbxSynopsis.inset,
                    -_synopsisHighlightPad,
                  ),
                  child: OverflowBox(
                    alignment: Alignment.topLeft,
                    minWidth: 0,
                    maxWidth: width + EmbxSynopsis.inset * 2,
                    minHeight: 0,
                    maxHeight: double.infinity,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: _synopsisHighlightPad,
                      ),
                      child: EmbxSynopsis(
                        preview: overview,
                        fullText: synopsisText ?? overview,
                        dialogTitle: synopsisTitle,
                        maxLines: _overviewLines,
                        focusNode: _synopsisFocusNode,
                        onFocusableChanged: (focusable) {
                          if (mounted && focusable != _synopsisFocusable) {
                            setState(() => _synopsisFocusable = focusable);
                          }
                        },
                        onArrowUp: () =>
                            NavigationLayout.focusNavbarNotifier.value?.call(),
                        onArrowDown: () =>
                            widget.initialFocusNode?.requestFocus(),
                        style: TextStyle(
                          color: AppColorScheme.onSurface,
                          fontSize: _overviewFontSize,
                          height: _overviewLineHeight,
                          fontWeight: FontWeight.w400,
                          shadows: shadow,
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        if (credit != null) ...[
          const SizedBox(height: 6),
          Text(
            credit,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: soft,
              fontSize: 15,
              fontWeight: FontWeight.w400,
              shadows: shadow,
            ),
          ),
        ],
      ],
    );
  }

  /// A movie's scores on a line of their own under the info line. Its height
  /// is kept while they load, so their arrival doesn't move the header.
  Widget _embxScoresRow(AggregatedItem item, Color color, List<Shadow> shadow) {
    final style = TextStyle(
      color: color,
      fontSize: 16,
      fontWeight: FontWeight.w500,
      shadows: shadow,
    );
    final scores = _focusedGaps(item).isEmpty
        ? _embxScores(item, style)
        : const <Widget>[];
    return SizedBox(
      height: (style.fontSize ?? 16) * 1.25,
      child: Row(
        children: [
          for (var i = 0; i < scores.length; i++) ...[
            if (i > 0) const SizedBox(width: 18),
            scores[i],
          ],
        ],
      ),
    );
  }

  /// The info line, led by the age rating in a small outlined badge.
  Widget _embxInfoRow(
    AggregatedItem item,
    Color color,
    List<Shadow> shadow,
  ) {
    final rating = item.officialRating;
    final style = TextStyle(
      color: color,
      fontSize: 16,
      fontWeight: FontWeight.w500,
      shadows: shadow,
    );
    final parts = _embxInfoParts(item, style);
    final rest = Text.rich(
      TextSpan(
        children: [
          for (var i = 0; i < parts.length; i++) ...[
            if (i > 0) const TextSpan(text: '  ·  '),
            switch (parts[i]) {
              final Widget mark => WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: mark,
              ),
              final text => TextSpan(text: '$text'),
            },
          ],
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    if (rating == null || rating.isEmpty) return rest;
    final age = widget.prefs.get(UserPreferences.showAdvisoryAge)
        ? advisoryAge(rating)
        : null;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
          decoration: BoxDecoration(
            border: Border.all(color: color, width: 1.5),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            rating,
            style: style.copyWith(fontWeight: FontWeight.w700, fontSize: 14),
          ),
        ),
        if (age != null) ...[
          const SizedBox(width: 8),
          Text(age, style: style),
        ],
        const SizedBox(width: 12),
        Flexible(child: rest),
      ],
    );
  }

  /// The scores, each led by its source's logo: the server's own, which on
  /// this server is IMDb's, then TMDB's and Rotten Tomatoes'. Once MDBList's
  /// scores arrive through the helper they replace these: IMDb, Rotten
  /// Tomatoes (critics, audience), Metacritic, Letterboxd, TMDB and the rest.
  List<Widget> _embxScores(AggregatedItem item, TextStyle style) {
    final iconHeight = (style.fontSize ?? 16) * 1.25;
    Widget score(Widget mark, String value) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [mark, const SizedBox(width: 6), Text(value, style: style)],
    );
    Widget logo(String source, int percent) {
      final path = RatingIconProvider.getIconAssetPath(source, percent);
      if (path == null) return const SizedBox.shrink();
      return Image.asset(
        path,
        height: iconHeight,
        width: iconHeight * RatingIconProvider.aspectRatio(path),
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      );
    }

    // A show's line is the focused episode's: whatever MDBList has for the
    // episode, with TMDB's episode score where MDBList gives none.
    // A phone's facts stay the show's.
    if (item.type == 'Series' && !_vm.showsSeriesInfo && !_phone) {
      final episode = _vm.playEpisode;
      if (episode == null) return const [];
      final rated = _episodeMdbRatings(episode) ?? const <TitleRating>[];
      final tmdb = rated.any((r) => r.source == 'tmdb')
          ? null
          : _episodeTmdbScore(item, episode);
      return [
        for (final r in rated)
          score(
            logo(r.source, r.percent),
            RatingIconProvider.formatRating(r.source, r.value),
          ),
        if (tmdb != null && tmdb > 0)
          score(logo('tmdb', (tmdb * 10).round()), '${(tmdb * 10).round()}%'),
      ];
    }
    final scores = _ratings;
    if (scores != null) {
      return [
        for (final r in scores)
          score(
            logo(r.source, r.percent),
            RatingIconProvider.formatRating(r.source, r.value),
          ),
      ];
    }
    final own = item.communityRating;
    final tmdb = _tmdbScore;
    final critic = item.criticRating;
    return [
      if (own != null && own > 0)
        score(logo('imdb', (own * 10).round()), own.toStringAsFixed(1)),
      if (tmdb != null)
        score(logo('tmdb', (tmdb * 10).round()), tmdb.toStringAsFixed(1)),
      if (critic != null && critic > 0)
        score(logo('tomatoes', critic), '$critic%'),
    ];
  }

  /// The info line's parts, text or a score with its mark, without the age
  /// rating, which leads the line in its own badge.
  List<Object> _embxInfoParts(AggregatedItem item, TextStyle style) {
    final gaps = _focusedGaps(item);
    if (gaps.isNotEmpty) {
      final first = gaps.first;
      final tag = EpisodeGapTag(
        kind: first.kind,
        fontSize: (style.fontSize ?? 16) * 0.75,
      );
      if (gaps.length > 1) {
        return [
          tag,
          'Season ${first.season} · '
              'Episodes ${first.number}–${gaps.last.number}',
        ];
      }
      return [
        tag,
        gapDate(first.airDate),
        'Season ${first.season} · Episode ${first.number}',
      ];
    }
    // A show reads as the episode Play is on: its air date and length, then
    // where it sits in the show.
    final episode = _headerEpisode(item);
    if (episode != null) {
      final date = episode.premiereDate;
      final runtime = episode.runtime;
      return [
        if (date != null) DateFormat.yMMMd().format(date.toUtc()),
        if (runtime != null && runtime > Duration.zero)
          '${runtime.inMinutes} min',
        ..._embxScores(item, style),
        'Season ${episode.parentIndexNumber ?? 0} · '
            'Episode ${episode.indexNumber ?? 0}',
      ];
    }
    final source = selectedMediaSourceForItem(
      item,
      widget.selectedMediaSourceId,
    );
    final String? length;
    if (item.type == 'Series') {
      final count = _seasonCount;
      length = count == 0 ? null : '$count ${count == 1 ? 'Season' : 'Seasons'}';
    } else {
      final runtime = detailRuntimeForItem(item, source, episodes: _vm.episodes);
      length = runtime == null ? null : formatRuntimeShort(runtime);
    }
    return [
      if (item.productionYear != null) '${item.productionYear}',
      ?length,
      if (item.type == 'Movie') 'Movie' else 'TV Show',
      // A show's scores sit on this line; a movie's have a line of their own.
      if (item.type == 'Series') ..._embxScores(item, style),
      ...item.genres.take(3),
    ];
  }

  /// What will play: the version, the audio and the subtitles.
  /// The track line last drawn, kept while a browsed episode's files are on
  /// their way: they rarely differ from the last one's.
  Widget? _lastTrackLine;

  Widget _embxTrackLine(AggregatedItem item) {
    final source = shownMediaSourceForItem(
      _vm,
      item.type == 'Series' ? (_vm.playEpisode ?? item) : item,
      widget.selectedMediaSourceId,
    );
    if (source == null && item.type == 'Series' && _lastTrackLine != null) {
      return _lastTrackLine!;
    }
    final line = _buildTrackLine(item, source);
    if (source != null) _lastTrackLine = line;
    return line;
  }

  Widget _buildTrackLine(AggregatedItem item, Map<String, dynamic>? source) {
    final l10n = AppLocalizations.of(context);
    // A show has no media of its own, so the line describes the episode Play
    // starts.
    if (source == null) {
      if (item.type != 'Series') return const SizedBox.shrink();
      Widget pending(String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label  ',
            style: TextStyle(
              color: AppColorScheme.onSurface.withValues(alpha: 0.55),
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          Container(
            width: 110,
            height: 8,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      );
      return Wrap(
        spacing: 22,
        runSpacing: 4,
        children: [
          pending(l10n.version.toUpperCase()),
          pending(l10n.audio.toUpperCase()),
          pending(l10n.subtitles.toUpperCase()),
        ],
      );
    }
    final (:version, :audio, :subtitles, brief: _) = _trackTexts(item, source);

    Widget part(String label, String value) => Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label  ',
            style: TextStyle(
              color: AppColorScheme.onSurface.withValues(alpha: 0.55),
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          TextSpan(
            text: value,
            style: TextStyle(color: AppColorScheme.onSurface),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
    );

    return Wrap(
      spacing: 40,
      runSpacing: 4,
      children: [
        part(l10n.version.toUpperCase(), version),
        part(l10n.audio.toUpperCase(), audio),
        part(l10n.subtitles.toUpperCase(), subtitles),
      ],
    );
  }

  /// What [source] plays, in words, and the short of it for a phone.
  _TrackTexts _trackTexts(AggregatedItem item, Map<String, dynamic> source) {
    final l10n = AppLocalizations.of(context);
    final streams = mediaSourceStreams(source);
    List<Map<String, dynamic>> ofType(String type) =>
        streams.where((s) => s['Type'] == type).toList();
    Map<String, dynamic>? byIndex(List<Map<String, dynamic>> of, int? index) =>
        of.where((s) => s['Index'] == index).firstOrNull;

    final videos = ofType('Video');
    final video =
        videos.where((s) => s['IsDefault'] == true).firstOrNull ??
        videos.firstOrNull;

    // The tracks playback starts on, not the ones the file flags as default.
    final audios = ofType('Audio');
    final subtitles = ofType('Subtitle');
    final seriesId = item.type == 'Series' ? item.id : item.seriesId;
    final pickedAudio = byIndex(audios, _vm.selectedAudioIndex);
    final audio =
        pickedAudio ??
        byIndex(
          audios,
          highlightedAudioIndex(
            audioStreams: audios,
            seriesId: seriesId,
            originalLanguage: item.originalLanguage,
          ),
        ) ??
        audios.firstOrNull;
    final subIndex = highlightedSubtitleIndex(
      subtitleStreams: subtitles,
      audioStreams: audios,
      seriesId: seriesId,
      selectedIndex: _vm.selectedSubtitleIndex,
      activeAudioIndex: audio?['Index'] as int?,
    );
    final sub = subIndex == null
        ? subtitles.where((s) => s['IsDefault'] == true).firstOrNull
        : byIndex(subtitles, subIndex);
    String choice(bool chosen) => chosen ? l10n.trackChosen : l10n.auto;

    String language(Map<String, dynamic> s) =>
        (s['DisplayLanguage'] as String?) ??
        streamLanguageLabel(s['Language'] as String?, unknown: 'Unknown');

    final resolution = resolutionFromStreams(streams);
    final rangeType = '${video?['VideoRangeType'] ?? ''}'.toUpperCase();
    final range = rangeType.contains('DOVI')
        ? 'DV'
        : rangeType.isNotEmpty && rangeType != 'SDR'
        ? rangeType.replaceAll('HDR10PLUS', 'HDR10+')
        : null;
    final channels = audio?['Channels'] as int?;
    final layout = switch (channels) {
      null => null,
      1 => '1.0',
      2 => '2.0',
      6 => '5.1',
      8 => '7.1',
      final n => '$n ch',
    };

    return (
      version: [
        choice(
          PlatformDetection.isPc
              ? _vm.pickedMediaSourceId != null &&
                    _vm.pickedMediaSourceId == widget.selectedMediaSourceId
              : widget.selectedMediaSourceId != null,
        ),
        ?resolution,
        ?range,
      ].join(' · '),
      audio: audio == null
          ? l10n.none
          : [
              choice(pickedAudio != null),
              language(audio),
              if (audio['Codec'] != null)
                '${audio['Codec']}'.toUpperCase(),
              ?layout,
            ].join(' · '),
      subtitles: [
        choice(_vm.selectedSubtitleIndex != null),
        sub == null ? l10n.none : language(sub),
      ].join(' · '),
      brief: [
        ?resolution,
        ?range,
        if (audio != null) language(audio),
        ?layout,
      ].join(' · '),
    );
  }

  String? _serverBackdrop(AggregatedItem item) =>
      item.backdropImageTags.isEmpty
      ? null
      : _vm.imageApi.getBackdropImageUrl(
          item.id,
          maxWidth: 1920,
          tag: item.backdropImageTags.first,
        );

  /// The show's own picture on the server, for a season or an episode.
  String? _showBackdrop(AggregatedItem item) {
    final showId = item.parentBackdropItemId;
    final tags = item.parentBackdropImageTags;
    if (showId == null || tags.isEmpty) return null;
    return _vm.imageApi.getBackdropImageUrl(
      showId,
      maxWidth: 1920,
      tag: tags.first,
    );
  }

  /// How many seasons there are to pick from. The server also lists seasons
  /// with nothing in them, and the specials.
  int get _seasonCount {
    final numbers = _vm.seriesEpisodesLoaded
        ? {for (final episode in _vm.seriesEpisodes) ?episode.parentIndexNumber}
        : {
            for (final season in _vm.seasons)
              if (season.childCount != 0) ?season.indexNumber,
          };
    numbers.remove(0);
    return numbers.isEmpty ? _vm.seasons.length : numbers.length;
  }

  /// EmbX's picture, as BK's and Silo's: in the corner beside the text, melting
  /// into a page of its own dark tint, and scrolling away with the first
  /// screen. Darkened only by the viewer's own setting.
  Widget _buildCornerBackdrop(AggregatedItem item) {
    _loadCleanBackdrop(item);
    _loadRatings(item);
    // Until TMDB has answered there is no picture rather than the server's, so
    // its overlay never flashes up first.
    final url =
        _cleanUrl ??
        (_cleanResolved ? _serverBackdrop(item) ?? _showBackdrop(item) : null);
    _loadTint(url);
    final shade = detailBackdropAmount(widget.prefs) / 25 * 0.5;
    final picture = Stack(
      fit: StackFit.expand,
      children: [
        DetailBackdropImage(url: url, prefs: widget.prefs),
        if (shade > 0) ColoredBox(color: Colors.black.withValues(alpha: shade)),
      ],
    );
    return RepaintBoundary(
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: _pageTint),
        duration: const Duration(milliseconds: 350),
        child: picture,
        builder: (context, color, picture) {
          final page = color ?? _pageTint;
          return ColoredBox(
            color: page,
            child: ClipRect(
              child: AnimatedBuilder(
                animation: _embxScroll,
                builder: (context, child) => Transform.translate(
                  offset: Offset(
                    0,
                    _embxScroll.hasClients ? -_embxScroll.offset : 0,
                  ),
                  child: child,
                ),
                child: RepaintBoundary(
                  child: CornerPicture(
                    fade: CornerFade.title,
                    page: page,
                    child: picture!,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Color _pageTint = BackdropTint.plain;
  String? _tintFor;

  void _loadTint(String? url) {
    if (url == null || url == _tintFor) return;
    _tintFor = url;
    final known = BackdropTint.known(url);
    if (known != null) {
      _pageTint = known;
      return;
    }
    unawaited(
      BackdropTint.of(url).then((tint) {
        if (tint == null || !mounted || _tintFor != url) return;
        setState(() => _pageTint = tint);
      }),
    );
  }

  /// A flat knock-down over the artwork rather than a gradient.
  ///
  /// The other styles lay gradient scrims under their text and can fade the
  /// backdrop all the way out. Minimalist puts the title and buttons straight
  /// on the picture, so the darkening keeps a floor: at the bottom of the
  /// slider the screen is still readable rather than merely bright.
  Widget _buildBackdrop(bool landscape) {
    final item = _vm.item;
    final ownBackdrop = item == null ? null : _serverBackdrop(item);

    const minAlpha = 0.35;
    const maxAlpha = 0.85;
    final alpha =
        minAlpha +
        (detailBackdropAmount(widget.prefs) / 25.0) * (maxAlpha - minAlpha);

    return RepaintBoundary(
      child: ValueListenableBuilder<String?>(
        valueListenable: widget.backdropUrl,
        builder: (context, value, _) {
          return Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: AppColorScheme.background),
              DetailBackdropImage(
                url: value ?? ownBackdrop,
                prefs: widget.prefs,
                alignment: landscape
                    ? Alignment.centerRight
                    : Alignment.topCenter,
              ),
              ColoredBox(
                color: AppColorScheme.scrim.withValues(alpha: alpha),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The show's own logo where the title would go, falling back to text when
  /// the server has no logo to give or the viewer switched logos off.
  ///
  /// On an episode the logo names the show and the episode's own name sits
  /// under it, so the artwork still says what you're in while the line below
  /// says which part of it.
  Widget _buildBranding(
    BuildContext context,
    AggregatedItem item,
    bool landscape,
  ) {
    final isEpisode = item.type == 'Episode';
    final isEpisodeOrSeason = isEpisode || item.type == 'Season';
    final sections = DetailSectionVisibility.of(widget.prefs);
    final tagline = detailTagline(item, sections);
    final taglineLine = tagline == null
        ? null
        : Text(
            tagline,
            // The landscape layouts have no room to spare above the rail.
            maxLines: landscape ? 1 : 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColorScheme.onSurface.withValues(alpha: 0.78),
              fontSize: landscape ? 20 : 15,
              fontStyle: FontStyle.italic,
              height: 1.3,
              shadows: const [Shadow(blurRadius: 10, color: Color(0x99000000))],
            ),
          );
    final logo = detailLogoRef(item, sections);

    final maxWidth = landscape ? 340.0 : 220.0;
    // A share of the screen on a short canvas, where a flat 160 is nearly a
    // third of it and crowds out the rail below.
    final maxHeight = landscape
        ? math.min(160.0, MediaQuery.sizeOf(context).height * 0.21)
        : 110.0;

    final origSubtitle = detailOriginalTitleLine(
      widget.prefs,
      item,
      hasLogo: logo != null,
    );

    final Widget showMark;
    if (logo != null) {
      showMark = LogoView(
        imageUrl: _vm.imageApi.getLogoImageUrl(
          logo.id,
          maxWidth: 700,
          tag: logo.tag,
        ),
        maxWidth: maxWidth,
        maxHeight: maxHeight,
      );
    } else {
      showMark = Text(
        isEpisodeOrSeason
            ? (item.seriesName ?? item.name)
            : detailHeading(widget.prefs, item),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: _titleStyle(landscape),
      );
    }

    if (!isEpisode) {
      return Column(
        key: const ValueKey('minimalist-branding'),
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          showMark,
          if (origSubtitle != null) ...[
            const SizedBox(height: 6),
            OriginalTitleSubtitle(
              text: origSubtitle,
              color: AppColorScheme.onSurface.withValues(alpha: 0.78),
              fontSize: landscape ? 18 : 14,
              shadows: const [Shadow(blurRadius: 10, color: Color(0x99000000))],
            ),
          ],
          if (taglineLine != null) ...[
            SizedBox(height: landscape ? 12 : 8),
            taglineLine,
          ],
          IncompleteRecordingDetailLine(itemId: item.id),
        ],
      );
    }

    return Column(
      key: const ValueKey('minimalist-branding'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        showMark,
        SizedBox(height: landscape ? 14 : 10),
        Text(
          item.name,
          key: const ValueKey('minimalist-episode-name'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _titleStyle(landscape).copyWith(
            fontSize: landscape ? 34 : 24,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (taglineLine != null) ...[
          SizedBox(height: landscape ? 10 : 6),
          taglineLine,
        ],
        IncompleteRecordingDetailLine(itemId: item.id),
      ],
    );
  }

  TextStyle _titleStyle(bool landscape) => TextStyle(
    color: AppColorScheme.onSurface,
    fontWeight: FontWeight.w700,
    fontSize: landscape ? 56 : 38,
    height: 1.05,
    shadows: const [Shadow(blurRadius: 14, color: Color(0x99000000))],
  );


  /// The episode's own still, opposite the title.
  ///
  /// Only ever the episode's own picture. Falling back to the show's artwork
  /// here would put a second copy of the backdrop on screen, and the series
  /// thumbnail preference exists precisely to keep stills out of sight, so
  /// with it on there's nothing to show.
  Widget? _buildEpisodeStill(BuildContext context, AggregatedItem item) {
    if (item.type != 'Episode') return null;
    if (widget.prefs.effectiveDetailUseSeriesThumbnails) return null;

    final tag = item.primaryImageTag;
    if (tag == null || tag.isEmpty) return null;

    final width = (MediaQuery.sizeOf(context).width * 0.30).clamp(240.0, 440.0);

    return SizedBox(
      key: const ValueKey('minimalist-episode-still'),
      width: width,
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: ClipRRect(
          borderRadius: AppRadius.circular(18),
          child: OfflineAwareImage(
            imageUrl: _vm.imageApi.getPrimaryImageUrl(
              item.id,
              maxWidth: (width * 2).round(),
              tag: tag,
            ),
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }

  Widget _buildActions(bool landscape) {
    // Kids Mode offers Play and three others, and they always fit, so there's
    // nothing for an overflow menu to hold. Passing no limit at all would read
    // the user's own cap, which is one of the settings the mode turns off.
    if (widget.prefs.get(UserPreferences.kidsModeEnabled)) {
      return _actionButtons(landscape, maxVisible: 4, overflowAsMenu: false);
    }

    final prefLimit = widget.prefs.get(UserPreferences.detailButtonsMaxVisible);
    final int? maxVisibleOverride;
    final bool overflowAsMenu;
    if (prefLimit == -1) {
      maxVisibleOverride = null;
      overflowAsMenu = false;
    } else if (prefLimit > 0) {
      maxVisibleOverride = prefLimit + 1;
      overflowAsMenu = true;
    } else {
      maxVisibleOverride = widget.embx ? 9 : (landscape ? 5 : 4);
      overflowAsMenu = true;
    }

    return _actionButtons(
      landscape,
      maxVisible: maxVisibleOverride,
      overflowAsMenu: overflowAsMenu,
    );
  }

  Widget _actionButtons(
    bool landscape, {
    required int? maxVisible,
    required bool overflowAsMenu,
  }) {
    final item = _vm.item;
    final hasEpisodes = item != null && _hasEpisodes(item);
    // Kids Mode keeps to its own fixed set of buttons.
    final kidsMode = widget.prefs.get(UserPreferences.kidsModeEnabled);
    final sections = DetailSectionVisibility.of(widget.prefs);
    final showExtras =
        !kidsMode &&
        sections.shows(DetailSection.extras) &&
        _vm.extras.isNotEmpty;
    final l10n = AppLocalizations.of(context);
    // A collection's own titles are what it's for, so Kids Mode keeps them.
    final ownTitles = collectionGroups(_vm, l10n);
    final showCollections = item?.type == 'BoxSet'
        ? ownTitles.isNotEmpty
        : !kidsMode &&
              sections.shows(DetailSection.collections) &&
              _vm.parentCollections.isNotEmpty;

    final tracks = _phone && item != null ? _phoneTracks(item) : null;

    return DetailActionButtons(
      key: _phone ? _phoneActions : const ValueKey('minimalist-actions'),
      viewModel: _vm,
      itemId: _vm.item?.id,
      selectedMediaSourceId: widget.selectedMediaSourceId,
      onSelectedMediaSourceChanged: widget.onSelectedMediaSourceChanged,
      tvPlayFocusNode: widget.initialFocusNode,
      downTarget: hasEpisodes ? _episodesFocusNode : null,
      upTarget: widget.embx && _synopsisFocusable ? _synopsisFocusNode : null,
      autoPlay: widget.autoPlay,
      modernStyle: true,
      embxRow: widget.embx,
      phoneRow: _phone,
      trackValues: tracks == null
          ? const {}
          : {
              DetailButton.version: tracks.version,
              DetailButton.audio: tracks.audio,
              DetailButton.subtitles: tracks.subtitles,
            },
      fullWidthPrimary: !landscape,
      overflowAsMenu: overflowAsMenu,
      maxVisibleButtonsOverride: maxVisible,
      actionsExpanded: widget.actionsExpanded,
      onActionsExpandedChanged: widget.onActionsExpandedChanged,
      onExtrasPressed: showExtras ? _openExtrasModal : null,
      onCollectionsPressed: showCollections ? _openCollectionsModal : null,
      collectionsLabel: ownTitles.isEmpty
          ? null
          : collectionLabel(ownTitles, l10n),
    );
  }

  Future<void> _openExtrasModal() async {
    final l10n = AppLocalizations.of(context);
    final item = _vm.item;
    if (item == null) return;

    SpotlightModalContent buildContent() {
      return (
        title: l10n.detailSectionExtras,
        icon: Icons.video_library_outlined,
        sections: [
          for (final group in groupExtras(_vm.extras, l10n))
            SpotlightModalSection(
              id: 'extras_${group.key}',
              title: group.label,
              count: group.items.length,
              builder: (context, firstFocusNode) => SpotlightMediaGridSection(
                items: group.items,
                imageApi: _vm.imageApi,
                prefs: widget.prefs,
                aspectRatio: 16 / 9,
                landscapeCells: true,
                firstFocusNode: firstFocusNode,
                onItemTap: (extra) {
                  Navigator.of(context).pop(
                    () => _playExtra(extra),
                  );
                },
              ),
            ),
        ],
      );
    }

    await _openSectionModal(buildContent);
  }

  Future<void> _openCollectionsModal() {
    final l10n = AppLocalizations.of(context);
    final item = _vm.item;
    if (item != null && item.type == 'BoxSet') {
      return _openSectionModal(
        () => (
          title: item.name,
          icon: Icons.collections_bookmark_outlined,
          sections: [
            for (final (id, title, items) in collectionGroups(_vm, l10n))
              SpotlightModalSection(
                id: 'collection_items_$id',
                title: title,
                count: items.length,
                builder: (context, firstFocusNode) => SpotlightMediaGridSection(
                  items: items,
                  imageApi: _vm.imageApi,
                  prefs: widget.prefs,
                  firstFocusNode: firstFocusNode,
                  onItemTap: (entry) => Navigator.of(
                    context,
                  ).pop(() => _openCollectionItem(entry)),
                ),
              ),
          ],
        ),
        onNearEnd: () => unawaited(_vm.loadMoreCollectionItems()),
      );
    }
    unawaited(_vm.loadParentCollectionContents());
    SpotlightModalSection section(ParentCollection collection) {
      final items = [collection.boxSetItem, ...collection.items];
      return SpotlightModalSection(
        id: 'collection_${collection.id}',
        title: collection.name,
        count: items.length,
        builder: (context, firstFocusNode) => SpotlightMediaGridSection(
          items: items,
          imageApi: _vm.imageApi,
          prefs: widget.prefs,
          firstFocusNode: firstFocusNode,
          onItemTap: (entry) =>
              Navigator.of(context).pop(() => _openCollectionItem(entry)),
        ),
      );
    }

    return _openSectionModal(
      () => (
        title: l10n.detailSectionCollections,
        icon: Icons.collections_bookmark_outlined,
        sections: [
          for (final collection in _vm.parentCollections) section(collection),
        ],
      ),
    );
  }

  void _openCollectionItem(AggregatedItem entry) =>
      context.push(Destinations.item(entry.id, serverId: entry.serverId));

  Future<void> _openSectionModal(
    SpotlightModalContent Function() buildContent, {
    VoidCallback? onNearEnd,
  }) async {
    final initialContent = buildContent();
    if (initialContent.sections.isEmpty) return;

    final focusedNode = FocusManager.instance.primaryFocus;
    final action = await SpotlightSectionModal.show<VoidCallback>(
      context,
      title: initialContent.title,
      icon: initialContent.icon,
      sections: initialContent.sections,
      returnFocus: focusedNode,
      refreshOn: _vm,
      refresh: buildContent,
      onNearEnd: onNearEnd,
    );
    if (mounted && action != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          action();
        }
      });
    }
  }

  Future<void> _playExtra(AggregatedItem extra) async {
    final manager = GetIt.instance<PlaybackManager>();
    await launchPlayerWhilePreparing(
      context,
      manager: manager,
      destination: Destinations.videoPlayer,
      startPlayback: (launchSession) async {
        await runPlaybackStart(
          launchSession,
          () => manager.playItems([extra], startIndex: 0),
        );
        return true;
      },
    );
  }

  /// An episode carries the pickers as well, so arriving on one still leaves
  /// the rest of the show a press away.
  bool _hasEpisodes(AggregatedItem item) =>
      const {'Series', 'Season', 'Episode'}.contains(item.type);

  Widget? _buildEpisodes(
    AggregatedItem item,
    bool landscape, {
    double? maxHeight,
  }) {
    if (!_hasEpisodes(item)) return null;
    return MinimalistEpisodesSection(
      viewModel: _vm,
      prefs: widget.prefs,
      landscape: landscape,
      maxHeight: maxHeight,
      fixedHeight: true,
      details: widget.prefs.get(UserPreferences.minimalistEpisodeDetails),
      embx: widget.embx,
      episodesFocusNode: _episodesFocusNode,
      entryFocusNode: widget.initialFocusNode,
      onVerticalNavigation: (isUp) {
        if (isUp) {
          widget.initialFocusNode?.requestFocus();
          return true;
        }
        return false;
      },
    );
  }
}

typedef _TrackTexts = ({
  String version,
  String audio,
  String subtitles,
  String brief,
});

/// The EmbX page's scroll. Anything on the first screen asking to be brought
/// into view gets the page at the top instead, so moving between the buttons,
/// seasons and episodes never moves it, and coming back up from the sections
/// glides it home. Rows inside still scroll sideways as usual.
class _FirstScreenScroll extends ScrollController {
  _FirstScreenScroll(this.firstScreen, this.pageHold);

  final GlobalKey firstScreen;
  final PcPageHold pageHold;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => PlatformDetection.isPc
      ? _FirstScreenWheelPosition(
          firstScreen,
          stays: () => pageHold.holding,
          physics: physics,
          context: context,
          oldPosition: oldPosition,
        )
      : _FirstScreenPosition(
          firstScreen,
          physics: physics,
          context: context,
          oldPosition: oldPosition,
          initialPixels: initialScrollOffset,
          keepScrollOffset: keepScrollOffset,
          debugLabel: debugLabel,
        );
}

class _FirstScreenPosition extends ScrollPositionWithSingleContext
    with _HoldsFirstScreen {
  _FirstScreenPosition(
    this.firstScreen, {
    required super.physics,
    required super.context,
    super.oldPosition,
    super.initialPixels,
    super.keepScrollOffset,
    super.debugLabel,
  });

  @override
  final GlobalKey firstScreen;
}

/// The same with a mouse wheel's glide.
class _FirstScreenWheelPosition extends WheelScrollPosition
    with _HoldsFirstScreen {
  _FirstScreenWheelPosition(
    this.firstScreen, {
    super.stays,
    required super.physics,
    required super.context,
    super.oldPosition,
  });

  @override
  final GlobalKey firstScreen;
}

mixin _HoldsFirstScreen on ScrollPositionWithSingleContext {
  GlobalKey get firstScreen;

  @override
  Future<void> ensureVisible(
    RenderObject object, {
    double alignment = 0.0,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
    ScrollPositionAlignmentPolicy alignmentPolicy =
        ScrollPositionAlignmentPolicy.explicit,
    RenderObject? targetRenderObject,
  }) {
    final top = firstScreen.currentContext?.findRenderObject();
    RenderObject? node = object;
    while (node != null && node != top) {
      node = node.parent;
    }
    if (top == null || node == null) {
      return super.ensureVisible(
        object,
        alignment: alignment,
        duration: duration,
        curve: curve,
        alignmentPolicy: alignmentPolicy,
        targetRenderObject: targetRenderObject,
      );
    }
    if (pixels < 1) return Future<void>.value();
    return animateTo(
      0,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }
}

/// BK's main button while the rail rests on an episode still to air: its air
/// date, dimmed, since it only shows a state.
class _AirsPill extends StatelessWidget {
  final String date;

  const _AirsPill({required this.date});

  @override
  Widget build(BuildContext context) {
    final ink = AppColorScheme.onSurface;
    return Opacity(
      opacity: 0.5,
      child: Container(
        height: 38,
        constraints: const BoxConstraints(minWidth: 170),
        padding: const EdgeInsets.only(left: 12, right: 16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.10),
          borderRadius: AppRadius.circular(19),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.calendar_month_outlined, size: 22, color: ink),
            const SizedBox(width: 8),
            Text(
              AppLocalizations.of(context).gapAirsOn(date),
              maxLines: 1,
              style: TextStyle(
                color: ink,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
