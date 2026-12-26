import 'package:dio/dio.dart';

/// One score from MDBList: [source] is RatingIconProvider's key, [value] the
/// score as the source states it (7.8 for IMDb, 94 for Rotten Tomatoes),
/// [percent] the same on a 0-100 scale, for picking a fresh or rotten icon.
typedef TitleRating = ({String source, double value, int percent});

/// The scores MDBList gathers for a title (IMDb, Rotten Tomatoes critics and
/// audience, Metacritic, Letterboxd, Trakt, TMDB, Roger Ebert, MyAnimeList),
/// asked of embx-helper once per title by IMDb id and kept for the session.
/// The Worker caches MDBList's answer at the edge, so a title costs MDBList
/// one request ever, however many TVs ask.
class RatingsService {
  RatingsService._();

  static final instance = RatingsService._();

  static const _helperKey = String.fromEnvironment('EMBX_HELPER_KEY');
  static const _kept = 300;

  /// How long the helper is skipped after it fails, so a helper that is down
  /// costs one timeout a minute rather than one per title.
  static const _rest = Duration(minutes: 1);

  /// The order the row shows them in, then the rest as MDBList sends them.
  static const _order = [
    'imdb',
    'tomatoes',
    'tomatoes_audience',
    'metacritic',
    'letterboxd',
    'tmdb',
    'trakt',
    'rogerebert',
    'myanimelist',
  ];

  final _dio = Dio(
    BaseOptions(
      baseUrl: 'https://embx-helper.dddrumzzz.workers.dev',
      connectTimeout: const Duration(seconds: 2),
      receiveTimeout: const Duration(seconds: 3),
      headers: {'X-EmbX-Key': _helperKey},
    ),
  );
  DateTime _backAt = DateTime(0);
  final _asked = <String, Future<List<TitleRating>?>>{};
  final _answered = <String, List<TitleRating>>{};

  /// Titles the helper had no scores for this session, not asked again.
  final _unrated = <String>{};

  /// What the last lookup did, for the Lab info line.
  String summary = '';

  static String? imdbIdOf(Map raw) {
    final ids = raw['ProviderIds'];
    if (ids is! Map) return null;
    for (final MapEntry(:key, :value) in ids.entries) {
      if (key.toString().toLowerCase() == 'imdb') {
        final id = value?.toString() ?? '';
        return id.startsWith('tt') ? id : null;
      }
    }
    return null;
  }

  /// The scores already fetched this session, so a page that has been seen
  /// draws them on its first frame.
  List<TitleRating>? answered(String imdbId) => _answered[imdbId];

  Future<List<TitleRating>?> lookup(String imdbId) {
    final known = _answered[imdbId];
    if (known != null) return Future.value(known);
    if (_unrated.contains(imdbId)) return Future.value();
    if (_helperKey.isEmpty) {
      summary = 'Ratings: off (no helper key in this build)';
      return Future.value();
    }
    if (_asked.length >= _kept) _asked.remove(_asked.keys.first);
    return _asked[imdbId] ??= _fetch(imdbId).whenComplete(() {
      // A failure is asked again next time; an answer stays in _answered.
      if (!_answered.containsKey(imdbId)) _asked.remove(imdbId);
    });
  }

  Future<List<TitleRating>?> _fetch(String imdbId) async {
    if (DateTime.now().isBefore(_backAt)) return null;
    try {
      final response = await _dio.get<Object?>('/ratings/$imdbId');
      final ratings = _parse(response.data);
      if (ratings.isEmpty) {
        // What the helper sent, to see why nothing in it was a score.
        final body = '${response.data}';
        summary =
            'Ratings: none for $imdbId, got '
            '${body.length > 150 ? body.substring(0, 150) : body}';
        if (_unrated.length >= _kept) _unrated.remove(_unrated.first);
        _unrated.add(imdbId);
        return null;
      }
      summary =
          'Ratings: ${ratings.map((r) => r.source).join(', ')}';
      if (_answered.length >= _kept) _answered.remove(_answered.keys.first);
      return _answered[imdbId] = ratings;
    } on DioException catch (e) {
      summary = 'Ratings: helper ${e.response?.statusCode ?? e.type.name}';
    } catch (_) {
      summary = 'Ratings: helper answer not understood';
    }
    _backAt = DateTime.now().add(_rest);
    return null;
  }

  /// MDBList's scores whatever shape the Worker passes them on in: its
  /// `ratings` list (each entry a source with a native value and a 0-100
  /// score), a bare list, or a map of source to a number or to such an entry.
  static List<TitleRating> _parse(Object? data) {
    final root = data is Map && data['ratings'] != null ? data['ratings'] : data;
    final entries = <(String, Map)>[];
    if (root is List) {
      for (final entry in root) {
        if (entry is Map) entries.add(('${entry['source']}', entry));
      }
    } else if (root is Map) {
      for (final MapEntry(:key, :value) in root.entries) {
        if (value is Map) {
          entries.add(('$key', value));
        } else if (value is num) {
          entries.add(('$key', {'value': value}));
        }
      }
    }
    final found = <String, TitleRating>{};
    for (final (name, entry) in entries) {
      final source = _sourceKey(name);
      final value = _number(entry['value']);
      final score = _number(entry['score']);
      if (source == null || (value == null && score == null)) continue;
      // The row prints these as a percent. TMDB and Metacritic users rate
      // out of 10, and the helper may send only that `value` (7.2 for 72%),
      // so a 0-100 `score` wins and a value of 10 or less is scaled.
      var shown = _shownAsPercent.contains(source)
          ? score ?? value!
          : value ?? score!;
      if (score == null && _outOfTen.contains(source) && shown <= 10) {
        shown *= 10;
      }
      if (shown <= 0) continue;
      found[source] = (
        source: source,
        value: shown,
        percent: (score ?? _percentOf(source, shown)).round().clamp(0, 100),
      );
    }
    return [
      for (final source in _order)
        if (found.remove(source) case final rating?) rating,
      ...found.values,
    ];
  }

  static const _shownAsPercent = {
    'tomatoes',
    'tomatoes_audience',
    'tmdb',
    'metacritic',
    'metacriticuser',
    'trakt',
  };

  static const _outOfTen = {'tmdb', 'metacriticuser'};

  static double? _number(Object? value) =>
      value is num ? value.toDouble() : double.tryParse('$value');

  /// MDBList's names for each source, as RatingIconProvider spells them.
  /// AniList is left out: it has no use on this server's shows and movies.
  static String? _sourceKey(String source) => switch (source.toLowerCase()) {
    'imdb' => 'imdb',
    'tmdb' => 'tmdb',
    'trakt' => 'trakt',
    'letterboxd' => 'letterboxd',
    'tomatoes' || 'rottentomatoes' => 'tomatoes',
    'tomatoesaudience' || 'popcorn' || 'audience' => 'tomatoes_audience',
    'metacritic' => 'metacritic',
    'metacriticuser' => 'metacriticuser',
    'rogerebert' => 'rogerebert',
    'myanimelist' => 'myanimelist',
    _ => null,
  };

  static double _percentOf(String source, double value) => switch (source) {
    'imdb' || 'myanimelist' => value * 10,
    'letterboxd' => value * 20,
    'rogerebert' => value * 25,
    _ => value,
  };
}
