import 'package:flutter_test/flutter_test.dart';
import 'package:embx/data/models/calendar_episode.dart';

final _friday = DateTime.utc(2026, 12, 25);

CalendarEpisode _episode({int season = 2, int number = 5}) =>
    CalendarEpisode(season: season, number: number, day: _friday);

CalendarShow _show(String name, {int? airTime, List<int> numbers = const [5]}) =>
    CalendarShow(
      tmdbId: name,
      seriesId: name,
      name: name,
      airTime: airTime,
      episodes: [for (final number in numbers) _episode(number: number)],
    );

void main() {
  test('reads the usual ways a server writes an air time', () {
    expect(CalendarShow.parseAirTime('9:00 PM'), 21 * 60);
    expect(CalendarShow.parseAirTime('9pm'), 21 * 60);
    expect(CalendarShow.parseAirTime('12:30 p.m.'), 12 * 60 + 30);
    expect(CalendarShow.parseAirTime('21:00'), 21 * 60);
    expect(CalendarShow.parseAirTime('20:15:00'), 20 * 60 + 15);
  });

  test('midnight and anything else is no air time', () {
    for (final text in [null, '', '00:00', '12:00 AM', '25:00', '9', 'Night']) {
      expect(CalendarShow.parseAirTime(text), isNull, reason: '$text');
    }
  });

  test('leaves out ended shows and those with no TMDB id', () {
    const raw = {'Id': '1', 'Name': 'Northern Line', 'Status': 'Continuing'};
    expect(CalendarShow.fromServer(raw, '7')?.seriesId, '1');
    expect(CalendarShow.fromServer(raw, null), isNull);
    expect(CalendarShow.fromServer({...raw, 'Status': 'Ended'}, '7'), isNull);
  });

  test('keeps its dates on the device', () {
    final show = _show('Northern Line').withSchedule((
      poster: '/p.jpg',
      episodes: [
        (season: 2, number: 5, name: 'The Quiet Floor', airDate: '2026-12-25'),
        (season: 2, number: 6, name: null, airDate: 'soon'),
      ],
    ), DateTime.utc(2026, 12, 23));
    expect(show.episodes.single.day, _friday);
    expect(CalendarShow.fromJson(show.toJson()).toJson(), show.toJson());
  });

  test('marks the first episode of a show and of a later season', () {
    expect(_episode(season: 1, number: 1).premiere, CalendarPremiere.series);
    expect(_episode(season: 3, number: 1).premiere, CalendarPremiere.season);
    expect(_episode(season: 0, number: 1).premiere, isNull);
    expect(_episode().premiere, isNull);
  });

  test('sorts a day by air time, those without one last', () {
    final days = calendarDays([
      _show('Alpha', numbers: [6, 5]),
      _show('Beta', airTime: 22 * 60),
      _show('Gamma', airTime: 20 * 60),
    ]);
    expect(days[_friday]!.map((card) => card.key), [
      'Gamma|2|5',
      'Beta|2|5',
      'Alpha|2|5',
      'Alpha|2|6',
    ]);
  });
}
