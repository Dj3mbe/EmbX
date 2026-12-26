import 'package:server_core/server_core.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../playback/buffering_quality_watcher.dart';
import '../../../../util/media_source_summary.dart';

/// One copy of the title that is playing. Emby folds the versions held in a
/// single library into one item with several sources, while the 4K and HD
/// libraries hold separate items, so a copy is an item and one of its sources.
class PlayVersion {
  const PlayVersion({
    required this.item,
    required this.source,
    this.season = const [],
  });

  final AggregatedItem item;
  final Map<String, dynamic> source;

  /// The episode's season in the same library, so the episodes queued behind
  /// the playing one can follow a switch. Empty for a movie.
  final List<AggregatedItem> season;

  String? get sourceId => source['Id']?.toString();

  String get headline => versionHeadline(source);

  String get detail => versionDetail(source);

  Map<String, dynamic>? get _video =>
      mediaSourceStreams(source).where((s) => s['Type'] == 'Video').firstOrNull;

  int get _width => _video?['Width'] as int? ?? 0;

  int get _height => _video?['Height'] as int? ?? 0;

  /// The picture's size in pixels, so a 4K file cropped wider than 16:9 still
  /// ranks above an HD one.
  int get _pixels => _width * _height;

  /// Whether this is a 4K copy, which the server can't transcode down.
  bool get isUhd => isUltraHd(width: _width, height: _height);

  /// Whether this is known to be smaller than 4K.
  bool get isHd => _pixels > 0 && !isUhd;

  /// [queue] with [target], the full item of this copy, at [index]. The
  /// episodes behind it follow into this copy's library, where it has them.
  List<dynamic> followedBy(
    List<dynamic> queue,
    int index,
    AggregatedItem target,
  ) => [
    for (final (i, queued) in queue.indexed)
      if (i == index)
        target
      else if (i > index)
        _sameEpisode(queued)
      else
        queued,
  ];

  dynamic _sameEpisode(dynamic queued) {
    if (queued is! AggregatedItem) return queued;
    return season
            .where(
              (e) =>
                  e.parentIndexNumber == queued.parentIndexNumber &&
                  e.indexNumber == queued.indexNumber,
            )
            .firstOrNull ??
        queued;
  }

  /// The resolution and the real picture size, for the Lab line.
  String get label {
    final resolution = headline.split(' · ').first;
    return _pixels == 0 ? resolution : '$resolution ${_width}x$_height';
  }

  bool isPlaying(String itemId, String? playingSourceId) =>
      item.id == itemId && sourceId == playingSourceId;
}

/// Why a title can't be matched to its other copies.
class _NoMatch implements Exception {
  const _NoMatch(this.reason);

  final String reason;

  @override
  String toString() => reason;
}

/// What a lookup found: the copies, and a line saying how it went for the
/// Lab readout, since an empty answer has several causes.
typedef PlayVersionLookup = ({List<PlayVersion> versions, String summary});

/// Finds the copies of the playing title for the Version row. Everything it
/// learns is kept, so the next episode of a season costs no request, and every
/// request is small: ids and sources, never the item itself.
class PlayVersionFinder {
  PlayVersionFinder(this._client);

  final MediaServerClient _client;

  final _movies = <String, List<PlayVersion>>{};
  final _libraries = <String, List<String>>{};
  final _seasons = <String, List<AggregatedItem>>{};

  /// The copies of [current], the one playing included, largest picture first.
  Future<PlayVersionLookup> find(AggregatedItem current) async {
    try {
      final (:copies, :scope, :unmatched) = switch (current.type) {
        'Movie' => (
          copies: await _movieCopies(current),
          scope: 'movie',
          unmatched: const <String>[],
        ),
        'Episode' => await _episodeCopies(current),
        final other => (
          copies: const <PlayVersion>[],
          scope: '$other',
          unmatched: const <String>[],
        ),
      };
      final versions = [...copies]..sort(_largestFirst);
      final labels = [for (final v in versions) v.label];
      return (
        versions: versions,
        summary: 'Versions: $scope, ${versions.length} found'
            '${labels.isEmpty ? '' : ' (${labels.join(', ')})'}'
            '${unmatched.isEmpty ? '' : ', no match in ${unmatched.join(', ')}'}',
      );
    } catch (e) {
      return (
        versions: const <PlayVersion>[],
        summary: 'Versions: lookup failed ($e)',
      );
    }
  }

  static int _largestFirst(PlayVersion a, PlayVersion b) =>
      b._pixels != a._pixels
      ? b._pixels.compareTo(a._pixels)
      : ((b.source['Bitrate'] as num?) ?? 0).compareTo(
          (a.source['Bitrate'] as num?) ?? 0,
        );

