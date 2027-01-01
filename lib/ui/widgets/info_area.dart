import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/intl.dart';
import 'package:server_core/server_core.dart';

import '../../data/models/aggregated_item.dart';
import '../../data/services/media_server_client_factory.dart';
import '../../data/services/ratings_service.dart';
import '../../data/services/title_handover.dart';
import '../../data/utils/video_range_label.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/current_app_localizations.dart';
import '../../preference/user_preferences.dart';
import '../../util/audio_labels.dart';
import '../../util/embx_build.dart';
import '../../util/image_fetch_priority.dart';
import '../../util/lab_timer.dart';
import '../../util/overview_text.dart';
import '../../util/playback_time_label.dart';
import '../../util/platform_detection.dart';
import '../../util/tv_ui_scale.dart';
import 'even_logo.dart';
import 'hero_logos.dart';

const _textShadows = [Shadow(blurRadius: 4, color: Colors.black54)];
const _myMediaSummarySeparator = ' \u2022 ';
const _myMediaSummaryMaxParts = 3;

final Map<String, String?> _myMediaSummaryCache = {};
final Map<String, Future<String?>> _myMediaSummaryRequests = {};

class _MyMediaSummaryTypeQuery {
  final List<String>? itemTypes;
  final _MyMediaSummaryLabel label;

  const _MyMediaSummaryTypeQuery({
    required this.itemTypes,
    required this.label,
  });
}

enum _MyMediaSummaryLabel {
  movie,
  collection,
  series,
  season,
  episode,
  album,
  track,
  video,
  playlist,
  book,
  audiobook,
  folder,
  channel,
}

/// What the hero calls [item]: an episode goes by its show's name, and its
/// facts lead with the episode itself.
String heroTitle(AggregatedItem item) {
  final seriesName = item.seriesName?.trim() ?? '';
  return item.type == 'Episode' && seriesName.isNotEmpty
      ? seriesName
      : item.displayTitle;
}

/// [item]'s description, or nothing where the viewer hides it.
String heroOverview(AggregatedItem item, UserPreferences prefs) =>
    prefs.get(UserPreferences.hideHomeMediaDescription) ||
        hidesUnwatchedEpisodeOverview(item, prefs)
    ? ''
    : cleanOverview(item.overview);

/// "S01E08", "Under and Alone", "58m", or "42m left" once started. For a film
/// "2024", "2h 47m", "IMDb 8.4", "Science Fiction". A library tile shows its
/// counts, [summary], instead. [narrow] leaves the genre out where the time
/// left needs its room.
List<String> heroFacts(
  AggregatedItem item,
  AppLocalizations l10n, {
  String? summary,
  bool narrow = false,
}) {
  final left = _timeLeft(item);
  final length = switch (item.runtime) {
    final runtime? when runtime.inMinutes > 0 => formatRuntimeShort(runtime),
    _ => null,
  };
  return [
    if (summary != null && summary.isNotEmpty)
      summary
    else if (item.type == 'Episode') ...[
      ?item.bkEpisodeCode,
      if (item.name.trim().isNotEmpty) item.name.trim(),
      if (left == null) ?length,
    ] else ...[
      if (item.productionYear case final year?) '$year',
      if (item.type != 'Series') ?length,
      ?_score(item),
      if (!narrow || left == null) ?item.genres.firstOrNull,
    ],
    if (left != null) l10n.bookTimeLeft(formatRuntimeShort(left)),
  ];
}

/// IMDb's score when the page has already fetched it, else the server's
/// own rating, which is TMDB's or TheTVDB's as often as IMDb's, so it
/// carries no source.
String? _score(AggregatedItem item) {
  final imdbId = RatingsService.imdbIdOf(item.rawData);
  final imdb = imdbId == null
      ? null
      : RatingsService.instance
            .answered(imdbId)
            ?.where((r) => r.source == 'imdb')
            .firstOrNull;
  if (imdb != null) return 'IMDb ${imdb.value.toStringAsFixed(1)}';
  final own = item.communityRating;
  return own == null || own <= 0 ? null : '★ ${own.toStringAsFixed(1)}';
}

