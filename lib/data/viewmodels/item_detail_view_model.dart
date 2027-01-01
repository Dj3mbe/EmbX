import '../../util/lab_timer.dart';
import '../../util/last_step.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:playback_core/playback_core.dart';
import 'package:server_core/server_core.dart';
import 'package:dio/dio.dart';

import '../../l10n/current_app_localizations.dart';
import '../../preference/detail_section_layout.dart';
import '../../preference/preference_constants.dart';
import '../../preference/user_preferences.dart';
import '../models/aggregated_item.dart';
import '../models/episode_gap.dart';
import '../services/blocked_content_gate.dart';
import '../services/clean_backdrop_service.dart';
import '../services/row_data_source.dart';
import '../repositories/item_mutation_repository.dart';
import '../repositories/mdblist_repository.dart';
import '../repositories/tmdb_repository.dart';
import '../utils/blocked_ratings.dart';
import '../utils/episode_cast_utils.dart';
import '../utils/merged_copies.dart';
import '../utils/playlist_utils.dart';
import '../../util/episode_playability.dart';
import '../../util/platform_detection.dart';
import '../../util/trace.dart';
import '../services/newest_first_shows.dart';
import '../services/plugin_sync_service.dart';
import '../services/title_handover.dart';
import '../services/user_data_sync.dart';
import '../models/upcoming_episode_info.dart';
import '../services/upcoming_episode_service.dart';
import '../../playback/pc_auto_version.dart';
import '../../ui/screens/playback/tv/tv_play_versions.dart';

enum CollectionSortOption {
  server,
  alphabetical,
  releaseAscending,
  releaseDescending,
  custom,
}

/// Lightweight metadata entry used to build and re-sort the flat playlist index
/// without holding full [AggregatedItem] objects in memory.
class _PlaylistItemIndexEntry {
  final String id;
  final String name;
  final DateTime? premiereDate;
  final int? productionYear;

  const _PlaylistItemIndexEntry({
    required this.id,
    required this.name,
    this.premiereDate,
    this.productionYear,
  });

  static int compareReleaseAscending(
    _PlaylistItemIndexEntry a,
    _PlaylistItemIndexEntry b,
  ) {
    final aDate =
        a.premiereDate ??
        (a.productionYear != null ? DateTime(a.productionYear!) : null);
    final bDate =
        b.premiereDate ??
        (b.productionYear != null ? DateTime(b.productionYear!) : null);
    if (aDate == null && bDate == null) {
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    }
    if (aDate == null) return 1;
    if (bDate == null) return -1;
    final byDate = aDate.compareTo(bDate);
    if (byDate != 0) return byDate;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }
}

enum ItemDetailState { loading, ready, blocked, error }

/// Why a delete request failed.
///
/// [detail] is a short status line safe to show the user. The raw response
/// body never travels here because it can leak server paths.
class DeleteItemFailure {
  final int? statusCode;
  final String? detail;

  const DeleteItemFailure({this.statusCode, this.detail});
}

class ParentCollection {
  final String id;
  final String name;

  /// The collection itself as an item, for a grid cell that opens it.
  final AggregatedItem boxSetItem;

  /// The collection's library members, in release order. Empty until
  /// [ItemDetailViewModel.loadParentCollectionContents] when the page asked
  /// for the collections alone.
  final List<AggregatedItem> items;

  ParentCollection({
    required this.id,
    required this.name,
    required this.boxSetItem,
    required this.items,
  });

  ParentCollection withItems(List<AggregatedItem> updated) =>
      ParentCollection(
        id: id,
        name: name,
        boxSetItem: boxSetItem,
        items: updated,
      );
}

/// The collection BK gives a film its own row for: its series, a TMDB
/// collection with at least one other film, the one TMDB names for the film
/// when the server has that. Lists the server builds itself, which carry no
/// TMDB id (charts, holidays), stay under Also in.
ParentCollection? filmSeriesOf(
  AggregatedItem item,
  List<ParentCollection> collections,
) {
  if (item.type != 'Movie') return null;
  final own = item.providerId('TmdbCollection');
  ParentCollection? best;
  for (final collection in collections) {
    if (collection.items.length < 2) continue;
    final tmdb = collection.boxSetItem.providerId('Tmdb');
    if (tmdb == null) continue;
    if (tmdb == own) return collection;
    if (best == null || collection.items.length < best.items.length) {
      best = collection;
    }
  }
  return best;
}

/// What reading the contents of the collections found for a title showed.
class CollectionChecks {
  /// The most titles in one of them.
  int largest = 0;

  /// The ones that don't hold the title after all, by name.
  final notIn = <String>[];

  int failed = 0;
}

/// EmbX Lab's line on the Also in lookup: how many of the collections found
/// hold the title, and the seconds finding them and reading their contents
/// took, each left out when it wasn't part of the wait. [how] says when the
/// server didn't find them itself.
String alsoInLine({
  required int shown,
  required int found,
  double? foundIn,
  CollectionChecks? checks,
  double? checkedIn,
  String? how,
}) => [
  'Also in: $shown of $found',
  if (foundIn != null) 'found ${foundIn.toStringAsFixed(2)}s',
  if (checkedIn != null) 'contents ${checkedIn.toStringAsFixed(2)}s',
  if (checks != null) ...[
    'largest ${checks.largest}',
    if (checks.failed > 0) '${checks.failed} failed',
    if (checks.notIn.isNotEmpty) 'not in ${checks.notIn.join(' / ')}',
  ],
  ?how,
].join(', ');

/// Where the detail page's similar-titles list came from, so a section can be
/// named for the source that produced it.
enum SimilarSource { jellyfin, embx, tmdb }

// How many cards the More Like This row draws, so every source is asked for
// the same count.
const int _similarLimit = 20;

/// Which engine fills a detail page's "More like this" row.
///
/// The setting's default, EmbX Recommends, matches genres across the
/// library on the device. Kids mode keeps the local algorithm and its
/// parental-rating cap.
@visibleForTesting
RecommendationSystemSource similarItemsSource({
  required RecommendationSystemSource setting,
  required bool kidsMode,
}) {
  if (kidsMode) return RecommendationSystemSource.local;
  return setting;
}

/// Two lists of picks as one, [primary] first, with nothing in it twice and
/// no more than [limit] of them.
@visibleForTesting
List<AggregatedItem> mergeRecommendations(
  List<AggregatedItem> primary,
  List<AggregatedItem> secondary,
  int limit,
) {
  final seen = <String>{};
  return [
    for (final item in [...primary, ...secondary])
      if (seen.add(item.id)) item,
  ].take(limit).toList();
}

class ItemDetailViewModel extends ChangeNotifier {
  // ProviderIds: an episode's own IMDb id, for its scores on the show page.
  static const _episodeOverviewFields =
      'Overview,RunTimeTicks,UserData,ProviderIds';

  final MediaServerClient _client;
  final ItemMutationRepository _mutations;
  final MdbListRepository _mdbListRepository;
  final TmdbRepository _tmdbRepository;

  final String itemId;

  /// The version the viewer picked in the version selector.
  String? pickedMediaSourceId;

  /// The season the viewer was browsing when they opened this item. Only set
  /// when it differs from the item's own season, which happens for a special
  /// that DisplaySpecialsWithinSeasons lists inside a regular season.
  final String? contextSeasonId;

  /// The copy of this item the card that opened the page already held. It
  /// lets the page go up at once while the full item loads behind it.
  AggregatedItem? _cardItem;

  String? _resolvedEpisodesSeasonId;

  /// The season [episodes] was actually loaded from, so callers queue playback
  /// and build links against the list that is on screen.
  String? get effectiveSeasonId {
    final item = _item;
    if (item == null) return _resolvedEpisodesSeasonId ?? contextSeasonId;
    if (item.type == 'Season') return itemId;
    return _resolvedEpisodesSeasonId ?? contextSeasonId ?? item.seasonId;
  }

  ItemDetailState _state = ItemDetailState.loading;
  ItemDetailState get state => _state;

  /// Whether [item] is still the card's copy rather than the full item, so
  /// nothing should act on it yet.
  bool _isCardCopy = false;
  bool get isCardCopy => _isCardCopy;

  AggregatedItem? _item;
  AggregatedItem? get item => _item;

  int? _selectedAudioIndex;
  int? get selectedAudioIndex => _selectedAudioIndex;
  set selectedAudioIndex(int? value) {
    if (_selectedAudioIndex != value) {
      _selectedAudioIndex = value;
      GetIt.instance<UserPreferences>().setItemAudioStreamIndex(itemId, value);
      notifyListeners();
    }
  }

  int? _selectedSubtitleIndex;
  int? get selectedSubtitleIndex => _selectedSubtitleIndex;
  set selectedSubtitleIndex(int? value) {
    if (_selectedSubtitleIndex != value) {
      _selectedSubtitleIndex = value;
      GetIt.instance<UserPreferences>().setItemSubtitleStreamIndex(itemId, value);
      notifyListeners();
    }
  }

  List<AggregatedItem> _similar = const [];
  List<AggregatedItem> get similar => _similar;
  List<TmdbReview> _reviews = const [];
  List<TmdbReview> get reviews => _reviews;
  bool _similarInitialLoadComplete = false;
  bool get similarInitialLoadComplete => _similarInitialLoadComplete;

  SimilarSource _similarSource = SimilarSource.jellyfin;

  /// Where [similar] came from, for a label that matches the list.
  SimilarSource get similarSource => _similarSource;

  List<AggregatedItem> _filmography = const [];
  List<AggregatedItem> get filmography => _filmography;

  bool _filmographyAnswered = false;

  /// Whether the server answered, or failed to, so an empty list means none.
  bool get filmographyAnswered => _filmographyAnswered;

  bool _filmographyComplete = false;

  /// Whether [filmography] holds every film and show rather than the newest.
  bool get filmographyComplete => _filmographyComplete;

  bool _filmographyEpisodesComplete = false;

  /// The same for the person's episodes.
  bool get filmographyEpisodesComplete => _filmographyEpisodesComplete;

  Future<void>? _earlyFilmography;

  TmdbPersonAccounts? _personAccounts;
  TmdbPersonAccounts? get personAccounts => _personAccounts;

  List<AggregatedItem> _seasons = const [];
  List<AggregatedItem> get seasons => _seasons;

  bool _seasonsLoaded = false;

  /// Whether the seasons fetch has finished, however it went. An empty
  /// [seasons] says nothing on its own until this is true, so callers can tell
  /// a load still in flight from a series that really has none.
  bool get seasonsLoaded => _seasonsLoaded;

  List<AggregatedItem> _episodes = const [];
  List<AggregatedItem> get episodes => _episodes;

  bool _episodesLoaded = false;

  /// The [seasonsLoaded] contract, for [episodes].
  bool get episodesLoaded => _episodesLoaded;

  List<AggregatedItem> _seriesEpisodes = const [];
  bool _seriesEpisodesRequested = false;
  bool _seriesEpisodesLoaded = false;

  /// Whether [seriesEpisodes] has arrived. Unlike [seasonsLoaded] this only
  /// turns true on a fetch that worked, because a failed one is tried again.
  bool get seriesEpisodesLoaded => _seriesEpisodesLoaded;

  /// Whether the last [loadAllSeriesEpisodes] failed. It doesn't notify, so
  /// a caller that wants to show the failure awaits the load and reads this.
  bool get seriesEpisodesFailed => _seriesEpisodesFailed;
  bool _seriesEpisodesFailed = false;

  /// All episodes of a Series across every season, in the server's
  /// season/episode order. Empty until [loadAllSeriesEpisodes] completes.
  List<AggregatedItem> get seriesEpisodes => _seriesEpisodes;

  /// The season up next of a long show, there before [seriesEpisodes] is, for
  /// a page that opens on it. Empty once the whole list is in, and where only
  /// that list says what to open on.
  List<AggregatedItem> get seasonAhead =>
      _seriesEpisodes.isNotEmpty || newestFirst || _arrival != null
      ? const []
      : _seasonAhead;
  List<AggregatedItem> _seasonAhead = const [];
  bool _wantsSeasonAhead = false;
  bool _seasonAheadAsked = false;

  /// Shorter shows have their whole list in about as soon as one season.
  static const _longShowFrom = 60;