  Future<List<PlayVersion>> _movieCopies(AggregatedItem movie) async {
    final keys = _providerKeys(movie.rawData['ProviderIds']);
    if (keys.isEmpty) throw const _NoMatch('no ids to match on');
    final cached = _movies[keys.first];
    if (cached != null) return cached;

    final data = await _client.itemsApi.getItems(
      recursive: true,
      includeItemTypes: const ['Movie'],
      anyProviderIdEquals: keys.join(','),
      limit: 6,
      fields: 'MediaSources',
      enableTotalRecordCount: false,
    );
    final found = [
      for (final raw in (data['Items'] as List?) ?? const [])
        _asItem(raw as Map, movie.serverId),
    ];
    // The match can miss the playing copy, when its library holds other ids,
    // so it always counts: one other copy is then enough for the row.
    final playing = found.any((item) => item.id == movie.id)
        ? null
        : movie.mediaSources.isNotEmpty
        ? movie
        : _asItem(
            await _client.itemsApi.getItem(movie.id, fields: 'MediaSources'),
            movie.serverId,
          );
    final copies = [
      if (playing != null) ..._versionsOf(playing, const []),
      for (final item in found) ..._versionsOf(item, const []),
    ];
    return _movies[keys.first] = copies;
  }

  Future<({List<PlayVersion> copies, String scope, List<String> unmatched})>
  _episodeCopies(
    AggregatedItem episode,
  ) async {
    final seriesId = episode.seriesId;
    final season = episode.parentIndexNumber;
    final number = episode.indexNumber;
    if (seriesId == null || season == null || number == null) {
      throw const _NoMatch('episode lacks series or numbers');
    }

    final libraries = await _librariesOf(seriesId);
    final copies = <PlayVersion>[];
    final unmatched = <String>[];
    for (final library in libraries) {
      final episodes = await _seasonOf(library, season, episode.serverId);
      final matches = episodes.where((e) => e.indexNumber == number);
      if (matches.isEmpty) unmatched.add(library);
      for (final match in matches) {
        copies.addAll(_versionsOf(match, episodes));
      }
    }
    return (
      copies: copies,
      scope: '${libraries.length} '
          '${libraries.length == 1 ? 'library' : 'libraries'}',
      unmatched: unmatched,
    );
  }

  /// The series that hold this show, found as the show page finds them: by
  /// the show's TMDB, IMDb and TVDB ids.
  Future<List<String>> _librariesOf(String seriesId) async {
    final cached = _libraries[seriesId];
    if (cached != null) return cached;

    final series = await _client.itemsApi.getItem(
      seriesId,
      fields: 'ProviderIds',
    );
    final keys = _providerKeys(series['ProviderIds']);
    if (keys.isEmpty) throw const _NoMatch('show has no ids to match on');

    final data = await _client.itemsApi.getItems(
      recursive: true,
      includeItemTypes: const ['Series'],
      anyProviderIdEquals: keys.join(','),
      limit: 6,
      fields: '',
      enableTotalRecordCount: false,
    );
    final ids = {
      seriesId,
      for (final raw in (data['Items'] as List?) ?? const [])
        if ((raw as Map)['Id'] != null) raw['Id'].toString(),
    };
    return _libraries[seriesId] = ids.toList();
  }

  Future<List<AggregatedItem>> _seasonOf(
    String seriesId,
    int season,
    String serverId,
  ) async {
    final key = '$seriesId|$season';
    final cached = _seasons[key];
    if (cached != null) return cached;

    final seasons = await _client.itemsApi.getItems(
      parentId: seriesId,
      includeItemTypes: const ['Season'],
      fields: '',
      enableTotalRecordCount: false,
    );
    final seasonId = ((seasons['Items'] as List?) ?? const [])
        .cast<Map>()
        .where((s) => s['IndexNumber'] == season)
        .map((s) => s['Id']?.toString())
        .firstOrNull;
    if (seasonId == null) return _seasons[key] = const [];

    final data = await _client.itemsApi.getEpisodes(
      seriesId,
      seasonId: seasonId,
      fields: 'MediaSources',
    );
    return _seasons[key] = [
      for (final raw in (data['Items'] as List?) ?? const [])
        _asItem(raw as Map, serverId),
    ];
  }

  static AggregatedItem _asItem(Map raw, String serverId) => AggregatedItem(
    id: raw['Id'].toString(),
    serverId: serverId,
    rawData: raw.cast<String, dynamic>(),
  );

  static List<PlayVersion> _versionsOf(
    AggregatedItem item,
    List<AggregatedItem> season,
  ) => [
    for (final source in item.mediaSources)
      PlayVersion(item: item, source: source, season: season),
  ];

  /// The keys Emby matches on, whatever case the provider names come in.
  static List<String> _providerKeys(Object? ids) {
    if (ids is! Map) return const [];
    return [
      for (final provider in const ['tmdb', 'imdb', 'tvdb'])
        if (ids.entries
            .where((e) => e.key.toString().toLowerCase() == provider)
            .map((e) => e.value?.toString() ?? '')
            .where((v) => v.isNotEmpty)
            .firstOrNull
            case final id?)
          '$provider.${provider == 'imdb' ? id.toLowerCase() : id}',
    ];
  }
}