Duration? _timeLeft(AggregatedItem item) {
  final runtime = item.runtime;
  if (runtime == null) return null;
  // Resume rows carry the position, not always the percentage.
  final position = item.playbackPosition;
  if (position != null && position > Duration.zero && position < runtime) {
    return runtime - position;
  }
  final played = item.playedPercentage;
  if (played == null || played <= 0 || played >= 100) return null;
  return runtime * ((100 - played) / 100);
}

class InfoArea extends StatefulWidget {
  final AggregatedItem? item;

  /// Draws a title that needs two lines smaller, and its artwork lower, where
  /// the page has buttons over the top of the band.
  final bool shrinkLongTitle;

  const InfoArea({super.key, this.item, this.shrinkLongTitle = false});

  /// The hero's band, the same for every title so the rows never move. Tall
  /// enough on TV for a two-line title at full size to clear the top bar,
  /// which leaves the next row showing its title and the top of its cards.
  static double fixedHeight({
    required bool isMobile,
    double desktopScale = 1.0,
  }) {
    final height = isMobile
        ? 184.0
        : PlatformDetection.isTV
        ? 280.0
        : 250.0;
    return height * desktopScale;
  }

  @override
  State<InfoArea> createState() => _InfoAreaState();
}

class _InfoAreaState extends State<InfoArea> {
  /// Whether a title has been on show since the page opened.
  bool _opened = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final isMobile = PlatformDetection.useMobileUi;
    final desktopScale = GetIt.instance<UserPreferences>()
        .get(UserPreferences.desktopUiScale)
        .scaleFactor;
    final fixedHeight = InfoArea.fixedHeight(
      isMobile: isMobile,
      desktopScale: desktopScale,
    );

    if (item == null) {
      return SizedBox(width: double.infinity, height: fixedHeight);
    }
    final opening = !_opened;
    _opened = true;

    return SizedBox(
      width: double.infinity,
      height: fixedHeight,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        layoutBuilder: (currentChild, previousChildren) => Stack(
          alignment: Alignment.topLeft,
          children: [...previousChildren, ?currentChild],
        ),
        child: _InfoAreaContent(
          key: ValueKey('${item.serverId}:${item.id}'),
          item: item,
          opening: opening,
          shrinkLongTitle: widget.shrinkLongTitle,
        ),
      ),
    );
  }
}

class _InfoAreaContent extends StatefulWidget {
  final AggregatedItem item;

  /// Whether it's the first title since the page opened.
  final bool opening;
  final bool shrinkLongTitle;

  const _InfoAreaContent({
    super.key,
    required this.item,
    required this.opening,
    required this.shrinkLongTitle,
  });

  @override
  State<_InfoAreaContent> createState() => _InfoAreaContentState();
}

class _InfoAreaContentState extends State<_InfoAreaContent> {
  final _prefs = GetIt.instance<UserPreferences>();
  String? _metadataSummary;
  String? _summaryLocaleName;

  @override
  void initState() {
    super.initState();
    _prefs.addListener(_onPrefsChanged);
    _scheduleDetails();
    _pickTitle();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final localeName = currentAppLocalizations().localeName;
    if (_summaryLocaleName == localeName) return;
    _summaryLocaleName = localeName;
    _metadataSummary = null;
    _loadMyMediaSummary();
  }

  @override
  void dispose() {
    _detailsTimer?.cancel();
    _openingTimer?.cancel();
    _prefs.removeListener(_onPrefsChanged);
    super.dispose();
  }

  void _onPrefsChanged() {
    if (!mounted) return;
    // Switched on while this title is up.
    if (_logo == null && _openingTimer == null) {
      _logo = HeroLogos.enabled(_prefs) ? HeroLogos.ready(widget.item) : null;
    }
    if (isEmbxLab && PlatformDetection.isTV) _noteTitle();
    setState(() {});
  }

