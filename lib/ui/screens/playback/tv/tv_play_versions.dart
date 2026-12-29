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

/// Finds the copies of the playing title for the Version row. A list answer can
/// name one file of an item that has several, so the items it finds are read in
/// full for their files. A show's libraries and seasons are kept, so the next
/// episode costs only its own copies.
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
    final items = await _withAllFiles([
      movie,
      ...found.where((item) => item.id != movie.id),
    ]);
    return _movies[keys.first] = _eachFileOnce([
      for (final item in items) ..._versionsOf(item, const []),
    ]);
  }

  /// [items] read in full. One that can't be read keeps the files it came with.
  Future<List<AggregatedItem>> _withAllFiles(List<AggregatedItem> items) =>
      Future.wait([
        for (final item in items)
          _client.itemsApi
              .getItem(item.id, fields: 'MediaSources,MediaStreams')
              .then((raw) => _asItem(raw, item.serverId))
              .catchError((Object _) => item),
      ]);

  /// Items the server has grouped can each list the whole group's files. The
  /// first to name a file keeps it, so the playing item goes first.
  static List<PlayVersion> _eachFileOnce(List<PlayVersion> versions) {
    final seen = <String>{};
    return [
      for (final version in versions)
        if (version.sourceId == null || seen.add(version.sourceId!)) version,
    ];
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
    final seasons = <String, List<AggregatedItem>>{};
    final matches = <AggregatedItem>[];
    final unmatched = <String>[];
    for (final library in libraries) {
      final episodes = await _seasonOf(library, season, episode.serverId);
      final here = episodes.where((e) => e.indexNumber == number);
      if (here.isEmpty) unmatched.add(library);
      for (final match in here) {
        seasons[match.id] = episodes;
        matches.add(match);
      }
    }
    final items = await _withAllFiles([
      ...matches.where((match) => match.id == episode.id),
      ...matches.where((match) => match.id != episode.id),
    ]);
    return (
      copies: _eachFileOnce([
        for (final item in items)
          ..._versionsOf(item, seasons[item.id] ?? const []),
      ]),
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
