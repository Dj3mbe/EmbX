import 'package:flutter_test/flutter_test.dart';
import 'package:moonfin/data/models/aggregated_item.dart';
import 'package:moonfin/data/models/episode_gap.dart';
import 'package:moonfin/data/services/clean_backdrop_service.dart';

TmdbEpisode _tmdb(String? airDate) => (
  still: null,
  score: null,
  name: 'Title',
  overview: null,
  airDate: airDate,
);

AggregatedItem _episode(int number) => AggregatedItem(
  id: 'e$number',
  serverId: 's',
  rawData: {
    'Id': 'e$number',
    'Type': 'Episode',
    'IndexNumber': number,
    'ParentIndexNumber': 1,
  },
);

List<String> _keys(List<EpisodeRailEntry> rail) => [
  for (final entry in rail)
    switch (entry) {
      EpisodeEntry(:final episode) => 'E${episode.indexNumber}',
      GapEntry(:final gap) => '${gap.upcoming ? 'U' : 'M'}${gap.number}',
      StackEntry(:final run) => 'S${run.first.number}-${run.last.number}',
      FoldEntry(:final atEnd) => atEnd ? 'F>' : '<F',
    },
];

void main() {
  final today = DateTime.utc(2026, 12, 19);

  test('splits the server\'s missing episodes into upcoming and missing', () {
    final gaps = EpisodeGap.fromTmdb(
      1,
      {
        1: _tmdb('2026-12-18'),
        2: _tmdb('2026-12-18'),
        3: _tmdb('2026-12-25'),
        5: _tmdb(null),
        4: _tmdb('2026-12-19'),
      },
      {1},
      today,
    );
    expect(gaps.map((g) => (g.number, g.kind)), [
      (2, EpisodeGapKind.missing),
      (3, EpisodeGapKind.upcoming),
      (4, EpisodeGapKind.upcoming),
    ]);
    expect(gaps[1].daysFrom(today), 6);
    expect(gaps[2].daysFrom(today), 0);
  });

  test('folds a long missing run and places every card by number', () {
    final tmdb = {
      for (var n = 1; n <= 9; n++)
        n: _tmdb(n <= 6 ? '2026-01-0$n' : '2027-01-0$n'),
    };
    final episodes = [_episode(5)];
    final gaps = EpisodeGap.fromTmdb(1, tmdb, {5}, today);

    expect(_keys(EpisodeRail.build(episodes, gaps, {})), [
      'S1-4',
      'E5',
      'M6',
      'U7',
      'U8',
      'U9',
    ]);
    expect(_keys(EpisodeRail.build(episodes, gaps, {'run|1|1'})), [
      '<F',
      'M1',
      'M2',
      'M3',
      'M4',
      'F>',
      'E5',
      'M6',
      'U7',
      'U8',
      'U9',
    ]);
  });
}