  bool _isMyMediaLibraryItem(AggregatedItem item) {
    final collectionType = item.rawData['CollectionType'] as String?;
    return collectionType != null && collectionType.isNotEmpty;
  }

  String _summaryCacheKey(AggregatedItem item, String localeName) =>
      '$localeName:${item.serverId}:${item.id}';

  List<_MyMediaSummaryTypeQuery> _summaryTypeQueries(String? collectionType) {
    switch (collectionType?.toLowerCase()) {
      case 'movies':
        return const [
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Movie'],
            label: _MyMediaSummaryLabel.movie,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['BoxSet'],
            label: _MyMediaSummaryLabel.collection,
          ),
        ];
      case 'tvshows':
        return const [
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Series'],
            label: _MyMediaSummaryLabel.series,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Season'],
            label: _MyMediaSummaryLabel.season,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Episode'],
            label: _MyMediaSummaryLabel.episode,
          ),
        ];
      case 'music':
        return const [
          _MyMediaSummaryTypeQuery(
            itemTypes: ['MusicAlbum'],
            label: _MyMediaSummaryLabel.album,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Audio'],
            label: _MyMediaSummaryLabel.track,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Playlist'],
            label: _MyMediaSummaryLabel.playlist,
          ),
        ];
      case 'photos':
        return const [
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Folder', 'CollectionFolder', 'UserView'],
            label: _MyMediaSummaryLabel.folder,
          ),
        ];
      case 'homevideos':
        return const [
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Folder', 'CollectionFolder', 'UserView'],
            label: _MyMediaSummaryLabel.folder,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Video'],
            label: _MyMediaSummaryLabel.video,
          ),
        ];
      // Emby counts every collection again for each type asked of this
      // folder, so it only counts the collections.
      case 'boxsets':
        return const [
          _MyMediaSummaryTypeQuery(
            itemTypes: ['BoxSet'],
            label: _MyMediaSummaryLabel.collection,
          ),
        ];
      case 'playlists':
        return const [
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Playlist'],
            label: _MyMediaSummaryLabel.playlist,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Audio'],
            label: _MyMediaSummaryLabel.track,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Movie'],
            label: _MyMediaSummaryLabel.movie,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Episode'],
            label: _MyMediaSummaryLabel.episode,
          ),
        ];
      case 'books':
        return const [
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Book'],
            label: _MyMediaSummaryLabel.book,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['AudioBook'],
            label: _MyMediaSummaryLabel.audiobook,
          ),
        ];
      case 'livetv':
        return const [
          _MyMediaSummaryTypeQuery(
            itemTypes: ['LiveTvChannel'],
            label: _MyMediaSummaryLabel.channel,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Folder', 'CollectionFolder', 'UserView'],
            label: _MyMediaSummaryLabel.folder,
          ),
        ];
      case 'folders':
        return const [
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Folder', 'CollectionFolder', 'UserView'],
            label: _MyMediaSummaryLabel.folder,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Movie'],
            label: _MyMediaSummaryLabel.movie,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Series'],
            label: _MyMediaSummaryLabel.series,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Playlist'],
            label: _MyMediaSummaryLabel.playlist,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Audio'],
            label: _MyMediaSummaryLabel.track,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Book'],
            label: _MyMediaSummaryLabel.book,
          ),
        ];
      default:
        return const [
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Movie'],
            label: _MyMediaSummaryLabel.movie,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Series'],
            label: _MyMediaSummaryLabel.series,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['MusicAlbum'],
            label: _MyMediaSummaryLabel.album,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Audio'],
            label: _MyMediaSummaryLabel.track,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Playlist'],
            label: _MyMediaSummaryLabel.playlist,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Book'],
            label: _MyMediaSummaryLabel.book,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['BoxSet'],
            label: _MyMediaSummaryLabel.collection,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['Folder', 'CollectionFolder', 'UserView'],
            label: _MyMediaSummaryLabel.folder,
          ),
          _MyMediaSummaryTypeQuery(
            itemTypes: ['LiveTvChannel'],
            label: _MyMediaSummaryLabel.channel,
          ),
        ];
    }
  }

  Future<void> _loadMyMediaSummary() async {
    final summary = await _resolveMyMediaSummary(widget.item);
    if (!mounted || summary == null || summary.isEmpty) {
      return;
    }
    setState(() => _metadataSummary = summary);
  }

  Future<String?> _resolveMyMediaSummary(AggregatedItem item) async {
    if (!_isMyMediaLibraryItem(item)) return null;

    final l10n = currentAppLocalizations();
    final cacheKey = _summaryCacheKey(item, l10n.localeName);

    if (_myMediaSummaryCache.containsKey(cacheKey)) {
      return _myMediaSummaryCache[cacheKey];
    }

    final inFlightRequest = _myMediaSummaryRequests[cacheKey];
    if (inFlightRequest != null) {
      return inFlightRequest;
    }

    final request = _buildMyMediaSummary(item, l10n)
        .then((summary) {
          if (summary != null && summary.isNotEmpty) {
            _myMediaSummaryCache[cacheKey] = summary;
          }
          return summary;
        })
        .whenComplete(() {
          _myMediaSummaryRequests.remove(cacheKey);
        });
    _myMediaSummaryRequests[cacheKey] = request;
    return request;
  }

  Future<String?> _buildMyMediaSummary(
    AggregatedItem item,
    AppLocalizations l10n,
  ) async {
    final collectionType = item.rawData['CollectionType'] as String?;
    final queries = _summaryTypeQueries(collectionType);

    final clientFactory = GetIt.instance<MediaServerClientFactory>();
    final client =
        clientFactory.getClientIfExists(item.serverId) ??
        clientFactory.getActiveClient();

    final parts = <String>[];
    for (final query in queries) {
      final count = await _countItems(
        client: client,
        parentId: item.id,
        itemTypes: query.itemTypes,
      );
      final part = _summaryPartForCount(
        l10n: l10n,
        count: count,
        label: query.label,
      );
      if (part != null && part.isNotEmpty) {
        parts.add(part);
        if (parts.length >= _myMediaSummaryMaxParts) {
          break;
        }
      }
    }

    if (parts.isEmpty) {
      return null;
    }
    return parts.join(_myMediaSummarySeparator);
  }

  Future<int> _countItems({
    required MediaServerClient client,
    required String parentId,
    required List<String>? itemTypes,
  }) async {
    try {
      final response = await client.itemsApi.getItems(
        parentId: parentId,
        recursive: true,
        includeItemTypes: itemTypes,
        startIndex: 0,
        limit: 1,
        enableTotalRecordCount: true,
      );
      return (response['TotalRecordCount'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  String? _summaryPartForCount({
    required AppLocalizations l10n,
    required int count,
    required _MyMediaSummaryLabel label,
  }) {
    if (count <= 0) return null;
    switch (label) {
      case _MyMediaSummaryLabel.movie:
        return '$count ${count == 1 ? l10n.movie : l10n.movies}';
      case _MyMediaSummaryLabel.collection:
        return '$count ${count == 1 ? l10n.collection : l10n.collections}';
      case _MyMediaSummaryLabel.series:
        return '$count ${l10n.series}';
      case _MyMediaSummaryLabel.season:
        return '$count ${count == 1 ? l10n.season : l10n.seasons}';
      case _MyMediaSummaryLabel.episode:
        return l10n.episodeCount(count);
      case _MyMediaSummaryLabel.album:
        return '$count ${count == 1 ? l10n.album : l10n.albums}';
      case _MyMediaSummaryLabel.track:
        return l10n.trackCount(count);
      case _MyMediaSummaryLabel.video:
        return '$count ${l10n.video}';
      case _MyMediaSummaryLabel.playlist:
        return '$count ${count == 1 ? l10n.playlist : l10n.playlists}';
      case _MyMediaSummaryLabel.book:
        return l10n.booksCount(count);
      case _MyMediaSummaryLabel.audiobook:
        return l10n.audiobookCountLabel(count);
      case _MyMediaSummaryLabel.folder:
        return '$count ${count == 1 ? l10n.folder : l10n.folders}';
      case _MyMediaSummaryLabel.channel:
        return '$count ${l10n.channels}';
    }
  }

  /// The focused title's streams and people, which Home rows don't carry,
  /// fetched once the hero has rested on it. Kept for the session.
  static final Map<String, AggregatedItem> _details = {};
  static const _detailsKept = 60;
  static const _detailsDelay = Duration(milliseconds: 350);
  Timer? _detailsTimer;

  void _scheduleDetails() {
    final item = widget.item;
    if (_isMyMediaLibraryItem(item)) return;
    if (_details.containsKey(_detailsKey(item))) return;
    _detailsTimer = Timer(_detailsDelay, _loadDetails);
  }

  static String _detailsKey(AggregatedItem item) =>
      '${item.serverId}:${item.id}';

  Future<void> _loadDetails() async {
    final item = widget.item;
    final factory = GetIt.instance<MediaServerClientFactory>();
    final client =
        factory.getClientIfExists(item.serverId) ?? factory.getActiveClient();
    try {
      // Asked as the title page asks, so the page can open on this answer.
      final title = client.itemsApi.getItem(item.id).then((raw) {
        TitleHandover.give(
          userId: client.userId,
          serverId: item.serverId,
          itemId: item.id,
          raw: raw,
        );
        return raw;
      });
      // A show has no file of its own: its newest episode's stands for it.
      final (page, episode) = await (
        title,
        item.type == 'Series'
            ? _newestEpisodeFile(client, item.id)
            : Future<Map<String, dynamic>?>.value(),
      ).wait;
      final raw = {
        ...page,
        if (episode != null) ...{
          'MediaSources': episode['MediaSources'],
          'MediaStreams': episode['MediaStreams'],
        },
      };
      if (_details.length >= _detailsKept) {
        _details.remove(_details.keys.first);
      }
      _details[_detailsKey(item)] = AggregatedItem(
        id: item.id,
        serverId: item.serverId,
        rawData: raw,
      );
      if (mounted) setState(() {});
    } catch (_) {
      // The hero still has what the row gave it.
    }
  }

  /// The newest episode with a file, for a show's resolution and audio.
  static Future<Map<String, dynamic>?> _newestEpisodeFile(
    MediaServerClient client,
    String seriesId,
  ) async {
    try {
      final response = await client.itemsApi.getItems(
        parentId: seriesId,
        recursive: true,
        includeItemTypes: const ['Episode'],
        sortBy: 'DateCreated',
        sortOrder: 'Descending',
        limit: 3,
        fields: 'MediaSources,MediaStreams',
        enableTotalRecordCount: false,
      );
      final items = response['Items'];
      if (items is! List) return null;
      for (final episode in items) {
        if (episode is Map<String, dynamic> &&
            episode['MediaStreams'] is List &&
            (episode['MediaStreams'] as List).isNotEmpty) {
          return episode;
        }
      }
    } catch (_) {}
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final details = _details[_detailsKey(item)];
    final l10n = AppLocalizations.of(context);
    final scale = _prefs.get(UserPreferences.desktopUiScale).scaleFactor;
    double box(double px) => tvPx(px) * scale;

    final overview = heroOverview(item, _prefs);
    final credits = _credits(details ?? item);
    final badges = details == null ? const <String>[] : _badges(details);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: box(880)),
          child: _title(item, box),
        ),
        SizedBox(height: box(10)),
        _metaLine(item, details?.officialRating ?? item.officialRating, l10n, box),
        if (overview.isNotEmpty) ...[
          SizedBox(height: box(8)),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box(780)),
            child: Text(
              overview,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: tvPx(29),
                height: 1.35,
                shadows: _textShadows,
              ),
            ),
          ),
        ],
        // The line is filled in by the detail fetch a moment after the hero
        // lands. Its room is kept from the start, as the hero is anchored to
        // the bottom and anything that appears later would push it all up.
        if (_hasCredits(item)) ...[
          SizedBox(height: box(6)),
          SizedBox(
            height: box(36),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                credits,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: tvPx(28),
                  fontWeight: FontWeight.w500,
                  shadows: _textShadows,
                ),
              ),
            ),
          ),
        ],
        SizedBox(height: box(12)),
        SizedBox(
          height: box(34),
          child: Row(
            children: [
              for (final badge in badges) ...[
                _HeroChip(badge, fontSize: tvPx(21)),
                SizedBox(width: box(8)),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// The title's artwork. Settled when the hero lands: artwork that isn't
  /// ready by then waits for the next visit, as swapping it in would make the
  /// title jump.
  HeroLogo? _logo;

  /// A page's first hero has had no time to get ready, so it holds its title
  /// back for a moment.
  static const _openingWait = Duration(milliseconds: 1500);
  Timer? _openingTimer;

  void _noteTitle() => LabTimer.note(
    'Title art: ${_logo != null && HeroLogos.enabled(_prefs) ? 'shown' : HeroLogos.missing(widget.item, _prefs)}',
    replacing: 'Title art:',
  );

  void _pickTitle() {
    if (HeroLogos.enabled(_prefs)) _logo = HeroLogos.ready(widget.item);
    if (isEmbxLab && PlatformDetection.isTV) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _noteTitle());
    }
    if (!HeroLogos.enabled(_prefs) || _logo != null || !widget.opening) return;
    void settle(HeroLogo? logo) {
      if (_openingTimer == null || !mounted) return;
      _openingTimer?.cancel();
      setState(() {
        _openingTimer = null;
        _logo = logo;
      });
      _noteTitle();
    }

    _openingTimer = Timer(_openingWait, () => settle(null));
    unawaited(
      HeroLogos.load(
        widget.item,
        _prefs,
        priority: ImageFetchPriority.high,
      ).then(settle),
    );
  }

  Widget _title(AggregatedItem item, double Function(double) box) {
    final text = HeroTitle(
      heroTitle(item),
      shrinkLong: widget.shrinkLongTitle,
    );
    if (_openingTimer != null) return Opacity(opacity: 0, child: text);
    final logo = _logo;
    if (logo == null || !HeroLogos.enabled(_prefs)) return text;
    // Under a page's buttons there is only room for the height of its shrunk
    // lettering.
    final max = Size(box(680), box(widget.shrinkLongTitle ? 125 : 190));
    return SizedBox.fromSize(
      size: max,
      child: Image(
        image: logo.image,
        fit: BoxFit.contain,
        frameBuilder: (_, child, _, _) => EvenLogo(
          area: box(300) * box(300),
          max: max,
          content: logo.content,
          child: child,
        ),
        errorBuilder: (_, _, _) =>
            Align(alignment: Alignment.bottomLeft, child: text),
      ),
    );
  }

  /// When a started title would finish if resumed now, on a TV.
  String? _endsAt(AggregatedItem item) {
    final left = PlatformDetection.isTV ? _timeLeft(item) : null;
    if (left == null) return null;
    return formatPlaybackEndsAt(
      context,
      position: Duration.zero,
      duration: left,
      use24Hour: _prefs.get(UserPreferences.use24HourClock),
    );
  }

  /// The age rating, then [heroFacts] and the end time.
  Widget _metaLine(
    AggregatedItem item,
    String? rating,
    AppLocalizations l10n,
    double Function(double) box,
  ) {
    return Row(
      children: [
        if (rating != null && rating.isNotEmpty) ...[
          _HeroChip(rating, fontSize: tvPx(21), outlined: true),
          SizedBox(width: box(10)),
        ],
        Flexible(
          child: Text(
            [
              ...heroFacts(item, l10n, summary: _metadataSummary),
              ?_endsAt(item),
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: tvPx(28),
              fontWeight: FontWeight.w600,
              shadows: _textShadows,
            ),
          ),
        ),
      ],
    );
  }

  /// Whether the hero has a credits line to fill: a library tile or a Seerr
  /// request never gets one, so those keep no room for it.
  bool _hasCredits(AggregatedItem item) =>
      !_isMyMediaLibraryItem(item);

  /// The air date and the first three actors, as far as they're known.
  static String _credits(AggregatedItem item) {
    final date = item.premiereDate;
    final actors = [
      for (final person in item.people)
        if (person['Type'] == 'Actor' && person['Name'] is String)
          person['Name'] as String,
    ].take(3);
    return [
      if (date != null) DateFormat.yMMMd().format(date.toLocal()),
      if (actors.isNotEmpty) actors.join(', '),
    ].join(' · ');
  }

  /// 4K, Dolby Vision or HDR, then the audio, the way BK shows them.
  static List<String> _badges(AggregatedItem item) {
    final streams = item.mediaStreams;
    final video = streams.where((s) => s['Type'] == 'Video').firstOrNull;
    final audio = streams.where((s) => s['Type'] == 'Audio').firstOrNull;
    final badges = <String>[];
    if (item.videoResolution case final resolution?) {
      badges.add(resolution.toUpperCase());
    }
    if (video != null) {
      final ranges = videoRangeBadges(video);
      if (ranges.any((range) => range.startsWith('DV'))) {
        badges.add('DOLBY VISION');
      } else {
        badges.addAll(ranges.where((range) => range != 'SDR'));
      }
    }
    if (audio != null) {
      final label = audioLabelFromProfileCodec(
        audio['Profile'] as String?,
        audio['Codec'] as String?,
      );
      final layout = _channelLayout(audio['Channels']);
      final text = [?label, ?layout].join(' ').toUpperCase();
      if (text.isNotEmpty) badges.add(text);
    }
    return badges;
  }

  static String? _channelLayout(Object? channels) => switch (channels) {
    8 => '7.1',
    6 => '5.1',
    2 => 'STEREO',
    1 => 'MONO',
    _ => null,
  };
}

/// A small boxed label in the hero, filled or outlined.
/// The hero's title, on up to two lines.
@visibleForTesting
class HeroTitle extends StatelessWidget {
  const HeroTitle(this.title, {super.key, this.shrinkLong = false});

  final String title;
  final bool shrinkLong;

  static final _style = TextStyle(
    color: Colors.white,
    fontSize: tvPx(88),
    fontWeight: FontWeight.w900,
    height: 1.05,
    letterSpacing: -1.2,
    shadows: _textShadows,
  );
  static final _longStyle = _style.copyWith(fontSize: tvPx(56));

  @override
  Widget build(BuildContext context) {
    if (!shrinkLong) return _text(_style);
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(
            text: title,
            style: DefaultTextStyle.of(context).style.merge(_style),
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout(maxWidth: constraints.maxWidth);
        final long = painter.didExceedMaxLines;
        painter.dispose();
        return _text(long ? _longStyle : _style);
      },
    );
  }

  Widget _text(TextStyle style) => Text(
    title,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: style,
  );
}

class _HeroChip extends StatelessWidget {
  const _HeroChip(this.text, {required this.fontSize, this.outlined = false});

  final String text;
  final double fontSize;
  final bool outlined;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: fontSize * 0.5, vertical: 1),
    decoration: BoxDecoration(
      color: outlined ? null : Colors.white.withValues(alpha: 0.16),
      border: Border.all(
        color: Colors.white.withValues(alpha: outlined ? 0.8 : 0.35),
      ),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: Colors.white,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
      ),
    ),
  );
}
