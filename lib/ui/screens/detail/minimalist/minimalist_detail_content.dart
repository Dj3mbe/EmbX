import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:moonfin_design/moonfin_design.dart';
import 'package:playback_core/playback_core.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/models/episode_gap.dart';
import '../../../../data/services/clean_backdrop_service.dart';
import '../../../../data/services/rating_icon_provider.dart';
import '../../../../data/viewmodels/item_detail_view_model.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../preference/detail_section_layout.dart';
import '../../../../preference/user_preferences.dart';
import '../../../navigation/destinations.dart';
import '../../../navigation/playback_launcher.dart';
import '../../../widgets/live_tv/incomplete_recording.dart';
import '../../../widgets/logo_view.dart';
import '../../../widgets/offline_aware_image.dart';
import '../../../widgets/rating_display.dart';
import '../detail_backdrop.dart';
import '../detail_extras.dart';
import '../detail_layout_metrics.dart';
import '../detail_logo.dart';
import '../detail_page.dart';
import '../item_detail_screen.dart';
import '../spotlight/widgets/spotlight_modal_grids.dart';
import '../spotlight/widgets/spotlight_section_modal.dart';
import 'minimalist_landscape_layout.dart';
import 'minimalist_portrait_layout.dart';
import 'embx_detail_sections.dart';
import 'widgets/episode_gap_card.dart';
import 'widgets/minimalist_episodes_section.dart';
import '../../../../util/media_source_summary.dart';
import '../../../../util/original_title.dart';
import '../../../../util/playback_time_label.dart';
import '../../../../util/advisory_age.dart';
import '../../../../util/overview_text.dart';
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
  // EmbX's page: its first screen, and the scroll that keeps it at the top.
  final _firstScreenKey = GlobalKey();
  late final _embxScroll = _FirstScreenScroll(_firstScreenKey);

  // EmbX's backdrop, taken from TMDB where the server's has an overlay on it.
  String? _cleanFor;
  String? _cleanUrl;
  String? _tmdbLogo;
  double? _tmdbScore;
  bool _cleanResolved = false;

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
        .then((art) {
          if (!mounted || _cleanFor != key) return;
          setState(() {
            _cleanUrl = art?.backdrop;
            _tmdbLogo = art?.logo;
            _tmdbScore = art?.score;
            _cleanResolved = true;
          });
        });
  }

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _embxScroll.dispose();
    _episodesFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = _vm.item;
    if (item == null) return const SizedBox.shrink();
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
    final episodes = _hasEpisodes(item)
        ? _buildEpisodes(item, true, maxHeight: height * 0.34)
        : null;
    return Stack(
      fit: StackFit.expand,
      children: [
        _buildBackdrop(true),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xE6000000), Color(0x00000000)],
              stops: [0.25, 0.75],
            ),
          ),
        ),
        DetailHold(
          child: SingleChildScrollView(
            controller: _embxScroll,
            physics: const ClampingScrollPhysics(),
            child: Column(
              children: [
                // The first screen: title, buttons and episodes. What is
                // below it scrolls up into view.
                KeyedSubtree(
                  key: _firstScreenKey,
                  child: SizedBox(
                  height: height,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(64, 48, 64, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Spacer(),
                        _embxHeader(item),
                        const SizedBox(height: 16),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: _embxActions(item),
                        ),
                        if (episodes != null) ...[
                          const SizedBox(height: 16),
                          SizedBox(height: height * 0.34, child: episodes),
                        ],
                      ],
                    ),
                  ),
                  ),
                ),
                EmbxDetailSections(viewModel: _vm, prefs: widget.prefs),
              ],
            ),
          ),
        ),
      ],
    );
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
      return '${runCount(run)} · ${runAired(run)}';
    }
    final gap = gaps.single;
    final name = gap.name?.trim() ?? '';
    final about = widget.prefs.get(UserPreferences.hideUnwatchedEpisodeOverviews)
        ? ''
        : gap.overview?.trim() ?? '';
    if (about.isEmpty) return name.isEmpty ? gapTitle(gap) : name;
    return name.isEmpty ? about : '$name · $about';
  }

  Widget _embxHeader(AggregatedItem item) {
    final width = MediaQuery.sizeOf(context).width * 0.52;
    final gaps = _focusedGaps(item);
    final episode = item.type == 'Series' ? _vm.playEpisode : null;
    final episodeOverview = episode == null
        ? null
        : spoilerSafeOverview(episode, widget.prefs);
    final overview = gaps.isNotEmpty
        ? _gapOverview(gaps)
        : episodeOverview != null
        ? '${episode!.name} · $episodeOverview'
        : spoilerSafeOverview(item, widget.prefs, isSeerr: _vm.isSeerrOnly);
    final starring = [
      for (final person in item.people)
        if (person['Type'] == 'Actor' && person['Name'] != null)
          person['Name'] as String,
    ].take(4).join(', ');
    final soft = AppColorScheme.onSurface.withValues(alpha: 0.78);
    const shadow = [Shadow(blurRadius: 6, color: Color(0x66000000))];
    final title = item.type == 'Episode' || item.type == 'Season'
        ? (item.seriesName ?? item.name)
        : detailHeading(widget.prefs, item);
    final sections = DetailSectionVisibility.of(widget.prefs);
    final serverLogo = detailLogoRef(item, sections);
    // TMDB's logo from the lookup the backdrop already made: the server's can
    // carry a rating overlay, and many titles have none on the server.
    final tmdbLogo = sections.shows(DetailSection.logo) ? _tmdbLogo : null;
    final logoUrl =
        tmdbLogo ??
        (serverLogo == null
            ? null
            : _vm.imageApi.getLogoImageUrl(
                serverLogo.id,
                maxWidth: 700,
                tag: serverLogo.tag,
              ));
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (logoUrl != null)
            LogoView(
              imageUrl: logoUrl,
              maxWidth: width * 0.8,
              maxHeight: 130,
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
          if (overview != null) ...[
            const SizedBox(height: 8),
            Text(
              overview,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColorScheme.onSurface,
                fontSize: 16,
                height: 1.35,
                fontWeight: FontWeight.w400,
                shadows: shadow,
              ),
            ),
          ],
          if (starring.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Starring $starring',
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
  /// this server is IMDb's, then TMDB's and Rotten Tomatoes'.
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
    final episode = item.type == 'Series' ? _vm.playEpisode : null;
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
      final count = _vm.seasons.length;
      length = count == 0 ? null : '$count ${count == 1 ? 'Season' : 'Seasons'}';
    } else {
      final runtime = detailRuntimeForItem(item, source, episodes: _vm.episodes);
      length = runtime == null ? null : formatRuntimeShort(runtime);
    }
    return [
      if (item.productionYear != null) '${item.productionYear}',
      ?length,
      ..._embxScores(item, style),
      if (item.type == 'Movie') 'Movie' else 'TV Show',
      ...item.genres.take(3),
    ];
  }

  /// What will play: the version, the audio and the subtitles.
  /// The track line last drawn, kept while a browsed episode's files are on
  /// their way: they rarely differ from the last one's.
  Widget? _lastTrackLine;

  Widget _embxTrackLine(AggregatedItem item) {
    final source = selectedMediaSourceForItem(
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
          pending('VERSION'),
          pending('AUDIO'),
          pending('SUBTITLES'),
        ],
      );
    }
    final streams = mediaSourceStreams(source);
    Map<String, dynamic>? pick(String type) {
      final of = streams.where((s) => s['Type'] == type);
      return of.where((s) => s['IsDefault'] == true).firstOrNull ??
          of.firstOrNull;
    }

    final video = pick('Video');
    final audio = pick('Audio');
    final sub = streams
        .where((s) => s['Type'] == 'Subtitle' && s['IsDefault'] == true)
        .firstOrNull;
    final auto = widget.selectedMediaSourceId == null ? 'Auto' : 'Chosen';

    String language(Map<String, dynamic> s) =>
        (s['DisplayLanguage'] as String?) ??
        streamLanguageLabel(s['Language'] as String?, unknown: 'Unknown');

    final height = video?['Height'] as int?;
    final resolution = height == null
        ? null
        : height >= 2000
        ? '4K'
        : height >= 1000
        ? '1080p'
        : height >= 700
        ? '720p'
        : '${height}p';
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

    final version = [auto, ?resolution, ?range].join(' · ');
    final audioText = audio == null
        ? 'None'
        : [
            auto,
            language(audio),
            if (audio['Codec'] != null)
              '${audio['Codec']}'.toUpperCase(),
            ?layout,
          ].join(' · ');
    final subtitleText = [auto, sub == null ? 'None' : language(sub)].join(' · ');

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
      spacing: 22,
      runSpacing: 4,
      children: [
        part('VERSION', version),
        part('AUDIO', audioText),
        part('SUBTITLES', subtitleText),
      ],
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
    if (widget.embx && item != null) _loadCleanBackdrop(item);
    // Until TMDB has answered, EmbX shows no backdrop rather than the
    // server's, so the overlay never flashes up first.
    final serverBackdrop = item != null && item.backdropImageTags.isNotEmpty
        ? _vm.imageApi.getBackdropImageUrl(
            item.id,
            maxWidth: 1920,
            tag: item.backdropImageTags.first,
          )
        : null;
    final ownBackdrop = !widget.embx
        ? serverBackdrop
        : (_cleanUrl ?? (_cleanResolved ? serverBackdrop : null));

    const minAlpha = 0.35;
    const maxAlpha = 0.85;
    final alpha =
        minAlpha +
        (detailBackdropAmount(widget.prefs) / 25.0) * (maxAlpha - minAlpha);

    return RepaintBoundary(
      child: ValueListenableBuilder<String?>(
        valueListenable: widget.backdropUrl,
        builder: (context, value, _) {
          // EmbX keeps one backdrop, the clean one, rather than the
          // shuffle through the server's, which can carry overlays.
          final url = widget.embx ? ownBackdrop : value ?? ownBackdrop;
          return Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: AppColorScheme.background),
              DetailBackdropImage(
                url: url,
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
    final ownTitles = collectionGroups(_vm, widget.prefs, l10n);
    final showCollections = item?.type == 'BoxSet'
        ? ownTitles.isNotEmpty
        : !kidsMode &&
              sections.shows(DetailSection.collections) &&
              _vm.parentCollections.isNotEmpty;

    return DetailActionButtons(
      key: const ValueKey('minimalist-actions'),
      viewModel: _vm,
      itemId: _vm.item?.id,
      selectedMediaSourceId: widget.selectedMediaSourceId,
      onSelectedMediaSourceChanged: widget.onSelectedMediaSourceChanged,
      tvPlayFocusNode: widget.initialFocusNode,
      downTarget: hasEpisodes ? _episodesFocusNode : null,
      autoPlay: widget.autoPlay,
      modernStyle: true,
      embxRow: widget.embx,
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
            for (final (id, title, items) in collectionGroups(
              _vm,
              widget.prefs,
              l10n,
            ))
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
    final showMissing = _vm.showsMissingCollectionItems(widget.prefs);

    SpotlightModalSection section(ParentCollection collection) {
      final items = [
        collection.boxSetItem,
        ...(showMissing ? collection.itemsWithMissing : collection.items),
      ];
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

  // Titles the library lacks come from Seerr and open its request page.
  void _openCollectionItem(AggregatedItem entry) => context.push(
    entry.serverId == 'seerr'
        ? Destinations.seerrMedia(
            entry.id,
            mediaType: entry.seerrMediaType,
            title: entry.name,
          )
        : Destinations.item(entry.id, serverId: entry.serverId),
  );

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
  /// the rest of the show a press away. A show only in Seerr has its seasons
  /// there instead, when Seerr lists any.
  bool _hasEpisodes(AggregatedItem item) =>
      const {'Series', 'Season', 'Episode'}.contains(item.type) &&
      (!_vm.isSeerrOnly || _vm.seasons.isNotEmpty);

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

/// The EmbX page's scroll. Anything on the first screen asking to be brought
/// into view gets the page at the top instead, so moving between the buttons,
/// seasons and episodes never moves it, and coming back up from the sections
/// glides it home. Rows inside still scroll sideways as usual.
class _FirstScreenScroll extends ScrollController {
  _FirstScreenScroll(this.firstScreen);

  final GlobalKey firstScreen;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _FirstScreenPosition(
    firstScreen,
    physics: physics,
    context: context,
    oldPosition: oldPosition,
    initialPixels: initialScrollOffset,
    keepScrollOffset: keepScrollOffset,
    debugLabel: debugLabel,
  );
}

class _FirstScreenPosition extends ScrollPositionWithSingleContext {
  _FirstScreenPosition(
    this.firstScreen, {
    required super.physics,
    required super.context,
    super.oldPosition,
    super.initialPixels,
    super.keepScrollOffset,
    super.debugLabel,
  });

  final GlobalKey firstScreen;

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
              'Airs $date',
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
