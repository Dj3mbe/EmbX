import 'package:dio/dio.dart';

import '../models/aggregated_item.dart';
import '../models/media_segment.dart';
import 'clean_backdrop_service.dart';

typedef _Span = ({Duration start, Duration? end});

/// Where an episode's recap, intro and credits run according to TheIntroDB,
/// asked through embx-helper, for what Emby has no markers for. Asked once per
/// episode and kept for the session.
class IntroDbService {
  IntroDbService._();

  static final instance = IntroDbService._();

  static const _helperKey = String.fromEnvironment('EMBX_HELPER_KEY');
  static const _kept = 200;

  /// How long the helper is skipped after it fails, so a helper that is down
  /// isn't asked again for every episode.
  static const _rest = Duration(minutes: 1);

  static const _fields = {
    MediaSegmentType.recap: 'recap',
    MediaSegmentType.intro: 'intro',
    MediaSegmentType.outro: 'credits',
  };

  /// The segment types TheIntroDB can fill in.
  static Iterable<MediaSegmentType> get types => _fields.keys;

  final _dio = Dio(
    BaseOptions(
      baseUrl: 'https://embx-helper.dddrumzzz.workers.dev',
      connectTimeout: const Duration(seconds: 3),
      receiveTimeout: const Duration(seconds: 6),
      headers: {'X-EmbX-Key': _helperKey},
    ),
  );
  DateTime _backAt = DateTime(0);
  final _answered = <String, Map<MediaSegmentType, _Span>>{};

  /// What the last lookup did, for the Lab info line.
  String summary = '';

  /// The [wanted] segments TheIntroDB has for [item].
  Future<List<MediaSegment>> lookup(
    AggregatedItem item,
    Set<MediaSegmentType> wanted,
  ) async {
    final season = item.parentIndexNumber;
    final episode = item.indexNumber;
    if (item.type != 'Episode' ||
        season == null ||
        season < 1 ||
        episode == null ||
        episode < 1) {
      summary = 'IntroDB: not a numbered episode';
      return const [];
    }
    if (_helperKey.isEmpty) {
      summary = 'IntroDB: off (no helper key in this build)';
      return const [];
    }
    final show = await CleanBackdropService.instance.refFor(item);
    if (show == null) {
      summary = 'IntroDB: show has no TMDB id';
      return const [];
    }

    final path = '/segments/${show.id}/$season/$episode';
    var spans = _answered[path];
    if (spans == null) {
      if (DateTime.now().isBefore(_backAt)) return const [];
      try {
        final response = await _dio.get<Object?>(path);
        spans = _parse(response.data);
      } on DioException catch (e) {
        summary = 'IntroDB: helper ${e.response?.statusCode ?? e.type.name}';
        _backAt = DateTime.now().add(_rest);
        return const [];
      }
      if (_answered.length >= _kept) _answered.remove(_answered.keys.first);
      _answered[path] = spans;
    }

    final found = [
      for (final MapEntry(key: type, value: span) in spans.entries)
        if (wanted.contains(type)) ?_segment(item, type, span),
    ];
    summary = found.isEmpty
        ? 'IntroDB: nothing to add for S${season}E$episode'
        : 'IntroDB: ${found.map((s) => '${s.type.name} '
              '${s.start.inSeconds}-${s.end.inSeconds}s').join(', ')}';
    return found;
  }

  /// Credits with no end run to the end of the episode. Ones that start in
  /// its first half belong to another cut, and skipping them would end the
  /// episode early.
  static MediaSegment? _segment(
    AggregatedItem item,
    MediaSegmentType type,
    _Span span,
  ) {
    final runtime = item.runtime;
    var end = span.end;
    if (type == MediaSegmentType.outro) {
      if (runtime == null || span.start < runtime ~/ 2) return null;
      if (end == null || end > runtime) end = runtime;
    }
    if (end == null || end <= span.start) return null;
    return MediaSegment(
      id: 'introdb-${type.name}-${item.id}',
      itemId: item.id,
      type: type,
      start: span.start,
      end: end,
    );
  }

  static Map<MediaSegmentType, _Span> _parse(Object? data) {
    final spans = <MediaSegmentType, _Span>{};
    if (data is! Map) return spans;
    for (final MapEntry(key: type, value: field) in _fields.entries) {
      final entry = data[field];
      if (entry is! Map) continue;
      final start = entry['startMs'];
      final end = entry['endMs'];
      if (start is! num) continue;
      spans[type] = (
        start: Duration(milliseconds: start.toInt()),
        end: end is num ? Duration(milliseconds: end.toInt()) : null,
      );
    }
    return spans;
  }
}