  /// Compares two episodes by season ([AggregatedItem.parentIndexNumber]),
  /// episode number ([AggregatedItem.indexNumber]), and finally [AggregatedItem.name]
  /// as a tie-breaker.
  static int compareEpisodes(AggregatedItem a, AggregatedItem b) {
    final sa = a.parentIndexNumber ?? 0;
    final sb = b.parentIndexNumber ?? 0;
    if (sa != sb) return sa.compareTo(sb);
    final ea = a.indexNumber ?? 0;
    final eb = b.indexNumber ?? 0;
    if (ea != eb) return ea.compareTo(eb);
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  /// Compares two special features by index number ([AggregatedItem.indexNumber]),
  /// and finally [AggregatedItem.name] as a tie-breaker.
  static int compareFeatures(AggregatedItem a, AggregatedItem b) {
    final ea = a.indexNumber ?? 0;
    final eb = b.indexNumber ?? 0;
    if (ea != eb) return ea.compareTo(eb);
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  AggregatedItem? _nextUp;
  AggregatedItem? get nextUp => _nextUp;

  /// The first unplayed episode of a show Emby has no next up for, which is
  /// any show not yet started. Carries the file versions the button row lists.
  AggregatedItem? _firstUnplayed;

  /// The episode Play will start: the one for the season being browsed, else
  /// the next up, else the first unplayed.
  AggregatedItem? get playEpisode => _browsedEpisode ?? _baseEpisode;

  AggregatedItem? get _baseEpisode => _nextUp ?? _firstUnplayed;

  /// The episode the show's page opened on, whatever is being browsed since.
  AggregatedItem? get openingEpisode => _baseEpisode;

  /// The season Play is on: the one the tabs are on, else the one up next.
  AggregatedItem? get playSeason {
    final number = playEpisode?.parentIndexNumber;
    if (number == null) return null;
    return seasons.where((s) => s.indexNumber == number).firstOrNull;
  }

  /// Marks [playSeason] watched, or unwatched when it already is.
  Future<void> togglePlaySeasonPlayed() async {
    final season = playSeason;
    if (season == null) return;
    try {
      await _mutations.setPlayed(season.id, isPlayed: !season.isPlayed);
      _userDataStale = true;
      await syncUserDataIfStale();
      notifyListeners();
    } catch (_) {}
  }

  /// A show's header tells the show's own story until the viewer moves to a
  /// season or an episode, as BK's does; More > Show Series Info goes back.
  bool get showsSeriesInfo => _item?.type == 'Series' && _seriesInfo;
  bool _seriesInfo = true;

  /// The header goes back to the show, and Play to the episode up next.
  void showSeriesInfo() {
    _seriesInfo = true;
    _leaveGaps();
    if (_browsedEpisode != null) {
      browseSeason(null);
    } else {
      notifyListeners();
    }
  }

  /// Whether the season tabs are on a season other than the one up next.
  bool get browsingOtherSeason => _browsedEpisode != null;

  /// The episode Play starts for a season other than the one up next, from
  /// the season tabs. Its files follow a moment later, so that moving across
  /// the tabs costs nothing until the viewer stops.
  AggregatedItem? _browsedEpisode;
  Timer? _browseTimer;
  int _browseRequest = 0;

  /// The season tabs moved to [number]. Play, the header and the file lines
  /// follow it: the season's first episode still to watch, or its first.
  void browseSeason(int? number) {
    if (number != null && _seriesInfo) {
      _seriesInfo = false;
      notifyListeners();
    }
    if (_leaveGaps()) notifyListeners();
    final base = _baseEpisode;
    if (base == null) return;
    if (number == null || number == base.parentIndexNumber) {
      if (_browsedEpisode == null) return;
      _browseTimer?.cancel();
      _browseRequest++;
      _browsedEpisode = null;
      notifyListeners();
      unawaited(_behindThePage(_loadCrossLibraryCopies));
      return;
    }
    final inSeason = [
      for (final e in _seriesEpisodes)
        if (e.parentIndexNumber == number) e,
    ]..sort((a, b) => (a.indexNumber ?? 0).compareTo(b.indexNumber ?? 0));
    if (inSeason.isEmpty) return;
    final pick =
        inSeason.where((e) => !e.isPlayed && (e.playbackPositionTicks ?? 0) > 0)
            .firstOrNull ??
        inSeason.where((e) => !e.isPlayed).firstOrNull ??
        inSeason.first;
    _browseTo(pick);
  }

  /// Whether this show can list its seasons and episodes newest first.
  bool get offersNewestFirst => _offersNewestFirst;
  bool _offersNewestFirst = false;

  bool get newestFirst => NewestFirstShows.isOn(
    GetIt.instance<UserPreferences>(),
    _item?.type == 'Series' ? itemId : _item?.seriesId,
  );

  /// Play goes back to the episode up next, which the order doesn't change.
  Future<void> toggleNewestFirst() {
    browseSeason(null);
    return NewestFirstShows.toggle(GetIt.instance<UserPreferences>(), itemId);
  }

  Future<void> _loadNewestFirst() async {
    final offered = await NewestFirstShows.offeredFor(_client, itemId);
    if (_isDisposed || offered == _offersNewestFirst) return;
    _offersNewestFirst = offered;
    notifyListeners();
  }

  /// The episode up next, whatever the rail or the tabs have picked.
  AggregatedItem? get upNextEpisode => _baseEpisode;

  /// Set by the page's Play button: plays [playEpisode] the way Play would,
  /// and ends once the player has closed.
  Future<void> Function()? playPicked;

  /// The episode picked in the rail, by focus or to play it: Play, the header
  /// and the file lines follow it, as they do a season tab.
  void browseEpisode(AggregatedItem episode) {
    if (_seriesInfo) {
      _seriesInfo = false;
      notifyListeners();
    }
    if (_leaveGaps()) notifyListeners();
    if (episode.id == _baseEpisode?.id) return browseSeason(null);
    _browseTo(episode);
  }

  /// The upcoming or missing episodes the rail rests on: one, or a folded
  /// run's. The header shows them in place of [playEpisode], as BK's does,
  /// and Play waits on them. Empty while the rail is on an episode.
  List<EpisodeGap> get focusedGaps => _focusedGaps;
  List<EpisodeGap> _focusedGaps = const [];

  void browseGaps(List<EpisodeGap> gaps) {
    if (identical(gaps, _focusedGaps)) return;
    if (gaps.isNotEmpty) _seriesInfo = false;
    _focusedGaps = gaps;
    notifyListeners();
  }

  /// The rail left its upcoming or missing episodes: the header goes back to
  /// the episode Play is on. False when it wasn't showing any.
  bool leaveGaps() {
    if (!_leaveGaps()) return false;
    notifyListeners();
    return true;
  }

  bool _leaveGaps() {
    if (_focusedGaps.isEmpty) return false;
    _focusedGaps = const [];
    return true;
  }

  void _browseTo(AggregatedItem pick) {
    if (_browsedEpisode?.id == pick.id) return;
    _browsedEpisode = pick;
    notifyListeners();
    _browseTimer?.cancel();
    final request = ++_browseRequest;
    _browseTimer = Timer(const Duration(milliseconds: 350), () async {
      final full = await _withAllVersions(pick);
      if (_isDisposed || request != _browseRequest) return;
      _browsedEpisode = full;
      notifyListeners();
      unawaited(_behindThePage(_loadCrossLibraryCopies));
    });
  }

  /// The same episode in the other libraries that hold this show, such as a 4K
  /// library beside an HD one. Emby keeps those as separate shows, so they are
  /// matched here by provider id and offered as extra versions.
  List<CrossLibraryCopy> _crossCopies = const [];
  List<CrossLibraryCopy> get crossLibraryCopies => _crossCopies;
  int _crossCopiesRequest = 0;

  /// The other-library copy that owns [mediaSourceId], if any.
  CrossLibraryCopy? crossCopyForSource(String? mediaSourceId) {
    if (mediaSourceId == null) return null;
    for (final copy in _crossCopies) {
      if (copy.episode.mediaSources.any((s) => s['Id'] == mediaSourceId)) {
        return copy;
      }
    }
    return null;
  }

  /// The lookup of a film's or an episode's copies in other libraries, which
  /// only a PC makes, once Auto needs one that fits the monitor.
  Future<void>? _otherCopiesLookup;
  Future<void> get otherCopiesLookup =>
      _otherCopiesLookup ?? Future<void>.value();

  Future<void> _loadOtherCopies() async {
    final item = _item;
    final own = item?.mediaSources ?? const [];
    if (item == null ||
        !PcAutoVersion.avoids4k ||
        own.isEmpty ||
        PcAutoVersion.bestUnder4k(own) != null ||
        !PcAutoVersion.is4k(own.first)) {
      return;
    }
    final request = ++_crossCopiesRequest;
    final lookup = await PlayVersionFinder(_client).find(item);
    if (_isDisposed || request != _crossCopiesRequest) return;
    final found = <String, CrossLibraryCopy>{};
    for (final version in lookup.versions) {
      final copy = version.item;
      if (copy.id == item.id || found.containsKey(copy.id)) continue;
      final at = version.season.indexWhere((e) => e.id == copy.id);
      found[copy.id] = CrossLibraryCopy(
        episodes: at < 0
            ? [copy]
            : [
                for (final (i, episode) in version.season.indexed)
                  if (i == at) copy else episode,
              ],
        index: at < 0 ? 0 : at,
      );
    }
    if (found.isEmpty) return;
    _crossCopies = found.values.toList();
    notifyListeners();
  }

  /// The source with [id] in another library's copy of what the page plays.
  Map<String, dynamic>? crossSource(String? id) => crossCopyForSource(id)
      ?.episode
      .mediaSources
      .where((source) => source['Id']?.toString() == id)
      .firstOrNull;

  /// Every file of what the page plays, its own first.
  List<Map<String, dynamic>> get _allSources {
    final target = _item?.type == 'Series' ? playEpisode : _item;
    if (target == null) return const [];
    // The copies found for one episode stay until the next one's are in.
    bool isTarget(AggregatedItem copy) =>
        copy.indexNumber == target.indexNumber &&
        copy.parentIndexNumber == target.parentIndexNumber;
    return [
      ...target.mediaSources,
      for (final copy in _crossCopies)
        if (isTarget(copy.episode)) ...copy.episode.mediaSources,
    ];
  }

  /// The version the page shows and plays on a PC: the viewer's own pick, or
  /// the one that fits the monitor, or [selected].
  String? pcSourceId(String? selected) {
    final sources = _allSources;
    final picked = pickedMediaSourceId;
    if (picked != null && sources.any((s) => s['Id']?.toString() == picked)) {
      return picked;
    }
    if (sources.isEmpty ||
        !PcAutoVersion.is4k(sources.first) ||
        !PcAutoVersion.avoids4k) {
      return selected;
    }
    return PcAutoVersion.bestUnder4k(sources)?['Id']?.toString() ?? selected;
  }

  /// Counts Next Up requests, so an older answer that arrives late can't
  /// replace the one a refresh asked for after it.
  int _nextUpRequest = 0;

  Map<String, double> _ratings = const {};
  Map<String, double> get ratings => _ratings;

  List<AggregatedItem> _tracks = const [];
  List<AggregatedItem> get tracks => _tracks;

  static const _trackPageSize = 100;
  static const _trackFillPageSize = 500;

  /// The most titles sorting, filtering, Play and Shuffle read in. A playlist
  /// can hold every episode of a library, far more than a TV can keep.
  static const _trackFillLimit = 1000;

  // Streams and chapters stay out: the player reads both per title, and on a
  // long playlist they run to gigabytes.
  static const _trackFields =
      'PrimaryImageAspectRatio,RunTimeTicks,Artists,AlbumArtist,IndexNumber,'
      'MediaType,PlaylistItemId,BackdropImageTags,ParentBackdropImageTags,'
      'ParentBackdropItemId,SeriesName,ParentIndexNumber,Genres,Overview,'
      'UserData,DateCreated,SortName';

  /// Rows the server has handed back, which is where the next page starts.
  int _tracksFetched = 0;
  int _tracksGeneration = 0;
  Future<void>? _tracksPage;

  int _tracksTotal = 0;

  /// How many titles the playlist holds, loaded or not.
  int get tracksTotal => _tracksTotal;

  bool _hasMoreTracks = false;
  bool _tracksLoaded = false;

  /// Whether the first page has been answered, so an empty list is the answer.
  bool get tracksLoaded => _tracksLoaded;

  bool _tracksFailed = false;
  bool get tracksFailed => _tracksFailed;

  List<AggregatedItem> _collectionItems = const [];
  List<AggregatedItem> get collectionItems => _collectionItems;

  // --- Collection grid pagination state ---
  static const _collectionPageSize = 50;

  /// Items fetched so far for the grid (startIndex).
  int _collectionFetchedCount = 0;
  int _collectionTotalCount = 0;
  bool _collectionHasMore = false;
  bool _collectionLoadingMore = false;

  // --- Playlist index ---

  /// How much of a collection the index scan will walk. Past this the playlist
  /// tab covers the head rather than the whole thing.
  static const _indexScanLimit = 2000;

  /// How many series are asked for their episodes at once during the scan.
  static const _indexScanBatchSize = 8;

  /// Member types that play on their own. A series is swapped for its episodes.
  static const _playableTypes = {'Movie', 'Video', 'MusicVideo', 'Episode'};

  /// True while the index is being built. The playlist area shows a spinner.
  bool _playlistIndexBuilding = false;
  bool get playlistIndexBuilding => _playlistIndexBuilding;
  bool _playlistFallbackTriggered = false;
  bool _playlistSortRefreshing = false;
  bool get playlistSortRefreshing => _playlistSortRefreshing;

  /// The id and sort keys of every playable item in the order the server lists
  /// them, kept so the order can change without fetching anything again. Null
  /// until the collection is scanned.
  List<_PlaylistItemIndexEntry>? _playlistIndexEntries;

  /// Ids in the order the playlist currently shows, which pages are read from.
  List<String>? _flattenedIds;
  List<String>? get flattenedIds => _flattenedIds;

  /// Ids in the order the user arranged them, either dragged here or saved on
  /// the server. Kept apart from [_flattenedIds] so switching to another sort
  /// and back doesn't lose it.
  List<String>? _customOrderIds;

  // --- Playlist page loading ---
  static const _playlistPageSize = 50;
  int _playlistFetchedCount = 0;
  bool _playlistHasMore = false;
  bool _playlistLoadingMore = false;

  bool get playlistLoadingMore => _playlistLoadingMore;

  // Cached BoxSet cast/crew, rebuilt only when _collectionItems changes.
  List<AggregatedItem>? _boxSetPeopleSource;
  List<Map<String, dynamic>> _boxSetDirectors = const [];
  List<Map<String, dynamic>> _boxSetWriters = const [];
  List<Map<String, dynamic>> _boxSetActors = const [];

  void _ensureBoxSetPeople() {
    if (identical(_boxSetPeopleSource, _collectionItems)) return;
    _boxSetPeopleSource = _collectionItems;

    final directors = <Map<String, dynamic>>[];
    final writers = <Map<String, dynamic>>[];
    final actors = <Map<String, dynamic>>[];
    final dirNames = <String>{};
    final writNames = <String>{};
    final actorNames = <String>{};

    for (final child in _collectionItems) {
      final people = child.rawData['People'] as List?;
      if (people == null) continue;
      for (final person in people.cast<Map<String, dynamic>>()) {
        final name = person['Name'] as String?;
        if (name == null) continue;
        switch (person['Type']) {
          case 'Director':
            if (dirNames.add(name)) directors.add(person);
          case 'Writer':
            if (writNames.add(name)) writers.add(person);
          case 'Actor' || 'GuestStar':
            if (actorNames.add(name)) actors.add(person);
        }
      }
    }

    _boxSetDirectors = directors;
    _boxSetWriters = writers;
    _boxSetActors = actors;
  }

  List<AggregatedItem> _playlistItems = const [];
  List<AggregatedItem> get playlistItems => _playlistItems;

  /// What the collection's Playlist tab shows. Until the playlist has items,
  /// that's the collection's own playable members.
  List<AggregatedItem> get collectionPlaylistItems => _playlistItems.isNotEmpty
      ? _playlistItems
      : _collectionItems.where((i) => _playableTypes.contains(i.type)).toList();

  CollectionSortOption _collectionSort = CollectionSortOption.server;
  CollectionSortOption get collectionSort => _collectionSort;

  List<ParentCollection> _parentCollections = const [];

  bool _parentCollectionsRequested = false;

  /// Whether they came as the server lists them, without their titles.
  bool _parentCollectionsListed = false;

  /// A reload invalidates the membership scan.
  int _parentCollectionsLoad = 0;
  List<ParentCollection> get parentCollections => _parentCollections;

  List<AggregatedItem> _features = const [];
  List<AggregatedItem> get features => _features;

  /// What the extras rows show. On a show's page that's the show's own, then
  /// those of the season picked there, since a season folder can hold extras
  /// of its own.
  List<AggregatedItem> get extras => _pickedSeasonExtras.isEmpty
      ? _features
      : [..._features, ..._pickedSeasonExtras];

  int? _pickedSeason;
  List<AggregatedItem> _pickedSeasonExtras = const [];

  /// The extras of the season [pickSeason] last picked, without the show's.
  List<AggregatedItem> get pickedSeasonExtras => _pickedSeasonExtras;
  final _seasonExtras = <String, List<AggregatedItem>>{};

  Object? _error;
  Object? get error => _error;

  ImageApi get imageApi => _client.imageApi;
  String get baseUrl => _client.baseUrl;
  bool get supportsNumericUserRatings =>
      _client.userLibraryApi.supportsNumericUserRatings;

  bool get supportsPersonalRating => _client.features.supportsPersonalRatings;

  bool get supportsFractionalRatings =>
      _client.features.supportsFractionalRatings;

  bool get supportsPersonFavorites => _client.features.supportsPersonFavorites;

  bool _isRatingMutationInProgress = false;
  bool get isRatingMutationInProgress => _isRatingMutationInProgress;

  bool get canManagePlaylistTracks =>
      _item?.type == 'Playlist' &&
      _tracks.isNotEmpty &&
      _tracks.every(hasPlaylistEntryId);

  final String? _serverId;
  bool _isDisposed = false;

  /// What the server probed in place of the item's placeholder source, kept so
  /// a reload of the item doesn't put the placeholder back.
  List<Map<String, dynamic>>? _probedMediaSources;

  /// Longest the action row waits on its late inputs. Long enough for the
  /// server's own lookups, short enough that the row still feels instant.
  static const actionsWaitCap = Duration(milliseconds: 250);
  static const showWaitCap = Duration(milliseconds: 1500);

  /// Closed with the page, so what it still had waiting is never sent and the
  /// next page doesn't queue behind it.
  final _pageRequests = RequestScope();

  /// Runs [load] behind whatever a screen in front is waiting for.
  Future<void> _behindThePage(Future<void> Function() load) =>
      runAsBackgroundRequests(load, scope: _pageRequests);

  /// Closed with the page too, for what only this page shows: nobody waits for
  /// those answers any more, so the ones on their way are stopped as well.
  final _ownRequests = RequestScope(stopsRunning: true);

  /// Asks for something only this page shows.
  Future<T> _askForPage<T>(Future<T> Function() request) =>
      runInRequestScope(request, _ownRequests);

  /// Whether everything that adds, removes or relabels an action button, or
  /// adds a line like the ratings to the page, has come back (or
  /// [actionsWaitCap] ran out), so the page can show complete rather than
  /// gaining a button or a line a moment later. Stays true for reloads of
  /// the same item, so switching version doesn't hide the row again.
  bool _actionsSettled = false;
  bool get actionsSettled => _actionsSettled;

  UpcomingEpisodeInfo? _upcomingEpisode;
  UpcomingEpisodeInfo? get upcomingEpisode => _upcomingEpisode;

  ItemDetailViewModel({
    required this.itemId,
    String? serverId,
    this.contextSeasonId,
    required MediaServerClient client,
    required ItemMutationRepository mutations,
    required MdbListRepository mdbListRepository,
    required TmdbRepository tmdbRepository,
    this._cardItem,
  }) : _serverId = serverId,
       _client = client,
       _mutations = mutations,
       _mdbListRepository = mdbListRepository,
       _tmdbRepository = tmdbRepository {
    userDataSync.addListener(_onUserDataChanged);
    _nextUp = _seededNextUp.remove(itemId);
    _arrival = _arrivals.remove(itemId);
    LabTimer.start('detail');
  }

  /// The episode a Continue Watching or Next Up card showed, handed over as
  /// it opens its show, so the page starts on that episode's season instead
  /// of switching to it once the server says what's next.
  static final _seededNextUp = <String, AggregatedItem>{};

  static void seedNextUp(String seriesId, AggregatedItem episode) =>
      _seededNextUp[seriesId] = episode;

  /// Opens [seriesId]'s next page on one episode, whether or not the server
  /// has it yet, as the Calendar does.
  static void openShowAt(
    String seriesId, {
    required int season,
    required int number,
  }) => _arrivals[seriesId] = (season: season, number: number);

  static final _arrivals = <String, ({int season, int number})>{};

  /// The episode the page was opened for, until the rail has gone to it.
  ({int season, int number})? get arrival => _arrival;
  ({int season, int number})? _arrival;

  void endArrival() => _arrival = null;

  /// The pages last left, oldest first. Opening one again draws it from here
  /// at once while the server is asked again behind it.
  static final _keptPages = <String, _KeptPage>{};
  static const _keptPageLimit = 20;
  static const _keptTypes = {'Movie', 'Series', 'Season', 'Episode'};

  /// A long-running show's whole episode list is asked for again rather than
  /// held, so twenty kept pages stay small on a 1 GB stick.
  static const _keptEpisodeLimit = 300;

  /// Whether this page was drawn from [_keptPages].
  bool _drawnFromKept = false;
  bool _firstLoadDone = false;
  int _loadRun = 0;

  String get _keptKey =>
      '${_client.userId}|${_serverId ?? _client.baseUrl}|$itemId|'
      '${contextSeasonId ?? ''}';

  void _keepPage() {
    final item = _item;
    if (item == null ||
        _isCardCopy ||
        _state != ItemDetailState.ready ||
        !_keptTypes.contains(item.type)) {
      return;
    }
    final key = _keptKey;
    _keptPages.remove(key);
    if (_keptPages.length >= _keptPageLimit) {
      _keptPages.remove(_keptPages.keys.first);
    }
    _keptPages[key] = _KeptPage(
      item: item,
      seasons: _seasons,
      seasonsLoaded: _seasonsLoaded,
      episodes: _episodes,
      episodesLoaded: _episodesLoaded,
      episodesSeasonId: _resolvedEpisodesSeasonId,
      seriesEpisodes:
          _seriesEpisodesLoaded && _seriesEpisodes.length <= _keptEpisodeLimit
          ? _seriesEpisodes
          : const [],
      nextUp: _nextUp,
      firstUnplayed: _firstUnplayed,
      crossCopies: _crossCopies,
      ratings: _ratings,
      similar: _similar,
      similarSource: _similarSource,
      features: _features,
      reviews: _reviews,
      upcomingEpisode: _upcomingEpisode,
      parentActors: _parentActors,
      parentCollections: _collectionsToKeep(item),
    );
  }

  /// The collections with only the titles the page draws, those of a film's
  /// series. The other lists can run to hundreds.
  List<ParentCollection> _collectionsToKeep(AggregatedItem item) {
    if (!_parentCollectionsListed) return const [];
    final series = filmSeriesOf(item, _parentCollections);
    return [
      for (final collection in _parentCollections)
        identical(collection, series)
            ? collection
            : collection.withItems(const []),
    ];
  }

  /// Draws the page as it was left, with any watched marks made since. Not
  /// when its episode up next has been watched since: the rail would open on
  /// the wrong one.
  bool _restoreKeptPage(BlockedContentGate? gate) {
    final kept = _keptPages[_keptKey];
    if (kept == null) return false;
    final item = userDataSync.applyOrNull(kept.item) ?? kept.item;
    // A Continue Watching card hands over its episode without the files the
    // track line reads; the kept copy of the same episode has them.
    final seeded = _nextUp;
    final nextUp = seeded == null || seeded.id == kept.nextUp?.id
        ? userDataSync.applyOrNull(kept.nextUp)
        : seeded;
    if (nextUp != null && nextUp.isPlayed) return false;
    if (gate != null && gate.isBlockedNow(item)) return false;
    _item = item;
    _nextUp = nextUp;
    _firstUnplayed = userDataSync.applyOrNull(kept.firstUnplayed);
    _seasons = userDataSync.applyAll(kept.seasons);
    _seasonsLoaded = kept.seasonsLoaded;
    _episodes = userDataSync.applyAll(kept.episodes);
    _episodesLoaded = kept.episodesLoaded;
    _resolvedEpisodesSeasonId = kept.episodesSeasonId;
    if (kept.seriesEpisodes.isNotEmpty) {
      _seriesEpisodes = userDataSync.applyAll(kept.seriesEpisodes);
      _seriesEpisodesRequested = true;
      _seriesEpisodesLoaded = true;
    }
    _crossCopies = kept.crossCopies;
    _ratings = kept.ratings;
    _similar = userDataSync.applyAll(kept.similar);
    _similarSource = kept.similarSource;
    _similarInitialLoadComplete = true;
    _features = userDataSync.applyAll(kept.features);
    _reviews = kept.reviews;
    _upcomingEpisode = kept.upcomingEpisode;
    _parentActors = kept.parentActors;
    _parentCollections = [
      for (final collection in kept.parentCollections)
        collection.withItems(userDataSync.applyAll(collection.items)),
    ];
    _parentCollectionsListed = _parentCollections.isNotEmpty;
    _restoreTrackChoices();
    _drawnFromKept = true;
    _isCardCopy = false;
    _actionsSettled = true;
    _state = ItemDetailState.ready;
    LabTimer.stop('detail', 'Page ready (kept)');
    return true;
  }

  /// Opens the page on the item Home's hero just read, complete enough to
  /// press, while the server is asked again behind it.
  bool _openOnHandover(BlockedContentGate? gate) {
    final serverId = _serverId ?? _client.baseUrl;
    final raw = TitleHandover.take(
      userId: _client.userId,
      serverId: serverId,
      itemId: itemId,
    );
    if (raw == null) return false;
    final read = AggregatedItem(id: itemId, serverId: serverId, rawData: raw);
    final item = userDataSync.applyOrNull(read) ?? read;
    if (!_keptTypes.contains(item.type) ||
        !_cardCopyIsDecided(item) ||
        (gate != null && gate.isBlockedNow(item))) {
      return false;
    }
    gate?.observe(item);
    _item = item;
    _restoreTrackChoices();
    _isCardCopy = false;
    _state = ItemDetailState.ready;
    _refresh = Completer<void>();
    LabTimer.lap('detail', 'Page: opened on what Home read');
    return true;
  }

  void _restoreTrackChoices() {
    final prefs = GetIt.instance<UserPreferences>();
    final savedSubIndex = prefs.getItemSubtitleStreamIndex(itemId);
    _selectedSubtitleIndex = savedSubIndex == -2 ? null : savedSubIndex;
    final savedAudioIndex = prefs.getItemAudioStreamIndex(itemId);
    _selectedAudioIndex = savedAudioIndex == -2 ? null : savedAudioIndex;
  }

  /// A show opened from one of its episodes, as Continue Watching does, drawn
  /// from what the episode carries of it: name, art and the TMDB id its
  /// clean art was found under.
  static AggregatedItem? _seriesFromEpisode(
    String seriesId,
    AggregatedItem episode,
  ) {
    final raw = episode.rawData;
    final name = raw['SeriesName']?.toString() ?? '';
    if (episode.seriesId != seriesId || name.isEmpty) return null;
    final tmdbId = CleanBackdropService.instance.knownShowTmdbId(seriesId);
    final logoTag = raw['ParentLogoImageTag']?.toString();
    final backdrops = raw['ParentBackdropItemId'] == seriesId
        ? raw['ParentBackdropImageTags']
        : null;
    return AggregatedItem(
      id: seriesId,
      serverId: episode.serverId,
      rawData: {
        'Id': seriesId,
        'Name': name,
        'Type': 'Series',
        'ServerId': ?raw['ServerId'],
        if (tmdbId != null) 'ProviderIds': {'Tmdb': tmdbId},
        if (backdrops is List) 'BackdropImageTags': backdrops,
        if (logoTag != null && logoTag.isNotEmpty) 'ImageTags': {'Logo': logoTag},
      },
    );
  }

  /// Whether anything this page shows has been watched, favourited or rated
  /// since it was loaded. [syncUserDataIfStale] clears it, which is what
  /// catches the series' own state after an episode of it was played.
  bool _userDataStale = false;
  bool _syncingUserData = false;

  void _onUserDataChanged() {
    if (_isDisposed) return;
    var changed = false;
    var watchedMoved = false;

    final item = userDataSync.applyOrNull(_item);
    if (!identical(item, _item)) {
      _item = item;
      changed = true;
    }
    final nextUp = userDataSync.applyOrNull(_nextUp);
    if (!identical(nextUp, _nextUp)) {
      final justPlayed =
          _nextUp?.isPlayed == false && nextUp?.isPlayed == true;
      _nextUp = nextUp;
      changed = true;
      // A played mark only lands here once the server has it, so the next
      // episode can be fetched right away, even when marked from this page.
      if (justPlayed) watchedMoved = true;
    }

    List<AggregatedItem> patch(List<AggregatedItem> list) {
      final patched = userDataSync.applyAll(list);
      if (!identical(patched, list)) changed = true;
      return patched;
    }

    List<AggregatedItem> patchWatched(List<AggregatedItem> list) {
      final patched = patch(list);
      if (!identical(patched, list)) {
        for (var i = 0; i < list.length; i++) {
          if (list[i].isPlayed != patched[i].isPlayed) watchedMoved = true;
        }
      }
      return patched;
    }

    _episodes = patchWatched(_episodes);
    _seriesEpisodes = patchWatched(_seriesEpisodes);
    _seasonAhead = patchWatched(_seasonAhead);
    _seasons = patchWatched(_seasons);
    _similar = patch(_similar);
    _filmography = patch(_filmography);
    _tracks = patch(_tracks);
    _collectionItems = patch(_collectionItems);
    _playlistItems = patch(_playlistItems);
    _features = patch(_features);
    final collections = [..._parentCollections];
    var collectionsChanged = false;
    for (var i = 0; i < collections.length; i++) {
      final items = patch(collections[i].items);
      if (identical(items, collections[i].items)) continue;
      collections[i] = collections[i].withItems(items);
      collectionsChanged = true;
    }
    if (collectionsChanged) _parentCollections = collections;

    if (changed) notifyListeners();
    if (!_syncingUserData) {
      _userDataStale = true;
      // Only the server knows which episode is next now. A whole season
      // reports many changes at once, so they're asked about together.
      if (watchedMoved && _item?.type == 'Series') {
        _nextUpTimer?.cancel();
        _nextUpTimer = Timer(
          const Duration(milliseconds: 250),
          () => unawaited(_loadNextUp()),
        );
      }
    }
  }

  Timer? _nextUpTimer;

  /// Does nothing until a change has actually been recorded, so coming back to
  /// the page normally costs no request.
  ///
  /// A change recorded while a pass is out may postdate what that pass read,
  /// so it gets a pass of its own once the current one ends, and the returned
  /// future waits for that one. A pass already out is waited for even when
  /// nothing is stale, since another caller may have just started it.
  Future<void> syncUserDataIfStale() {
    if (_isDisposed) return Future.value();
    final active = _userDataPass;
    if (active != null) {
      return active.then(
        (_) => syncUserDataIfStale(),
        onError: (Object _) => syncUserDataIfStale(),
      );
    }
    if (!_userDataStale) return Future.value();
    return _userDataPass = _syncUserData().whenComplete(
      () => _userDataPass = null,
    );
  }

  Future<void>? _userDataPass;

  Future<void> _syncUserData() async {
    // Cleared before reading, so a change marked during the read survives it.
    _userDataStale = false;
    final ids = <String>{
      itemId,
      if (_nextUp != null) _nextUp!.id,
      for (final list in [
        _episodes,
        _seriesEpisodes,
        _seasonAhead,
        _seasons,
        _similar,
        _filmography,
        _tracks,
        _collectionItems,
        _playlistItems,
        _features,
      ])
        for (final item in list) item.id,
      for (final collection in _parentCollections)
        for (final item in collection.items) item.id,
    };
    _syncingUserData = true;
    try {
      await userDataSync.refreshFromServer(_client, ids);
    } finally {
      _syncingUserData = false;
    }
    // A change to an episode's watched state can move the series on, and
    // only the server knows which episode comes next.
    if (!_isDisposed && _item?.type == 'Series') await _loadNextUp();
  }

  /// With [keepPage], a page already on screen stays up while it's asked for
  /// again, for a return from the player or another version of the same file.
  Future<void> load({String? mediaSourceId, bool keepPage = false}) =>
      traceAsync(
        'mf.detail.load',
        () => _load(mediaSourceId: mediaSourceId, keepPage: keepPage),
      );

  /// Runs while a page that stayed up learns where its title stands after a
  /// play, so a quick Play doesn't start from what it showed before.
  Future<void>? get refreshing => _refresh?.future;
  Completer<void>? _refresh;

  void _endRefresh() {
    _refresh?.complete();
    _refresh = null;
  }

  Future<void> _load({String? mediaSourceId, bool keepPage = false}) async {
    final stays =
        keepPage &&
        _state == ItemDetailState.ready &&
        !_isCardCopy &&
        _keptTypes.contains(_item?.type);
    _endRefresh();
    if (stays && mediaSourceId == null) _refresh = Completer<void>();
    if (!stays) {
      _similarInitialLoadComplete = false;
      _state = ItemDetailState.loading;
      _parentActors = const [];
      _parentCollections = const [];
    }
    _castLoadGeneration++;
    _collectionItems = const [];
    _parentCollectionsRequested = false;
    _parentCollectionsLoad++;
    _flattenedIds = null;
    _customOrderIds = null;
    _playlistIndexEntries = null;
    _collectionFetchedCount = 0;
    _collectionTotalCount = 0;
    _collectionHasMore = false;
    _collectionLoadingMore = false;
    _playlistIndexBuilding = false;
    _playlistFallbackTriggered = false;
    _playlistSortRefreshing = false;
    _playlistFetchedCount = 0;
    _playlistHasMore = false;
    _playlistLoadingMore = false;
    _playlistItems = const [];
    final run = ++_loadRun;
    // Only the first load has a card behind it.
    final firstLoad = !_firstLoadDone;
    _firstLoadDone = true;
    final seed = _nextUp;
    final card = _cardItem?.id == itemId
        ? _cardItem
        : firstLoad && seed != null
        ? _seriesFromEpisode(itemId, seed)
        : null;
    _cardItem = null;
    _earlySeasons = null;
    _earlyNextUp = null;
    _earlyFilmography = null;
    final gate = GetIt.instance.isRegistered<BlockedContentGate>()
        ? GetIt.instance<BlockedContentGate>()
        : null;
    final kept = firstLoad && mediaSourceId == null && _restoreKeptPage(gate);
    final handedOver =
        !kept && firstLoad && mediaSourceId == null && _openOnHandover(gate);
    if (!kept &&
        !handedOver &&
        card != null &&
        gate != null &&
        card.type != 'Person' &&
        _cardCopyIsDecided(card) &&
        !gate.isBlockedNow(card)) {
      _item = card;
      _isCardCopy = true;
      _state = ItemDetailState.ready;
    }
    if (!stays) notifyListeners();

    try {
      // Starts the series lookup an unrated episode needs alongside the item
      // rather than after it. The check below then answers from its cache.
      if (card != null && gate != null) unawaited(gate.isBlocked(card));
      // A show's seasons and next episode need only its id, so they go out
      // with it rather than after it.
      if (_isCardCopy && card?.type == 'Series') _askForShowEarly();
      // So do a person's titles.
      if (card?.type == 'Person') _earlyFilmography = _loadFilmography();
      final answer = _askForPage(
        () => _client.itemsApi.getItem(itemId, mediaSourceId: mediaSourceId),
      );
      if (handedOver) traceAsync('mf.detail.loadSecondary', _loadSecondary);
      final data = await answer;
      // The page could be pressed meanwhile, and picking a version there asks
      // for the title again.
      if (handedOver && run != _loadRun) return;
      LabTimer.lap('detail', 'Page: server answered');
      final candidate = AggregatedItem(
        id: itemId,
        serverId: _serverId ?? _client.baseUrl,
        rawData: handedOver ? _withProbedSources(data) : data,
      );
      // Checked before the item is published and before the secondary loads
      // fan out, so nothing downstream can read the title and nothing goes
      // off fetching episodes for a page that will never be shown. No gate
      // registered means a boot ordering this knows nothing about, and
      // refusing the screen outright would be worse than the gap.
      if (gate != null && await gate.isBlocked(candidate)) {
        _item = null;
        _state = ItemDetailState.blocked;
        _endRefresh();
        notifyListeners();
        return;
      }
      gate?.observe(candidate);
      _item = candidate;
      if (!handedOver) _restoreTrackChoices();
      _isCardCopy = false;
      _state = ItemDetailState.ready;
      // A show also waits for its next episode.
      if (candidate.type != 'Series') _endRefresh();
      notifyListeners();

      if (!handedOver) traceAsync('mf.detail.loadSecondary', _loadSecondary);
      if (_drawnFromKept && _seriesEpisodesLoaded) {
        unawaited(_refreshKeptSeriesEpisodes());
      }
    } catch (e) {
      if (handedOver && run != _loadRun) return;
      _endRefresh();
      // A page already showing its title stays up when the refresh fails.
      if (_state == ItemDetailState.ready && !_isCardCopy) return;
      _error = e;
      // The card was only standing in for the item, so a failed load drops it.
      if (_isCardCopy) _item = null;
      _isCardCopy = false;
      _state = ItemDetailState.error;
      notifyListeners();
    }
  }

  // While any rating is blocked, only a card that carries its own rating is
  // drawn. An unrated one may be rated on the full item or judged by its
  // series, so it waits for that answer rather than flashing a title that's
  // about to go.
  static bool _cardCopyIsDecided(AggregatedItem card) {
    final own = card.officialRating?.trim();
    return !activeParentalFilter.isActive || (own != null && own.isNotEmpty);
  }

  static const _probedSourceTypes = {
    'Movie',
    'Episode',
    'Video',
    'MusicVideo',
    'Trailer',
  };

  bool _hasPlaceholderSource(Map<String, dynamic> data) {
    if (!_probedSourceTypes.contains(data['Type'])) return false;
    final sources = data['MediaSources'];
    if (sources is! List || sources.length != 1) return false;
    final first = sources.first;
    return first is Map &&
        MediaStreamResolver.isStreamlessStaticSource(
          data,
          first['Id']?.toString(),
        );
  }

  /// [data] with its placeholder source swapped for the probed ones, once
  /// they are known.
  Map<String, dynamic> _withProbedSources(Map<String, dynamic> data) {
    final probed = _probedMediaSources;
    if (probed == null || !_hasPlaceholderSource(data)) return data;
    return <String, dynamic>{...data, 'MediaSources': probed};
  }

  /// A channel item, like one from a plugin's virtual library, comes with a
  /// bare placeholder source: no streams, no size, a link for a file name.
  /// The server only probes the real file for PlaybackInfo, so the page asks
  /// for it and shows that source instead.
  Future<void> _loadProbedMediaSources() async {
    final item = _item;
    if (item == null || !_hasPlaceholderSource(item.rawData)) return;
    try {
      final info = await _client.playbackApi.getPlaybackInfo(
        itemId,
        requestBody: PlaybackInfoRequest(
          itemId: itemId,
          autoOpenLiveStream: false,
        ).toJson(),
        userId: _client.userId,
      );
      final probed = (info['MediaSources'] as List?)
              ?.whereType<Map>()
              .map((e) => e.cast<String, dynamic>())
              .where((s) => (s['MediaStreams'] as List?)?.isNotEmpty ?? false)
              .toList() ??
          const <Map<String, dynamic>>[];
      if (probed.isEmpty || _isDisposed) return;
      _probedMediaSources = probed;
      final current = _item;
      if (current == null || current.id != item.id) return;
      _item = AggregatedItem(
        id: current.id,
        serverId: current.serverId,
        rawData: _withProbedSources(current.rawData),
      );
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _loadSecondary() async {
    final type = _item?.type;
    final futures = <Future>[];
    // The loads that change which action buttons show or what they say, or
    // add a line like the ratings to the page. Only quick ones belong here:
    // parent collections stay out, since finding them can mean scanning every
    // collection in the library.
    final actionInputs = <Future>[];
    Future<void> forActions(Future<void> load) {
      actionInputs.add(load);
      return load;
    }

    // Below the first screen, so asked for once the page is up rather than
    // competing with what it waits on.
    final afterDraw = <Future<void> Function()>[];

    unawaited(forActions(_loadProbedMediaSources()));
    if (PlatformDetection.isPc && (type == 'Movie' || type == 'Episode')) {
      unawaited(_otherCopiesLookup = _loadOtherCopies());
    }
    if (type == 'Person') {
      futures.add(_earlyFilmography ?? _loadFilmography());
      futures.add(forActions(_loadPersonAccounts()));
    } else if (type == 'Series') {
      afterDraw.add(_loadReviews);
      futures.add(forActions(_loadRatings()));
      futures.add(forActions(_loadSeasons()));
      futures.add(forActions(_loadNextUp()));
      // The order matters to the rail only when this show was set to it.
      final newestFirst = _loadNewestFirst().catchError((Object _) {});
      if (NewestFirstShows.isOn(GetIt.instance<UserPreferences>(), itemId)) {
        unawaited(forActions(newestFirst));
      }
      // These only add a tile or a row, so the page opens without them.
      unawaited(_loadUpcomingEpisode());
      futures.add(_behindThePage(_loadFeatures));
      afterDraw.add(_loadSimilar);
    } else if (type == 'Season') {
      futures.add(forActions(_loadRatings()));
      futures.add(forActions(_loadEpisodes()));
      futures.add(_loadSeasonCast());
      afterDraw.add(_loadSimilar);
      futures.add(forActions(_loadFeatures()));
    } else if (type == 'Episode') {
      futures.add(forActions(_loadRatings()));
      futures.add(_loadEpisodes());
      futures.add(_loadParentCast());
      afterDraw.add(_loadSimilar);
      futures.add(forActions(_loadFeatures()));
    } else if (type == 'Playlist') {
      futures.add(forActions(_loadTracks()));
    } else if (type == 'BoxSet') {
      futures.add(forActions(_loadCollectionItems()));
      futures.add(_buildPlaylistIndex());  // playlist — Phase 1, runs concurrently
    } else if (type == 'MusicVideo' ||
        type == 'Movie' ||
        type == 'Trailer' ||
        type == 'Video') {
      futures.add(forActions(_loadRatings()));
      afterDraw.add(_loadSimilar);
      futures.add(forActions(_loadFeatures()));
      if (type == 'Movie') afterDraw.add(_loadReviews);
    } else {
      futures.add(forActions(_loadRatings()));
      afterDraw.add(_loadSimilar);
    }
    await _settleActions(actionInputs);
    await Future.wait([
      ...futures,
      for (final load in afterDraw)
        _behindThePage(load).catchError((Object _) {}),
    ]);
  }

  Future<void> _settleActions(List<Future> inputs) async {
    if (!_actionsSettled) {
      // Each input swallows its own error: Future.wait gives up on the first
      // one, which would show the row before the slower inputs are back.
      try {
        await Future.wait(
          inputs.map((f) => f.catchError((_) {})),
        ).timeout(
          // A show waits for its next episode, so the page opens on it
          // rather than switching to it. A card that opened it brought it.
          _item?.type == 'Series' && _nextUp == null
              ? showWaitCap
              : actionsWaitCap,
        );
      } catch (_) {}
    }
    if (_isDisposed || _actionsSettled) return;
    _actionsSettled = true;
    LabTimer.stop('detail', 'Page ready');
    notifyListeners();
  }

  Future<Map<String, dynamic>>? _earlySeasons;
  Future<Map<String, dynamic>>? _earlyNextUp;

  /// Each answer is used once, by the load that would have asked for it.
  void _askForShowEarly() {
    _earlySeasons = _fetchSeasons()..ignore();
    _earlyNextUp = _fetchNextUp()..ignore();
  }

  Future<Map<String, dynamic>> _fetchSeasons() => _askForPage(
    () => _client.itemsApi.getSeasons(
      itemId,
      fields: 'ChildCount,UserData,SpecialFeatureCount',
    ),
  );

  Future<Map<String, dynamic>> _fetchNextUp() => _askForPage(
    () => _client.itemsApi.getNextUp(
      seriesId: itemId,
      limit: 1,
      fields: '$_episodeOverviewFields,MediaSources',
    ),
  );

  Future<void> _loadSeasons() async {
    final early = _earlySeasons;
    _earlySeasons = null;
    try {
      final data = await (early ?? _fetchSeasons());
      final items = (data['Items'] as List?) ?? [];
      _seasons = _mapItems(items, fallbackRating: _item?.officialRating);
    } catch (_) {
    } finally {
      _seasonsLoaded = true;
      notifyListeners();
    }
    unawaited(_loadSeasonAhead());
    // A season picked before the seasons arrived has its extras looked up now.
    if (_pickedSeason != null) unawaited(_loadPickedSeasonExtras());
  }

  /// The season a show's page with no season picker goes by: the one up
  /// next, else the first that isn't Specials.
  int? get nextUpSeason {
    final numbers = [for (final s in _seasons) ?s.indexNumber]..sort();
    if (numbers.isEmpty) return null;
    final next = _nextUp?.parentIndexNumber;
    if (numbers.contains(next)) return next;
    return numbers.firstWhere((n) => n > 0, orElse: () => numbers.first);
  }

  /// The season a show's page has picked, by number. Safe to call while
  /// building, since the lookup waits until the frame is done.
  void pickSeason(int? number) {
    if (_item?.type != 'Series' || number == _pickedSeason) return;
    _pickedSeason = number;
    // The last season's extras go now rather than when this one's land.
    final season = _seasons.where((s) => s.indexNumber == number).firstOrNull;
    final shown = _pickedSeasonExtras;
    _pickedSeasonExtras = _seasonExtras[season?.id] ?? const [];
    if (!identical(shown, _pickedSeasonExtras)) {
      scheduleMicrotask(notifyListeners);
    }
    scheduleMicrotask(_loadPickedSeasonExtras);
  }

  /// Asks only for a season the server says has extras, and each one once.
  Future<void> _loadPickedSeasonExtras() async {
    final number = _pickedSeason;
    final season = _seasons.where((s) => s.indexNumber == number).firstOrNull;
    var extras = const <AggregatedItem>[];
    if (season != null &&
        ((season.rawData['SpecialFeatureCount'] as num?) ?? 0) > 0) {
      extras = _seasonExtras[season.id] ?? const [];
      if (!_seasonExtras.containsKey(season.id)) {
        try {
          final items = await _client.itemsApi.getSpecialFeatures(season.id);
          extras = _mapItems(items)..sort(compareFeatures);
          _seasonExtras[season.id] = extras;
        } catch (_) {}
      }
    }
    if (number != _pickedSeason) return;
    if (extras.isEmpty && _pickedSeasonExtras.isEmpty) return;
    _pickedSeasonExtras = extras;
    notifyListeners();
  }

  Future<void> _loadEpisodes() async {
    final item = _item;
    if (item == null) return;
    final seriesId = item.seriesId ?? itemId;
    final ownSeasonId = item.type == 'Season' ? itemId : item.seasonId;
    final requestedSeasonId = item.type == 'Season'
        ? itemId
        : (contextSeasonId ?? item.seasonId);
    try {
      Future<List<AggregatedItem>> episodesOf(String? seasonId) async {
        final data = await _askForPage(
          () => _client.itemsApi.getEpisodes(
            seriesId,
            seasonId: seasonId,
            fields: _episodeOverviewFields,
          ),
        );
        return _mapItems(
          (data['Items'] as List?) ?? [],
          fallbackRating: _item?.officialRating,
        );
      }

      var seasonId = requestedSeasonId;
      var episodes = await episodesOf(seasonId);

      // The browsed season only holds this item while the server inlines
      // specials. A stale link, or an offline catalogue that files specials
      // strictly under season 0, leaves it out — fall back to its own season
      // rather than stranding the page on a list it does not appear in.
      // Without a season to fall back to there is nothing better to ask for:
      // a null season id would fetch every episode of the series.
      if (ownSeasonId != null &&
          seasonId != ownSeasonId &&
          !episodes.any((e) => e.id == itemId)) {
        seasonId = ownSeasonId;
        episodes = await episodesOf(ownSeasonId);
      }

      _resolvedEpisodesSeasonId = seasonId;
      _episodes = episodes;
    } catch (_) {
    } finally {
      _episodesLoaded = true;
      notifyListeners();
    }
  }

  /// Loads every episode of the current Series (all seasons) on demand. Used by
  /// the Modern and Nouveau detail layout's Episodes tab, accurate season counts,
  /// and the Spotlight More Episodes modal. No-op once already loaded.
  /// With [seasonFirst] a long show also fills [seasonAhead] on the way.
  Future<void> loadAllSeriesEpisodes({bool seasonFirst = false}) async {
    final item = _item;
    if (item == null) return;
    final seriesId = item.type == 'Series' ? itemId : item.seriesId;
    if (seriesId == null || seriesId.isEmpty) return;
    if (seasonFirst) {
      _wantsSeasonAhead = true;
      unawaited(_loadSeasonAhead());
    }
    if (_seriesEpisodesRequested) return;
    _seriesEpisodesRequested = true;
    _seriesEpisodesFailed = false;
    LabTimer.start('episodes');
    try {
      final data = await _askForPage(
        () => _client.itemsApi.getEpisodes(
          seriesId,
          fields: _episodeOverviewFields,
        ),
      );
      final items = (data['Items'] as List?) ?? [];
      // The season's own answer is the newer one, with any mark made since.
      final ahead = {for (final e in _seasonAhead) e.id: e};
      _seriesEpisodes = [
        for (final e in _mapItems(
          items,
          fallbackRating: _item?.officialRating,
        ))
          ahead[e.id] ?? e,
      ];
      _seriesEpisodesLoaded = true;
      LabTimer.stop('episodes', 'Episodes: all ${_seriesEpisodes.length}');
      notifyListeners();
    } catch (_) {
      // Left unloaded and silent on purpose. The Modern layout calls this from
      // build, so the next rebuild gets another go, and notifying here would
      // turn that into a loop against a server that is down.
      _seriesEpisodesRequested = false;
      _seriesEpisodesFailed = true;
    }
  }

  /// Asks for the season up next alone, beside the whole list of a long show,
  /// once the seasons and the episode up next are in.
  Future<void> _loadSeasonAhead() async {
    final next = _baseEpisode;
    final seasonId = next?.seasonId;
    if (!_wantsSeasonAhead ||
        _seasonAheadAsked ||
        _isDisposed ||
        _seriesEpisodes.isNotEmpty ||
        _item?.type != 'Series' ||
        newestFirst ||
        _arrival != null ||
        seasonId == null) {
      return;
    }
    final episodes = _seasons.fold(0, (sum, s) => sum + (s.childCount ?? 0));
    if (_seasons.length < 2 || episodes < _longShowFrom) return;
    _seasonAheadAsked = true;
    try {
      final data = await _askForPage(
        () => _client.itemsApi.getEpisodes(
          itemId,
          seasonId: seasonId,
          fields: _episodeOverviewFields,
        ),
      );
      if (_isDisposed || _seriesEpisodes.isNotEmpty) return;
      // Emby lists specials in the season they aired in. They have their own.
      final season = [
        for (final e in _mapItems(
          (data['Items'] as List?) ?? [],
          fallbackRating: _item?.officialRating,
        ))
          if (e.parentIndexNumber == next!.parentIndexNumber) e,
      ];
      if (!season.any((e) => e.id == next!.id)) return;
      _seasonAhead = season;
      LabTimer.lap('episodes', 'Episodes: season up next, ${season.length}');
      notifyListeners();
    } catch (_) {}
  }

  /// A kept page's full episode list, asked for again without emptying the
  /// rail it already shows.
  Future<void> _refreshKeptSeriesEpisodes() async {
    final item = _item;
    final seriesId = item?.type == 'Series' ? itemId : item?.seriesId;
    if (seriesId == null || seriesId.isEmpty) return;
    try {
      final data = await _askForPage(
        () => _client.itemsApi.getEpisodes(
          seriesId,
          fields: _episodeOverviewFields,
        ),
      );
      if (_isDisposed) return;
      _seriesEpisodes = _mapItems(
        (data['Items'] as List?) ?? [],
        fallbackRating: _item?.officialRating,
      );
      notifyListeners();
    } catch (_) {}
  }

  Future<void> refreshSeriesEpisodes() {
    _seriesEpisodesRequested = false;
    _seriesEpisodesLoaded = false;
    return loadAllSeriesEpisodes();
  }

  int _castLoadGeneration = 0;
  List<Map<String, dynamic>> _parentActors = const [];
  List<Map<String, dynamic>> get parentActors => _parentActors;

  Future<void> _loadParentCast() async {
    final item = _item;
    if (item == null) return;
    final generation = ++_castLoadGeneration;
    final actors = await resolveParentCast(
      client: _client,
      seasonId: item.seasonId,
      seriesId: item.seriesId,
    );
    if (_isDisposed || generation != _castLoadGeneration || actors.isEmpty) return;
    _parentActors = actors;
    notifyListeners();
  }

  Future<void> _loadSeasonCast() async {
    final item = _item;
    if (item == null) return;
    final hasActors = item.people.any((p) {
      final t = p['Type'] as String?;
      return t == 'Actor' || t == 'GuestStar';
    });
    if (hasActors) return;
    final generation = ++_castLoadGeneration;
    final actors = await resolveParentCast(
      client: _client,
      seriesId: item.seriesId,
    );
    if (_isDisposed || generation != _castLoadGeneration || actors.isEmpty) return;
    _parentActors = actors;
    notifyListeners();
  }

  Future<void> _loadNextUp() async {
    final request = ++_nextUpRequest;
    final early = _earlyNextUp;
    _earlyNextUp = null;
    AggregatedItem? nextUp;
    try {
      final data = await (early ?? _fetchNextUp());
      final items = (data['Items'] as List?) ?? [];
      if (items.isNotEmpty) {
        final raw = items.first as Map<String, dynamic>;
        final candidate = AggregatedItem(
          id: raw['Id']?.toString() ?? '',
          serverId: _serverId ?? _client.baseUrl,
          rawData: raw,
        );
        if (isEligibleNextEpisodeCandidate(candidate)) {
          nextUp = candidate;
        }
      }
    } catch (_) {
      // A failed refresh keeps the Next Up already shown.
      _endRefresh();
      return;
    }

    final firstUnplayed = nextUp == null ? await _loadFirstUnplayed() : null;
    if (_isDisposed || request != _nextUpRequest) return;
    final previousId = playEpisode?.id;
    // A card's episode already showing stays until its full item is in.
    if (nextUp?.id != _nextUp?.id) _nextUp = nextUp;
    _firstUnplayed = firstUnplayed;
    if (previousId != playEpisode?.id) notifyListeners();
    unawaited(_loadSeasonAhead());
    // Not awaited, so the page shows once it knows the episode.
    unawaited(_loadNextUpVersions(request, nextUp, firstUnplayed));
  }

  /// The next up list may name only one file of an episode that has several,
  /// so the full item says which versions there are.
  Future<void> _loadNextUpVersions(
    int request,
    AggregatedItem? nextUp,
    AggregatedItem? firstUnplayed,
  ) async {
    final full = nextUp == null ? null : await _withAllVersions(nextUp);
    final first = firstUnplayed == null
        ? null
        : await _withAllVersions(firstUnplayed);
    if (_isDisposed || request != _nextUpRequest) return;
    _nextUp = full;
    _firstUnplayed = first;
    _endRefresh();
    notifyListeners();
    unawaited(_behindThePage(_loadCrossLibraryCopies));
  }

  Future<void> _loadCrossLibraryCopies() async {
    final series = _item;
    final target = playEpisode;
    if (series == null || series.type != 'Series' || target == null) return;
    final season = target.parentIndexNumber;
    final number = target.indexNumber;
    if (season == null || number == null) return;
    // A card or list entry may carry no provider ids, so ask for them as the
    // player's lookup does.
    var ids = series.rawData['ProviderIds'];
    if (ids is! Map) {
      try {
        ids = (await _client.itemsApi.getItem(
          series.id,
          fields: 'ProviderIds',
        ))['ProviderIds'];
      } catch (e) {
        LabTimer.note(
          'Page versions: ids failed ($e)',
          replacing: 'Page versions',
        );
        return;
      }
    }
    if (ids is! Map) {
      LabTimer.note(
        'Page versions: show has no ids to match on',
        replacing: 'Page versions',
      );
      return;
    }

    final keys = [
      for (final provider in const ['tmdb', 'imdb', 'tvdb'])
        if (ids.entries
            .where((e) => e.key.toString().toLowerCase() == provider)
            .map((e) => e.value?.toString() ?? '')
            .where((v) => v.isNotEmpty)
            .firstOrNull
            case final id?)
          '$provider.${provider == 'imdb' ? id.toLowerCase() : id}',
    ];
    if (keys.isEmpty) {
      LabTimer.note(
        'Page versions: show has no ids to match on',
        replacing: 'Page versions',
      );
      return;
    }

    final request = ++_crossCopiesRequest;
    final copies = <CrossLibraryCopy>[];
    try {
      final found = await _client.itemsApi.getItems(
        recursive: true,
        includeItemTypes: const ['Series'],
        anyProviderIdEquals: keys.join(','),
        limit: 6,
        fields: '',
        enableTotalRecordCount: false,
      );
      for (final raw in (found['Items'] as List?) ?? const []) {
        final siblingId = (raw as Map)['Id']?.toString();
        if (siblingId == null || siblingId == itemId) continue;
        final seasons = await _client.itemsApi.getItems(
          parentId: siblingId,
          includeItemTypes: const ['Season'],
          fields: '',
          enableTotalRecordCount: false,
        );
        final seasonId = ((seasons['Items'] as List?) ?? const [])
            .cast<Map>()
            .where((e) => e['IndexNumber'] == season)
            .map((e) => e['Id']?.toString())
            .firstOrNull;
        if (seasonId == null) continue;
        final data = await _client.itemsApi.getEpisodes(
          siblingId,
          seasonId: seasonId,
          fields: '$_episodeOverviewFields,MediaSources',
        );
        final episodes = _mapItems((data['Items'] as List?) ?? const [])
            .where(isEligibleNextEpisodeCandidate)
            .toList();
        final at = episodes.indexWhere((e) => e.indexNumber == number);
        if (at >= 0) {
          copies.add(CrossLibraryCopy(episodes: episodes, index: at));
        }
      }
    } catch (e) {
      // Leaving the page cancels the lookup.
      if (_isDisposed || (e is DioException && CancelToken.isCancel(e))) return;
      LabTimer.note(
        'Page versions: lookup failed ($e)',
        replacing: 'Page versions',
      );
      notifyListeners();
      return;
    }
    if (_isDisposed || request != _crossCopiesRequest) return;
    LabTimer.note(
      'Page versions: ${target.mediaSources.length} here, '
      '${copies.length} in other libraries',
      replacing: 'Page versions',
    );
    if (copies.length == _crossCopies.length &&
        copies.every((c) => _crossCopies.any((o) => o.episode.id == c.episode.id))) {
      return;
    }
    _crossCopies = copies;
    notifyListeners();
  }

  Future<AggregatedItem> _withAllVersions(AggregatedItem episode) async {
    try {
      final full = await _client.itemsApi.getItem(
        episode.id,
        fields: 'MediaSources,MediaStreams',
      );
      final sources = full['MediaSources'];
      if (sources is List && sources.length > episode.mediaSources.length) {
        return AggregatedItem(
          id: episode.id,
          serverId: episode.serverId,
          rawData: {
            ...episode.rawData,
            'MediaSources': sources,
            if (full['MediaStreams'] != null)
              'MediaStreams': full['MediaStreams'],
          },
        );
      }
    } catch (_) {}
    return episode;
  }

  Future<AggregatedItem?> _loadFirstUnplayed() async {
    const limit = 3;
    try {
      final data = await _askForPage(
        () => _client.itemsApi.getItems(
          parentId: itemId,
          includeItemTypes: const ['Episode'],
          recursive: true,
          sortBy: 'ParentIndexNumber,IndexNumber',
          sortOrder: 'Ascending',
          filters: const ['IsUnplayed'],
          limit: limit,
          enableTotalRecordCount: false,
          fields: '$_episodeOverviewFields,MediaSources',
        ),
      );
      final items = (data['Items'] as List?) ?? const [];
      // Specials sort first, and are not where a show starts.
      final episodes = _mapItems(items).where((e) => e.parentIndexNumber != 0);
      if (episodes.isEmpty && items.length == limit) {
        return await _loadFirstUnplayedPastSpecials();
      }
      return episodes.where(isEligibleNextEpisodeCandidate).firstOrNull;
    } catch (_) {
      return null;
    }
  }

  /// For a show with more unplayed specials than were asked for. One with
  /// nothing else left to watch is known by its seasons, with no request.
  Future<AggregatedItem?> _loadFirstUnplayedPastSpecials() async {
    final seasons = _seasonsLoaded
        ? _seasons
        : _mapItems(((await _fetchSeasons())['Items'] as List?) ?? const []);
    final season = seasons
        .where((s) => (s.indexNumber ?? 0) > 0 && !s.isPlayed)
        .fold<AggregatedItem?>(
          null,
          (first, s) =>
              first == null || s.indexNumber! < first.indexNumber! ? s : first,
        );
    if (season == null) return null;
    final data = await _askForPage(
      () => _client.itemsApi.getEpisodes(
        itemId,
        seasonId: season.id,
        fields: _episodeOverviewFields,
      ),
    );
    // Emby lists specials in the season they aired in.
    return _mapItems((data['Items'] as List?) ?? const [])
        .where((e) => e.parentIndexNumber == season.indexNumber && !e.isPlayed)
        .where(isEligibleNextEpisodeCandidate)
        .firstOrNull;
  }

  /// [fallbackRating] is the rating to judge an item by when it carries none of
  /// its own, which is the normal case for an episode under a rated series.
  /// Without it, blocking a rating hides the series everywhere and leaves its
  /// episodes listed and playable underneath.
  List<AggregatedItem> _mapItems(List items, {String? fallbackRating}) {
    final mapped = items
        .cast<Map<String, dynamic>>()
        .map(
          (raw) => AggregatedItem(
            id: raw['Id']?.toString() ?? '',
            serverId: _serverId ?? _client.baseUrl,
            rawData: raw,
          ),
        )
        .toList();
    return withoutBlockedItems(mapped, fallbackRating: fallbackRating);
  }

  /// Reads the playlist from its start: one page, or as much as was already
  /// loaded after a title was moved or removed.
  Future<void> _loadTracks() async {
    markStep('playlist loading');
    final generation = ++_tracksGeneration;
    var failed = false;
    try {
      await _fetchTracks(
        start: 0,
        limit: math.max(_trackPageSize, _tracksFetched),
        generation: generation,
      );
    } catch (_) {
      failed = true;
    }
    if (_isDisposed || generation != _tracksGeneration) return;
    _tracksFailed = failed && _tracks.isEmpty;
    _tracksLoaded = true;
    markStep(
      failed
          ? 'playlist failed'
          : 'playlist ${_tracks.length} of $_tracksTotal',
    );
    notifyListeners();
  }

  Future<void> retryTracks() {
    _tracksLoaded = false;
    _tracksFailed = false;
    notifyListeners();
    return _loadTracks();
  }

  Future<void> _fetchTracks({
    required int start,
    required int limit,
    required int generation,
  }) async {
    final data = await _client.itemsApi.getPlaylistItems(
      itemId,
      startIndex: start,
      limit: limit,
      fields: _trackFields,
    );
    if (_isDisposed || generation != _tracksGeneration) return;
    final raw = (data['Items'] as List?) ?? const [];
    final page = _mapItems(raw);
    _tracks = start == 0 ? page : [..._tracks, ...page];
    _tracksFetched = start + raw.length;
    // A count below what has already arrived says nothing about the rest.
    final counted = (data['TotalRecordCount'] as num?)?.toInt() ?? 0;
    _hasMoreTracks =
        raw.isNotEmpty &&
        (counted >= _tracksFetched
            ? _tracksFetched < counted
            : raw.length == limit);
    _tracksTotal = _hasMoreTracks
        ? math.max(counted, _tracksFetched)
        : _tracks.length;
  }

  /// Adds the next page. A failed one is asked for again on the next scroll.
  Future<void> loadMoreTracks({int limit = _trackPageSize}) {
    if (!_hasMoreTracks) return Future.value();
    return _tracksPage ??= () async {
      try {
        await _fetchTracks(
          start: _tracksFetched,
          limit: limit,
          generation: _tracksGeneration,
        );
        notifyListeners();
      } catch (_) {}
    }().whenComplete(() => _tracksPage = null);
  }

  /// Reads on for what needs more than the rows on screen, up to
  /// [_trackFillLimit].
  Future<void> fillTracks() async {
    while (!_isDisposed && _hasMoreTracks && _tracks.length < _trackFillLimit) {
      final before = _tracksFetched;
      await loadMoreTracks(limit: _trackFillPageSize);
      if (_tracksFetched == before) return;
    }
  }

  String? _playlistEntryId(AggregatedItem track) =>
      track.rawData['PlaylistItemId']?.toString();

  Future<void> removeTrackFromPlaylist(AggregatedItem track) async {
    if (_item?.type != 'Playlist') return;
    final entryId = _playlistEntryId(track);
    if (entryId == null) return;

    final previousTracks = List<AggregatedItem>.from(_tracks);
    _tracks = _tracks.where((t) {
      final sameId = t.id == track.id;
      final sameEntry = _playlistEntryId(t) == entryId;
      return !(sameId && sameEntry);
    }).toList();
    notifyListeners();

    try {
      await _client.itemsApi.removeFromPlaylist(itemId, [entryId]);
      await _loadTracks();
      await _reload();
    } catch (_) {
      _tracks = previousTracks;
      notifyListeners();
    }
  }

  Future<void> reorderPlaylistTrack(int oldIndex, int newIndex) async {
    if (_item?.type != 'Playlist') return;
    if (oldIndex < 0 || oldIndex >= _tracks.length) {
      return;
    }
    final targetIndex = newIndex;
    if (targetIndex < 0 || targetIndex >= _tracks.length) {
      return;
    }

    final moved = _tracks[oldIndex];
    final entryId = _playlistEntryId(moved);
    if (entryId == null) return;

    final previousTracks = List<AggregatedItem>.from(_tracks);
    final reordered = List<AggregatedItem>.from(_tracks);
    final item = reordered.removeAt(oldIndex);
    reordered.insert(targetIndex, item);
    _tracks = reordered;
    notifyListeners();

    try {
      await _client.itemsApi.movePlaylistItem(itemId, entryId, targetIndex);
      await _loadTracks();
    } catch (_) {
      _tracks = previousTracks;
      notifyListeners();
    }
  }

  Future<void> renamePlaylist(String name) async {
    final item = _item;
    if (item == null || item.type != 'Playlist') return;
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed == item.name) return;

    final previous = item.name;
    final patched = Map<String, dynamic>.from(item.rawData)..['Name'] = trimmed;
    _item = AggregatedItem(
      id: item.id,
      serverId: item.serverId,
      rawData: patched,
    );
    notifyListeners();

    try {
      await _client.itemsApi.renamePlaylist(itemId, trimmed);
      await _reload();
    } catch (_) {
      final reverted = Map<String, dynamic>.from(item.rawData)
        ..['Name'] = previous;
      _item = AggregatedItem(
        id: item.id,
        serverId: item.serverId,
        rawData: reverted,
      );
      notifyListeners();
    }
  }

  /// Returns `null` when the item was deleted, otherwise why it failed.
  Future<DeleteItemFailure?> deleteItem() async {
    try {
      await _client.itemsApi.deleteItem(itemId);
      return null;
    } catch (e) {
      if (e is DioException) {
        // The body can be an HTML error page or JSON holding server paths, so
        // it gets logged instead of shown.
        debugPrint('[ItemDetailViewModel] Delete failed: ${e.response?.data}');
        return DeleteItemFailure(
          statusCode: e.response?.statusCode,
          detail: e.response?.statusMessage ?? e.message,
        );
      }
      debugPrint('[ItemDetailViewModel] Delete failed: $e');
      return const DeleteItemFailure();
    }
  }

  /// Reorders the whole index and starts the list again from the top.
  ///
  /// Only a slice of the collection is loaded, so re-sorting what is on screen
  /// would leave it holding one ordering while later pages arrive in another.
  Future<void> setCollectionSort(CollectionSortOption option) async {
    if (_collectionSort == option) return;
    _collectionSort = option;
    _playlistSortRefreshing = true;
    notifyListeners();
    try {
      // A saved order arrives ready to use, so the scan is only worth paying for
      // when the sort actually needs the keys.
      if (option != CollectionSortOption.custom) {
        await _ensurePlaylistIndexEntries();
      }
      _rebuildFlattenedIds();
      _resetPlaylistPaging();
      notifyListeners();
      await loadMorePlaylistItems();
    } finally {
      _playlistSortRefreshing = false;
      notifyListeners();
    }
  }

  /// Points [_flattenedIds] at the active sort. Every option lands here, so the
  /// index and the pages fetched from it can never describe different orders.
  void _rebuildFlattenedIds() {
    if (_collectionSort == CollectionSortOption.custom) {
      final custom = _customOrderIds;
      // Copied, so a later drag can't edit the saved order underneath itself.
      if (custom != null) _flattenedIds = List<String>.from(custom);
      return;
    }
    final entries = _playlistIndexEntries;
    if (entries == null || entries.isEmpty) return;
    // Sorted as a copy, so the entries keep the order the server gave them.
    final sorted = [...entries];
    switch (_collectionSort) {
      case CollectionSortOption.alphabetical:
        sorted.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      case CollectionSortOption.releaseAscending:
        sorted.sort(_PlaylistItemIndexEntry.compareReleaseAscending);
      case CollectionSortOption.releaseDescending:
        sorted.sort(
          (a, b) => _PlaylistItemIndexEntry.compareReleaseAscending(b, a),
        );
      case CollectionSortOption.server || CollectionSortOption.custom:
        break;
    }
    final seenIds = <String>{};
    _flattenedIds = [
      for (final e in sorted)
        if (seenIds.add(e.id)) e.id,
    ];
  }

  /// Drops the loaded pages so the next fetch starts at the head of the index.
  void _resetPlaylistPaging() {
    _playlistItems = const [];
    _playlistFetchedCount = 0;
    _playlistHasMore = _flattenedIds?.isNotEmpty ?? false;
  }

  Future<void> reorderCollectionPlaylistItem(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= _playlistItems.length) return;
    if (newIndex < 0 || newIndex >= _playlistItems.length) return;

    final reordered = List<AggregatedItem>.from(_playlistItems);
    final item = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, item);
    _playlistItems = reordered;
    _collectionSort = CollectionSortOption.custom;

    // The loaded items take the head of the index in their new order and the
    // rest keep theirs. Matching on id rather than position holds up even when
    // a page came back short because the server had dropped one of them.
    final ids = _flattenedIds;
    if (ids != null) {
      final loadedIds = reordered.map((i) => i.id).toList();
      final loaded = loadedIds.toSet();
      final merged = [...loadedIds, ...ids.where((id) => !loaded.contains(id))];
      _flattenedIds = merged;
      _customOrderIds = List<String>.from(merged);
    }

    notifyListeners();

    try {
      final syncService = GetIt.instance<PluginSyncService>();
      final order = _customOrderIds;
      if (syncService.collectionOrderSupported(_client) && order != null) {
        // The whole order goes up, otherwise the server forgets where the items
        // that haven't been paged in yet belong.
        await syncService.saveCustomCollectionOrder(_client, itemId, order);
      }
    } catch (_) {}
  }

  /// Fetches the first page of grid items.
  Future<void> _loadCollectionItems() async {
    try {
      await _fetchCollectionPage();
    } catch (_) {}
  }

  /// Fetches the next page of BoxSet top-level items for the **grid**.
  ///
  /// Grid and playlist are now independent.  This method only updates
  /// [_collectionItems]; playlist content is managed by [_buildPlaylistIndex]
  /// and [_fetchPlaylistPage].
  Future<void> _fetchCollectionPage() async {
    // Deliberately not recursive and not filtered by type. The server returns
    // exactly the collection's own members this way, episodes included, where
    // a recursive read either drags in every episode of a member series or,
    // filtered, drops episode members and leaves the grid blank.
    final data = await _client.itemsApi.getItems(
      parentId: itemId,
      startIndex: _collectionFetchedCount,
      limit: _collectionPageSize,
      fields: 'PrimaryImageAspectRatio,BasicSyncInfo,People',
    );
    final newItems = _mapItems((data['Items'] as List?) ?? []);
    final total = data['TotalRecordCount'] as int?;
    if (total != null) _collectionTotalCount = total;
    _collectionFetchedCount += newItems.length;
    // A server that leaves the total out would otherwise strand the grid on its
    // first page, so a full page is taken to mean there is more behind it.
    _collectionHasMore = total != null
        ? _collectionFetchedCount < _collectionTotalCount
        : newItems.length == _collectionPageSize;
    _collectionItems = [..._collectionItems, ...newItems];
    if ((_playlistIndexEntries == null || _playlistIndexEntries!.isEmpty) &&
        !_playlistIndexBuilding &&
        !_playlistFallbackTriggered) {
      _playlistFallbackTriggered = true;
      _buildPlaylistIndex();
    }
    notifyListeners();
  }

  /// Puts [_flattenedIds] in place, either from a saved order or by scanning
  /// the collection, then starts the first page.
  Future<void> _buildPlaylistIndex() async {
    _playlistIndexBuilding = true;
    notifyListeners();

    try {
      // A saved order still needs the scan to find members added since it was
      // saved. They go on the end in release order so they aren't lost.
      final syncService = GetIt.instance<PluginSyncService>();
      if (syncService.collectionOrderSupported(_client)) {
        try {
          final customOrder = await syncService.fetchCustomCollectionOrder(
            _client,
            itemId,
          );
          if (customOrder != null && customOrder.isNotEmpty) {
            _customOrderIds = customOrder;
            await _ensurePlaylistIndexEntries();
            final customSet = customOrder.toSet();
            final remaining = (_playlistIndexEntries ?? [])
                .where((e) => !customSet.contains(e.id))
                .toList()
              ..sort(_PlaylistItemIndexEntry.compareReleaseAscending);
            final seenIds = <String>{};
            _flattenedIds = [
              for (final id in [...customOrder, ...remaining.map((e) => e.id)])
                if (seenIds.add(id)) id,
            ];
            _customOrderIds = _flattenedIds;
            _collectionSort = CollectionSortOption.custom;
          }
        } catch (_) {}
      }

      if (_flattenedIds == null) {
        await _ensurePlaylistIndexEntries();
        _collectionSort = CollectionSortOption.server;
        _rebuildFlattenedIds();
      }

      _resetPlaylistPaging();
    } catch (_) {}

    _playlistIndexBuilding = false;
    notifyListeners();

    await loadMorePlaylistItems();
  }

  /// Walks the collection once to build [_playlistIndexEntries], the id and
  /// sort key of every playable item in it. Does nothing if they already exist.
  ///
  /// Only the keys are kept. The items themselves are read a page at a time by
  /// [_fetchPlaylistPage], so a collection of any size settles at a few KB.
  Future<void> _ensurePlaylistIndexEntries() async {
    if (_playlistIndexEntries != null) return;
    try {
      // Deliberately not recursive. The scan reads the collection's own members
      // and then asks each series for its episodes below, so walking the tree
      // here would spend the limit on episodes that arrive twice.
      final allData = await _client.itemsApi.getItems(
        parentId: itemId,
        limit: _indexScanLimit,
        fields: 'BasicSyncInfo',
      );
      final allTopLevel = _mapItems((allData['Items'] as List?) ?? []);

      final seriesItems = allTopLevel.where((i) => i.type == 'Series').toList();
      final episodesBySeries = <String, List<AggregatedItem>>{};

      // A batch at a time. One request per series all at once would open as
      // many sockets as the collection has shows.
      for (var i = 0; i < seriesItems.length; i += _indexScanBatchSize) {
        final end = i + _indexScanBatchSize;
        final batch = seriesItems.sublist(
          i,
          end < seriesItems.length ? end : seriesItems.length,
        );
        final episodeLists = await Future.wait(
          batch.map((series) async {
            try {
              final epData = await _client.itemsApi.getEpisodes(series.id);
              return _mapItems(
                (epData['Items'] as List?) ?? [],
                fallbackRating: _item?.officialRating,
              );
            } catch (_) {
              return const <AggregatedItem>[];
            }
          }),
        );
        for (var j = 0; j < batch.length; j++) {
          episodesBySeries[batch[j].id] = episodeLists[j];
        }
      }

      // Each series' episodes take its place, so the server's order holds.
      final flat = [
        for (final item in allTopLevel)
          if (item.type == 'Series')
            ...?episodesBySeries[item.id]
          else if (_playableTypes.contains(item.type))
            item,
      ];

      final seenIds = <String>{};
      final uniqueFlat = [
        for (final item in flat)
          if (seenIds.add(item.id)) item,
      ];

      _playlistIndexEntries = uniqueFlat
          .map(
            (i) => _PlaylistItemIndexEntry(
              id: i.id,
              name: i.name,
              premiereDate: i.premiereDate,
              productionYear: i.productionYear,
            ),
          )
          .toList();
    } catch (_) {}
    if (_playlistIndexEntries == null || _playlistIndexEntries!.isEmpty) {
      if (_collectionItems.isNotEmpty) {
        final seenIds = <String>{};
        _playlistIndexEntries = _collectionItems
            .where((i) => _playableTypes.contains(i.type) && seenIds.add(i.id))
            .map(
              (i) => _PlaylistItemIndexEntry(
                id: i.id,
                name: i.name,
                premiereDate: i.premiereDate,
                productionYear: i.productionYear,
              ),
            )
            .toList();
      }
    }
  }

  /// Reads the next run of ids into [_playlistItems].
  ///
  /// Progress is counted in index positions rather than items returned, so an
  /// id the server no longer knows about can't stall the list.
  Future<void> _fetchPlaylistPage() async {
    final ids = _flattenedIds;
    if (ids == null || _playlistFetchedCount >= ids.length) return;

    final end = (_playlistFetchedCount + _playlistPageSize).clamp(
      0,
      ids.length,
    );
    final batch = ids.sublist(_playlistFetchedCount, end);

    final data = await _client.itemsApi.getItems(
      ids: batch,
      fields: 'PrimaryImageAspectRatio,BasicSyncInfo,People,Overview',
    );
    final items = _mapItems((data['Items'] as List?) ?? []);

    // The by-id endpoint answers in whatever order it likes.
    final orderMap = {for (var i = 0; i < batch.length; i++) batch[i]: i};
    items.sort(
      (a, b) => (orderMap[a.id] ?? batch.length)
          .compareTo(orderMap[b.id] ?? batch.length),
    );

    _playlistFetchedCount += batch.length;
    _playlistHasMore = _playlistFetchedCount < ids.length;

    _playlistItems = [..._playlistItems, ...items];

    _resolveNextUp();
    notifyListeners();
  }

  /// Picks the first unwatched item, or the first item once the whole
  /// collection has been watched.
  ///
  /// Only the loaded head is visible here, so a watched head with pages still
  /// to come is left alone. Wrapping to the start then would point at item one
  /// while the next unseen one is further down.
  void _resolveNextUp() {
    if (_playlistItems.isEmpty) {
      _nextUp = null;
      return;
    }
    final unwatched = _playlistItems
        .where((item) => item.rawData['UserData']?['Played'] != true)
        .firstOrNull;
    if (unwatched != null) {
      _nextUp = unwatched;
    } else if (!_playlistHasMore) {
      _nextUp = _playlistItems.first;
    }
  }

  /// Called by the UI scroll listener to load the next grid page.
  Future<void> loadMoreCollectionItems() async {
    if (_collectionLoadingMore || !_collectionHasMore) return;
    _collectionLoadingMore = true;
    notifyListeners();
    try {
      await _fetchCollectionPage();
    } catch (_) {}
    _collectionLoadingMore = false;
    notifyListeners();
  }

  /// Called by the UI scroll listener to load the next playlist page.
  Future<void> loadMorePlaylistItems() async {
    if (_playlistLoadingMore || !_playlistHasMore || _playlistIndexBuilding) {
      return;
    }
    _playlistLoadingMore = true;
    notifyListeners();
    try {
      await _fetchPlaylistPage();
    } catch (_) {}
    _playlistLoadingMore = false;
    notifyListeners();
  }

  /// Refreshes the already loaded BoxSet collection cards without resetting
  /// pagination, scroll position, focus or the detail screen state.
  ///
  /// Used after an item mutation (watched/favorite/etc.). Only the items that
  /// are currently loaded are hydrated again from the server.
  Future<void> refreshCollectionItems() async {
    if (_collectionItems.isEmpty) {
      return;
    }

    final ids = _collectionItems
        .map((item) => item.id)
        .where((id) => id.isNotEmpty)
        .toList(growable: false);

    if (ids.isEmpty) {
      return;
    }

    try {
      final refreshedById = await _refetchItemsById(ids, _collectionPageSize);

      if (refreshedById.isEmpty) {
        return;
      }

      _collectionItems = _collectionItems
          .map((item) => refreshedById[item.id] ?? item)
          .toList(growable: false);

      notifyListeners();
    } catch (_) {}
  }

  /// Re-reads [ids] a page at a time. One request carrying every loaded id
  /// builds a query string long enough for the server to reject.
  Future<Map<String, AggregatedItem>> _refetchItemsById(
    List<String> ids,
    int pageSize,
  ) async {
    final refreshedById = <String, AggregatedItem>{};

    for (var start = 0; start < ids.length; start += pageSize) {
      final end = start + pageSize;
      final data = await _client.itemsApi.getItems(
        ids: ids.sublist(start, end > ids.length ? ids.length : end),
        fields: 'PrimaryImageAspectRatio,BasicSyncInfo,People,Overview',
      );

      for (final item in _mapItems((data['Items'] as List?) ?? const [])) {
        refreshedById[item.id] = item;
      }
    }

    return refreshedById;
  }

  /// Refreshes the already loaded BoxSet playlist cards without rebuilding the
  /// playlist index or resetting pagination.
  ///
  /// This keeps the active sort, loaded page count, focus and horizontal scroll
  /// completely intact while updating UserData such as watched/progress state.
  Future<void> refreshPlaylistItems() async {
    if (_playlistItems.isEmpty) {
      return;
    }

    final ids = _playlistItems
        .map((item) => item.id)
        .where((id) => id.isNotEmpty)
        .toList(growable: false);

    if (ids.isEmpty) {
      return;
    }

    try {
      final refreshedById = await _refetchItemsById(ids, _playlistPageSize);

      if (refreshedById.isEmpty) {
        return;
      }

      _playlistItems = _playlistItems
          .map((item) => refreshedById[item.id] ?? item)
          .toList(growable: false);

      _resolveNextUp();

      notifyListeners();
    } catch (_) {}
  }

  bool _isParentCollectionsLoadCurrent(int load) =>
      !_isDisposed && load == _parentCollectionsLoad;

  /// Loads membership only for a detail layout that draws the collections row.
  /// Usually a few requests, yielding to the page's own. A server that can't
  /// filter collections by member is asked about every one of them, unless
  /// [scanAll] is off: the row then stays out.
  ///
  /// Without [contents] the collections come as the server lists them, and
  /// their titles wait for [loadParentCollectionContents]. A film's series has
  /// a row of its own, so that one is read first.
  Future<void> loadParentCollections({
    bool scanAll = true,
    bool contents = true,
  }) => _behindThePage(() => _loadParentCollections(scanAll, contents));

  Future<void> _loadParentCollections(
    bool scanAll,
    bool contents,
  ) async {
    final item = _item;
    // Waits for the full item, so the card copy doesn't start a scan that
    // competes with getItem.
    if (_isDisposed ||
        _state != ItemDetailState.ready ||
        _isCardCopy ||
        _parentCollectionsRequested ||
        item == null ||
        !const {'Series', 'Movie', 'Trailer', 'Video'}.contains(item.type)) {
      return;
    }
    _parentCollectionsRequested = true;
    final load = _parentCollectionsLoad;

    LabTimer.start('alsoIn');
    try {
      // Candidates in a stable order (ancestors, then by name), so the rows
      // don't shuffle around between opens.
      final candidates = <String, Map<String, dynamic>>{};
      void addCandidate(Map<String, dynamic> raw) {
        final id = raw['Id']?.toString();
        if (id == null || id.isEmpty || raw['Name'] == null) return;
        candidates.putIfAbsent(id, () => raw);
      }

      final (ancestors, listed) = await (
        _client.itemsApi.getAncestors(item.id),
        _client.itemsApi.getCollectionsContaining(
          item.id,
          fields: _boxSetCardFields,
        ),
      ).wait;
      if (!_isParentCollectionsLoadCurrent(load)) return;
      for (final ancestor in ancestors) {
        if (ancestor['Type'] == 'BoxSet') addCandidate(ancestor);
      }
      if (listed != null) {
        listed.forEach(addCandidate);
      } else if (scanAll) {
        // The server can't filter by member, so every collection is asked.
        final scanned = await _findParentCollectionsByScanningBoxSets(
          item.id,
          load,
        );
        if (!_isParentCollectionsLoadCurrent(load)) return;
        scanned.forEach(addCandidate);
      }

      final entries = candidates.entries.toList(growable: false);
      final foundIn = LabTimer.elapsed('alsoIn');
      if (!contents && listed != null) {
        final checks = CollectionChecks();
        final read = await _readFilmSeries(entries, item, checks);
        if (!_isParentCollectionsLoadCurrent(load)) return;
        _parentCollectionsListed = true;
        // Titles already here stay, so an open list of them doesn't empty.
        final drawn = _parentCollections.isNotEmpty;
        final held = {for (final c in _parentCollections) c.id: c.items};
        _parentCollections = [
          for (final entry in entries)
            if (read.containsKey(entry.key))
              ?read[entry.key]
            else
              _parentCollectionOf(entry, item, held[entry.key] ?? const []),
        ];
        final readIn = LabTimer.elapsed('alsoIn');
        if (foundIn != null && readIn != null) {
          LabTimer.note(
            alsoInLine(
              shown: _parentCollections.length,
              found: entries.length,
              foundIn: foundIn,
              checks: read.isEmpty ? null : checks,
              checkedIn: read.isEmpty ? null : readIn - foundIn,
            ),
          );
        }
        if (drawn || _parentCollections.isNotEmpty) notifyListeners();
        return;
      }
      final checks = CollectionChecks();
      final found = await Future.wait([
        for (final entry in entries) _parentCollection(entry, item, checks),
      ]);
      if (!_isParentCollectionsLoadCurrent(load)) return;

      _parentCollections = found.whereType<ParentCollection>().toList();
      final checkedIn = LabTimer.elapsed('alsoIn');
      if (foundIn != null && checkedIn != null) {
        LabTimer.note(
          alsoInLine(
            shown: _parentCollections.length,
            found: entries.length,
            checks: checks,
            foundIn: foundIn,
            checkedIn: checkedIn - foundIn,
            how: listed != null
                ? null
                : scanAll
                ? 'scanned every collection'
                : 'server cannot filter',
          ),
        );
      }
      if (_parentCollections.isNotEmpty) notifyListeners();
    } catch (_) {
      LabTimer.stop('alsoIn', 'Also in: request failed');
    }
  }

  static const _boxSetCardFields =
      'BasicSyncInfo,PrimaryImageAspectRatio,ImageTags,ProviderIds';

  /// Reads the collections that can be a film's series, by id: the one TMDB
  /// names for it alone when that holds another film, else every TMDB one.
  /// Null for one that turns out not to hold the film; one that couldn't be
  /// read is left out.
  Future<Map<String, ParentCollection?>> _readFilmSeries(
    List<MapEntry<String, Map<String, dynamic>>> boxSets,
    AggregatedItem item,
    CollectionChecks checks,
  ) async {
    final read = <String, ParentCollection?>{};
    if (item.type != 'Movie') return read;
    Future<void> readAll(Iterable<ParentCollection> collections) =>
        Future.wait([
          for (final collection in collections)
            () async {
              try {
                read[collection.id] = await _readParentCollection(
                  MapEntry(collection.id, collection.boxSetItem.rawData),
                  item,
                  checks,
                );
              } catch (_) {
                checks.failed++;
              }
            }(),
        ]);

    final tmdb = [
      for (final boxSet in boxSets) _parentCollectionOf(boxSet, item, const []),
    ].where((c) => c.boxSetItem.providerId('Tmdb') != null).toList();
    final own = item.providerId('TmdbCollection');
    bool isOwn(ParentCollection c) => c.boxSetItem.providerId('Tmdb') == own;
    await readAll(tmdb.where(isOwn));
    if (filmSeriesOf(item, [...read.values.nonNulls]) == null) {
      await readAll(tmdb.where((c) => !isOwn(c)));
    }
    return read;
  }

  /// [_readParentCollection], or null when the server didn't answer.
  Future<ParentCollection?> _parentCollection(
    MapEntry<String, Map<String, dynamic>> boxSet,
    AggregatedItem item,
    CollectionChecks checks,
  ) async {
    try {
      return await _readParentCollection(boxSet, item, checks);
    } catch (_) {
      checks.failed++;
      return null;
    }
  }

  /// The collection's row, or null when neither [item] nor another copy of it
  /// is one of its own entries.
  /// Membership is a direct-children question: walking the tree would report
  /// an episode as belonging to whatever collection holds its series.
  Future<ParentCollection?> _readParentCollection(
    MapEntry<String, Map<String, dynamic>> boxSet,
    AggregatedItem item,
    CollectionChecks checks,
  ) async {
    // Not recursive and not filtered, same as the collection grid, so a
    // collection made of episodes still shows its members here.
    final data = await _client.itemsApi.getItems(
      parentId: boxSet.key,
      sortBy: 'PremiereDate,SortName',
      sortOrder: 'Ascending',
      fields: 'PrimaryImageAspectRatio,BasicSyncInfo,ProviderIds',
    );
    final items = _mapItems((data['Items'] as List?) ?? const []);
    final isMember = items.any((e) => e.id == item.id || item.isCopyOf(e));
    checks.largest = math.max(checks.largest, items.length);
    if (!isMember) {
      checks.notIn.add(boxSet.value['Name'].toString());
      return null;
    }
    return _parentCollectionOf(
      boxSet,
      item,
      _sortCollectionByReleaseOrder(items),
    );
  }

  ParentCollection _parentCollectionOf(
    MapEntry<String, Map<String, dynamic>> boxSet,
    AggregatedItem item,
    List<AggregatedItem> items,
  ) => ParentCollection(
    id: boxSet.key,
    name: boxSet.value['Name'].toString(),
    boxSetItem: AggregatedItem(
      id: boxSet.key,
      serverId: item.serverId,
      rawData: Map<String, dynamic>.from(boxSet.value),
    ),
    items: items,
  );

  Future<void>? _parentContentsPass;

  /// Reads the titles of the collections that came without them, each shown
  /// as it lands.
  Future<void> loadParentCollectionContents() =>
      _parentContentsPass ??= _loadParentCollectionContents().whenComplete(
        () => _parentContentsPass = null,
      );

  Future<void> _loadParentCollectionContents() async {
    final item = _item;
    final load = _parentCollectionsLoad;
    final waiting = [
      for (final collection in _parentCollections)
        if (collection.items.isEmpty) collection,
    ];
    if (item == null || waiting.isEmpty) return;

    LabTimer.start('alsoInContents');
    final checks = CollectionChecks();
    var read = 0;
    await Future.wait([
      for (final collection in waiting)
        () async {
          final full = await _parentCollection(
            MapEntry(collection.id, collection.boxSetItem.rawData),
            item,
            checks,
          );
          if (full == null || !_isParentCollectionsLoadCurrent(load)) return;
          read++;
          _parentCollections = [
            for (final current in _parentCollections)
              current.id == full.id ? current.withItems(full.items) : current,
          ];
          notifyListeners();
        }(),
    ]);
    if (!_isParentCollectionsLoadCurrent(load)) return;
    final checkedIn = LabTimer.elapsed('alsoInContents');
    if (checkedIn == null) return;
    LabTimer.note(
      alsoInLine(
        shown: read,
        found: waiting.length,
        checks: checks,
        checkedIn: checkedIn,
      ),
    );
  }

  /// Asks every collection whether it lists [itemId]: one request each, so
  /// only for servers that can't filter collections by member.
  Future<List<Map<String, dynamic>>> _findParentCollectionsByScanningBoxSets(
    String itemId,
    int load,
  ) async {
    final result = <Map<String, dynamic>>[];
    try {
      const pageSize = 200;
      var startIndex = 0;

      while (_isParentCollectionsLoadCurrent(load)) {
        final data = await _client.itemsApi.getItems(
          includeItemTypes: ['BoxSet'],
          recursive: true,
          sortBy: 'SortName',
          fields: _boxSetCardFields,
          startIndex: startIndex,
          limit: pageSize,
          enableTotalRecordCount: true,
        );
        if (!_isParentCollectionsLoadCurrent(load)) break;
        final boxSets = (data['Items'] as List?) ?? const [];
        if (boxSets.isEmpty) {
          break;
        }

        final candidates = <({String id, String name, Map<String, dynamic> rawData})>[];
        for (final raw in boxSets.whereType<Map>()) {
          final boxSet = raw.cast<String, dynamic>();
          final boxSetId = boxSet['Id']?.toString();
          final boxSetName = boxSet['Name']?.toString();
          if (boxSetId == null || boxSetId.isEmpty || boxSetName == null) {
            continue;
          }
          candidates.add((id: boxSetId, name: boxSetName, rawData: boxSet));
        }

        // Leave room in the request queue for the page's other data.
        const maxConcurrent = 3;
        for (var i = 0; i < candidates.length; i += maxConcurrent) {
          if (!_isParentCollectionsLoadCurrent(load)) break;
          final batch = candidates.skip(i).take(maxConcurrent);
          await Future.wait(batch.map((candidate) async {
            final membership = await _client.itemsApi.getItems(
              parentId: candidate.id,
              fields: 'BasicSyncInfo',
            );
            final members = (membership['Items'] as List?) ?? const [];
            final hasItem = members.whereType<Map>().any((entry) {
              final map = entry.cast<String, dynamic>();
              return map['Id'] == itemId;
            });
            if (hasItem) result.add(candidate.rawData);
          }));
        }

        if (boxSets.length < pageSize) {
          break;
        }
        startIndex += boxSets.length;
      }
    } catch (_) {}

    return result;
  }

  List<AggregatedItem> _sortCollectionByReleaseOrder(
    List<AggregatedItem> items,
  ) {
    final sorted = List<AggregatedItem>.from(items);
    sorted.sort((a, b) {
      final aDate = a.premiereDate;
      final bDate = b.premiereDate;
      if (aDate != null && bDate != null) {
        final byDate = aDate.compareTo(bDate);
        if (byDate != 0) {
          return byDate;
        }
      } else if (aDate != null) {
        return -1;
      } else if (bDate != null) {
        return 1;
      }

      final aYear = a.productionYear;
      final bYear = b.productionYear;
      if (aYear != null && bYear != null) {
        final byYear = aYear.compareTo(bYear);
        if (byYear != 0) {
          return byYear;
        }
      } else if (aYear != null) {
        return -1;
      } else if (bYear != null) {
        return 1;
      }

      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return sorted;
  }

  Future<void> _loadFeatures() async {
    final parts = _loadAdditionalParts();
    try {
      final items = await _client.itemsApi.getSpecialFeatures(itemId);
      final mapped = _mapItems(items).where((item) => item.id != itemId).toList()
        ..sort(compareFeatures);
      _features = [
        ...await parts,
        ...mapped,
      ];
      notifyListeners();
    } catch (_) {
      _features = await parts;
      notifyListeners();
    }
  }

  // A movie split across files, like DVD1 and DVD2, lists the other files as
  // its parts. They're tagged so the extras rows give them their own heading.
  Future<List<AggregatedItem>> _loadAdditionalParts() async {
    if ((_item?.partCount ?? 1) < 2) return const [];
    try {
      final parts = await _client.itemsApi.getAdditionalParts(itemId);
      return _mapItems([
        for (final part in parts) {...part, '__moonfinAdditionalPart': true},
      ]);
    } catch (_) {
      return const [];
    }
  }

  static const _filmographyPage = 100;

  /// The most episodes TV's person page reads. A director or a chat show's host
  /// can have thousands.
  static const _filmographyEpisodeLimit = 300;

  // Overview for the guest episode cards, which have no hero to say it.
  // ProviderIds so the 4K and HD libraries' copies fold into one card.
  static const _filmographyFields =
      'PrimaryImageAspectRatio,BasicSyncInfo,Overview,ProviderIds';

  /// A person's titles, newest first. TV's page counts them and has no use for
  /// an episode's cast, so there every film and show comes first and the
  /// episodes after, without the cast.
  Future<void> _loadFilmography() async {
    final copies = <String, AggregatedItem>{};
    final titles = <AggregatedItem>[];

    /// Reads [types] a page at a time, no more than [most] of them, and says
    /// whether that was all there are.
    Future<bool> read(List<String> types, String fields, {int? most}) async {
      for (
        var start = 0;
        most == null || start < most;
        start += _filmographyPage
      ) {
        final data = await _client.itemsApi.getItems(
          personIds: [itemId],
          includeItemTypes: types,
          sortBy: 'PremiereDate',
          sortOrder: 'Descending',
          recursive: true,
          startIndex: start == 0 ? null : start,
          limit: _filmographyPage,
          fields: fields,
          enableTotalRecordCount: false,
        );
        if (_isDisposed) return false;
        final items = (data['Items'] as List?) ?? [];
        // The cards don't know whose page they're on, so each title carries
        // the role for its subtitle and lets go of the rest of the cast.
        for (final item in foldCopies(_mapItems(items), copies)) {
          titles.add(
            AggregatedItem(
              id: item.id,
              serverId: item.serverId,
              rawData: {
                ...item.rawData,
                '__moonfinPersonRole': item.roleOf(itemId),
              }..remove('People'),
            ),
          );
        }
        _filmography = userDataSync.applyAll(List.of(titles));
        _filmographyAnswered = true;
        final all = items.length < _filmographyPage;
        if (all) return true;
        notifyListeners();
      }
      return false;
    }

    const titleTypes = ['Movie', 'Series', 'MusicVideo'];
    const withCast = '$_filmographyFields,People';
    try {
      if (PlatformDetection.isTV) {
        _filmographyComplete = await read(titleTypes, withCast);
        notifyListeners();
        if (_isDisposed) return;
        _filmographyEpisodesComplete = await read(
          const ['Episode'],
          _filmographyFields,
          most: _filmographyEpisodeLimit,
        );
      } else {
        await read(
          const [...titleTypes, 'Episode'],
          withCast,
          most: _filmographyPage,
        );
      }
    } catch (_) {
      _filmographyAnswered = true;
    }
    notifyListeners();
  }

  Future<void> _loadPersonAccounts() async {
    final tmdbId = _item?.tmdbId;
    if (tmdbId == null || tmdbId.isEmpty) return;
    final getIt = GetIt.instance;
    if (!getIt.isRegistered<PluginSyncService>() ||
        !getIt<PluginSyncService>().tmdbPersonLinksAvailable ||
        !DetailSection.personLinks.isOffered ||
        !DetailSectionVisibility.of(
          getIt<UserPreferences>(),
        ).shows(DetailSection.personLinks)) {
      return;
    }
    final accounts = await _tmdbRepository.getPersonAccounts(tmdbId);
    if (accounts == null) return;
    _personAccounts = accounts;
    notifyListeners();
  }

  Future<void> _loadReviews() async {
    final item = _item;
    final tmdbId = item?.tmdbId;
    if (item == null || tmdbId == null || tmdbId.isEmpty) return;
    if (!DetailSection.reviews.isOffered ||
        !DetailSectionVisibility.of(
          GetIt.instance<UserPreferences>(),
        ).shows(DetailSection.reviews)) {
      return;
    }
    final reviews = await _tmdbRepository.getReviews(
      tmdbId: tmdbId,
      type: item.type == 'Series' ? 'tv' : 'movie',
      language: currentAppLocale().toLanguageTag(),
    );
    if (reviews == null || reviews.isEmpty || _item?.id != item.id) return;
    _reviews = reviews;
    notifyListeners();
  }

  Future<void> _loadSimilar() async {
    try {
      var item = _item;
      // A season has no likeness of its own, so it takes its show's.
      final seriesId = item?.type == 'Season' ? item?.seriesId : null;
      if (seriesId != null) {
        try {
          item = AggregatedItem(
            id: seriesId,
            serverId: _serverId ?? _client.baseUrl,
            rawData: await _client.itemsApi.getItem(seriesId),
          );
        } catch (_) {}
      }
      final similarId = seriesId ?? itemId;
      if (item != null && (item.type == 'Movie' || item.type == 'Series')) {
        try {
          final prefs = GetIt.instance<UserPreferences>();
          final sourceSetting = similarItemsSource(
            setting: prefs.get(UserPreferences.recommendationSystemSource),
            kidsMode: prefs.get(UserPreferences.kidsModeEnabled),
          );

          if (sourceSetting == RecommendationSystemSource.server) {
            _similar = await _serverSimilar(similarId);
            _similarSource = SimilarSource.jellyfin;
            return;
          }

          if (sourceSetting == RecommendationSystemSource.hybrid) {
            final picks = await Future.wait([
              _serverSimilar(similarId).catchError((_) => <AggregatedItem>[]),
              _embxSimilar(item).catchError((_) => <AggregatedItem>[]),
            ]);
            final merged = mergeRecommendations(picks[0], picks[1], _similarLimit);
            if (merged.isNotEmpty) {
              _similar = merged;
              _similarSource = SimilarSource.embx;
              return;
            }
          } else if (sourceSetting == RecommendationSystemSource.local) {
            final recommended = await _embxSimilar(item);
            if (recommended.isNotEmpty) {
              _similar = recommended;
              _similarSource = SimilarSource.embx;
              return;
            }
          } else {
            final recommended = await GetIt.instance<RowDataSource>()
                .getRecommendations(
                  serverId: _serverId ?? _client.baseUrl,
                  baseItem: item,
                  isLocal: false,
                  limit: _similarLimit,
                  includeWatched: true,
                );
            // An empty list falls through to the server's similar items below.
            if (recommended.isNotEmpty) {
              _similar = recommended;
              _similarSource = SimilarSource.tmdb;
              return;
            }
          }
        } catch (e) {
          debugPrint('[ItemDetailViewModel] Custom recommendation system failed: $e');
        }
      }

      try {
        final data = await _client.itemsApi.getSimilarItems(
          similarId,
          limit: _similarLimit,
        );
        final items = (data['Items'] as List?) ?? [];
        _similar = _mapItems(items);
        _similarSource = SimilarSource.jellyfin;
      } catch (_) {}
    } finally {
      _similarInitialLoadComplete = true;
      notifyListeners();
    }
  }

  /// The server's own similar items, without the server's plugin standing in.
  Future<List<AggregatedItem>> _serverSimilar(String id) async {
    final data = await _client.itemsApi.getSimilarItems(
      id,
      limit: _similarLimit,
      bypass: 'moonfin',
    );
    return _mapItems((data['Items'] as List?) ?? []);
  }

  /// EmbX Recommends: Moonbase scores the library when it says it can, and
  /// otherwise this device does.
  Future<List<AggregatedItem>> _embxSimilar(AggregatedItem item) async {
    if (GetIt.instance.isRegistered<PluginSyncService>()) {
      final pluginSync = GetIt.instance<PluginSyncService>();
      if (pluginSync.recommendationsSupported) {
        try {
          final data = await pluginSync.fetchSimilarItems(
            _client,
            item.id,
            limit: _similarLimit,
          );
          final items = (data?['Items'] as List?) ?? [];
          if (items.isNotEmpty) return _mapItems(items);
        } catch (e) {
          debugPrint('[ItemDetailViewModel] Server plugin recommendation failed, falling back to local: $e');
        }
      }
    }
    return GetIt.instance<RowDataSource>().getRecommendations(
      serverId: _serverId ?? _client.baseUrl,
      baseItem: item,
      isLocal: true,
      limit: _similarLimit,
      includeWatched: true,
    );
  }

  Future<void> _loadRatings() async {
    final item = _item;
    if (item == null) return;

    if (item.type == 'Episode') {
      if (!GetIt.instance<UserPreferences>().canFetchEpisodeRatings) return;

      final seriesId = item.seriesId;
      final season = item.parentIndexNumber;
      final episode = item.indexNumber;

      if (seriesId != null && season != null && episode != null) {
        try {
          final seriesData = await _client.itemsApi.getItem(seriesId);
          final seriesTmdbId = (seriesData['ProviderIds'] as Map?)?['Tmdb']?.toString();
          if (seriesTmdbId != null && seriesTmdbId.isNotEmpty) {
            final rating = await _tmdbRepository.getEpisodeRating(
              tmdbId: seriesTmdbId,
              season: season,
              episode: episode,
            );
            if (rating != null && rating > 0) {
              _ratings = {'tmdb_episode': rating};
              notifyListeners();
            }
          }
        } catch (_) {}
      }
      return;
    }

    if (!GetIt.instance<UserPreferences>()
        .get(UserPreferences.enableAdditionalRatings)) {
      return;
    }

    final tmdbId = item.tmdbId;
    if (tmdbId == null) return;
    final mediaType = item.type ?? 'Movie';

    try {
      final result = await _mdbListRepository.getRatings(
        tmdbId: tmdbId,
        mediaType: mediaType,
      );
      if (result != null && result.isNotEmpty) {
        _ratings = result;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _loadUpcomingEpisode() async {
    final item = _item;
    if (item == null || item.type != 'Series') return;
    try {
      if (!GetIt.instance.isRegistered<UpcomingEpisodeService>()) return;
      final service = GetIt.instance<UpcomingEpisodeService>();
      final cached = service.getCached(item.id);
      if (cached != null) {
        _upcomingEpisode = cached;
        notifyListeners();
        return;
      }
      final episode = await service.resolveUpcomingEpisode(
        seriesId: item.id,
        providerIds: item.providerIds,
      );
      if (_isDisposed) return;
      if (episode != null && !episode.hasAired) {
        _upcomingEpisode = episode;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[ItemDetailViewModel] Upcoming episode resolution failed: $e');
    }
  }

  Future<void> toggleFavorite() async {
    final item = _item;
    if (item == null) return;
    final newState = !item.isFavorite;
    _applyOptimisticUpdate({'IsFavorite': newState});
    try {
      await _mutations.setFavorite(itemId, isFavorite: newState);
      await _reload();
    } catch (_) {
      _applyOptimisticUpdate({'IsFavorite': !newState});
    }
  }

  Future<void> togglePlayed() async {
    final item = _item;
    if (item == null) return;
    final newState = !item.isPlayed;
    _applyOptimisticUpdate({'Played': newState});
    try {
      await _mutations.setPlayed(itemId, isPlayed: newState);
      await _reload();
      // The server marks every episode underneath too, but only this id was
      // published, so read the episodes and seasons back rather than wait
      // for the socket to report each of them.
      final type = _item?.type;
      if (type == 'Series' || type == 'Season') {
        _userDataStale = true;
        await syncUserDataIfStale();
      }
    } catch (_) {
      _applyOptimisticUpdate({'Played': !newState});
    }
  }

  Future<void> setThumbRating(bool likes) async {
    return _mutateRating(
      {'Likes': likes},
      () => _mutations.setRating(itemId, likes: likes),
    );
  }

  Future<void> setNumericRating(double rating) async {
    if (!rating.isFinite || rating < 0 || rating > 10) {
      throw ArgumentError.value(rating, 'rating', 'must be between 0 and 10');
    }
    return _mutateRating(
      {
        'Rating': rating,
        'Likes': rating >= AggregatedItem.likedRatingThreshold,
      },
      () => _mutations.setNumericRating(itemId, rating: rating),
    );
  }

  Future<void> clearRating() async {
    return _mutateRating(
      {'Rating': null, 'Likes': null},
      () => _mutations.clearRating(itemId),
    );
  }

  Future<void> _mutateRating(
    Map<String, dynamic> userDataPatch,
    Future<void> Function() mutation,
  ) async {
    if (_isRatingMutationInProgress) return;
    final previousUserData = _copyUserData();
    _isRatingMutationInProgress = true;
    try {
      _applyOptimisticUpdate(userDataPatch);
      await mutation();
      await _reload();
    } catch (_) {
      _restoreUserData(previousUserData);
      rethrow;
    } finally {
      _isRatingMutationInProgress = false;
      notifyListeners();
    }
  }

  Map<String, dynamic>? _copyUserData() {
    final userData = _item?.rawData['UserData'];
    return userData is Map ? Map<String, dynamic>.from(userData) : null;
  }

  void _restoreUserData(Map<String, dynamic>? userData) {
    final item = _item;
    if (item == null) return;
    final updatedRaw = Map<String, dynamic>.from(item.rawData);
    if (userData == null) {
      updatedRaw.remove('UserData');
    } else {
      updatedRaw['UserData'] = userData;
    }
    _item = AggregatedItem(
      id: item.id,
      serverId: item.serverId,
      rawData: updatedRaw,
    );
    notifyListeners();
  }

  void _applyOptimisticUpdate(Map<String, dynamic> userDataPatch) {
    final item = _item;
    if (item == null) return;
    final updatedRaw = Map<String, dynamic>.from(item.rawData);
    final userData = Map<String, dynamic>.from(
      (updatedRaw['UserData'] as Map?) ?? {},
    );
    userData.addAll(userDataPatch);
    updatedRaw['UserData'] = userData;
    _item = AggregatedItem(
      id: item.id,
      serverId: item.serverId,
      rawData: updatedRaw,
    );
    notifyListeners();
  }

  Future<void> _reload() async {
    try {
      final data = await _client.itemsApi.getItem(itemId);
      _item = AggregatedItem(
        id: itemId,
        serverId: _serverId ?? _client.baseUrl,
        rawData: _withProbedSources(data),
      );
      notifyListeners();
    } catch (_) {}
  }

  List<Map<String, dynamic>>? _cachedEpisodeDirectors;
  List<Map<String, dynamic>>? _cachedEpisodeWriters;
  AggregatedItem? _cachedEpisodeCrewItem;

  void _ensureEpisodeCrew() {
    if (identical(_cachedEpisodeCrewItem, _item)) return;
    _cachedEpisodeCrewItem = _item;
    final item = _item;
    if (item?.type != 'Episode') {
      _cachedEpisodeDirectors = null;
      _cachedEpisodeWriters = null;
      return;
    }
    final l10n = currentAppLocalizations();
    _cachedEpisodeDirectors = item!.people
        .where((p) => p['Type'] == 'Director')
        .map((p) => <String, dynamic>{
              ...p,
              'Role': formatEpisodeDirectorRole(l10n, p['Role']?.toString()),
            })
        .toList(growable: false);
    _cachedEpisodeWriters = item.people
        .where((p) => p['Type'] == 'Writer')
        .map((p) => <String, dynamic>{
              ...p,
              'Role': formatEpisodeWriterRole(l10n, p['Role']?.toString()),
            })
        .toList(growable: false);
  }

  List<Map<String, dynamic>> get directors {
    if (_item?.type == 'BoxSet') {
      _ensureBoxSetPeople();
      return _boxSetDirectors;
    }
    final list = _item?.people.where((p) => p['Type'] == 'Director').toList() ?? const [];
    if (_item?.type == 'Episode') {
      _ensureEpisodeCrew();
      return _cachedEpisodeDirectors ?? list;
    }
    return list;
  }

  List<Map<String, dynamic>> get writers {
    if (_item?.type == 'BoxSet') {
      _ensureBoxSetPeople();
      return _boxSetWriters;
    }
    final list = _item?.people.where((p) => p['Type'] == 'Writer').toList() ?? const [];
    if (_item?.type == 'Episode') {
      _ensureEpisodeCrew();
      return _cachedEpisodeWriters ?? list;
    }
    return list;
  }

  List<Map<String, dynamic>> get actors {
    if (_item?.type == 'BoxSet') {
      _ensureBoxSetPeople();
      return _boxSetActors;
    }
    final list = _item?.people ?? const [];
    // Someone who also directs or writes stays, since styles with no crew
    // row would lose them altogether.
    final rawActors = list.where((p) {
      final type = p['Type'] as String?;
      return type == 'Actor' || type == 'GuestStar';
    }).toList();

    if (_item?.type == 'Episode') {
      return mergeEpisodeCast(
        episodeActors: rawActors,
        parentActors: _parentActors,
      );
    }

    if (_item?.type == 'Season' && rawActors.isEmpty) {
      return _parentActors;
    }

    return rawActors;
  }

  List<AggregatedItem> get filmographyMovies =>
      _filmography.where((i) => i.type == 'Movie').toList();

  List<AggregatedItem> get filmographySeries =>
      _filmography.where((i) => i.type == 'Series').toList();

  List<AggregatedItem> get filmographyMusicVideos =>
      _filmography.where((i) => i.type == 'MusicVideo').toList();

  List<AggregatedItem> get filmographyEpisodes =>
      _filmography.where((i) => i.type == 'Episode').toList();

  /// The person's episodes of shows they aren't in the main cast of.
  List<AggregatedItem> get filmographyGuestEpisodes {
    final shows = {for (final show in filmographySeries) show.id};
    return [
      for (final episode in filmographyEpisodes)
        if (!shows.contains(episode.seriesId)) episode,
    ];
  }

  @override
  void notifyListeners() {
    if (_isDisposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _keepPage();
    _pageRequests.close();
    _ownRequests.close();
    _browseTimer?.cancel();
    _isDisposed = true;
    userDataSync.removeListener(_onUserDataChanged);
    _nextUpTimer?.cancel();
    super.dispose();
  }
}

/// One episode of a show held in another library, with its season so playback
/// can carry on from it.
class CrossLibraryCopy {
  final List<AggregatedItem> episodes;
  final int index;

  const CrossLibraryCopy({required this.episodes, required this.index});

  AggregatedItem get episode => episodes[index];
}

/// What a movie or show page last held, so opening it again draws at once.
class _KeptPage {
  final AggregatedItem item;
  final List<AggregatedItem> seasons;
  final bool seasonsLoaded;
  final List<AggregatedItem> episodes;
  final bool episodesLoaded;
  final String? episodesSeasonId;
  final List<AggregatedItem> seriesEpisodes;
  final AggregatedItem? nextUp;
  final AggregatedItem? firstUnplayed;
  final List<CrossLibraryCopy> crossCopies;
  final Map<String, double> ratings;
  final List<AggregatedItem> similar;
  final SimilarSource similarSource;
  final List<AggregatedItem> features;
  final List<TmdbReview> reviews;
  final UpcomingEpisodeInfo? upcomingEpisode;
  final List<Map<String, dynamic>> parentActors;
  final List<ParentCollection> parentCollections;

  const _KeptPage({
    required this.item,
    required this.seasons,
    required this.seasonsLoaded,
    required this.episodes,
    required this.episodesLoaded,
    required this.episodesSeasonId,
    required this.seriesEpisodes,
    required this.nextUp,
    required this.firstUnplayed,
    required this.crossCopies,
    required this.ratings,
    required this.similar,
    required this.similarSource,
    required this.features,
    required this.reviews,
    required this.upcomingEpisode,
    required this.parentActors,
    required this.parentCollections,
  });
}
