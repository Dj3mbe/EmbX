import 'package:flutter_test/flutter_test.dart';
import 'package:moonfin/data/services/clean_backdrop_service.dart';
import 'package:moonfin/ui/screens/detail/minimalist/widgets/upcoming_episode_card.dart';

TmdbEpisode _episode(String? airDate) =>
    (still: null, score: null, name: 'Title', airDate: airDate);

void main() {
  final today = DateTime.utc(2026, 12, 19);

  test('keeps episodes airing today or later that the server lacks', () {
    final upcoming = UpcomingEpisode.fromTmdb(
      1,
      {
        1: _episode('2026-12-18'),
        2: _episode('2026-12-18'),
        3: _episode('2026-12-25'),
        5: _episode(null),
        4: _episode('2026-12-19'),
        6: _episode('2027-01-08'),
      },
      {1, 6},
      today,
    );
    expect(upcoming.map((e) => e.number), [3, 4]);
    expect(upcoming.first.daysFrom(today), 6);
    expect(upcoming.last.daysFrom(today), 0);
  });
}
