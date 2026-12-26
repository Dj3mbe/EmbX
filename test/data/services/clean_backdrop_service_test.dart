import 'dart:convert';

import 'package:embx/data/services/clean_backdrop_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const art = (
    backdrop: 'https://image.tmdb.org/t/p/original/a.jpg',
    logo: 'https://image.tmdb.org/t/p/w500/a.png',
    score: 7.5,
  );

  CleanBackdropService unreachable() =>
      CleanBackdropService(lookup: (_, _, _) async => null);

  Future<TmdbArt?> film(CleanBackdropService service) =>
      service.lookup(type: 'movie', tmdbId: '1', apiKey: 'key');

  Future<void> saved() => Future<void>.delayed(
    const Duration(milliseconds: 2100),
  );

  test('a title is asked about once, also after a restart', () async {
    var asked = 0;
    final service = CleanBackdropService(
      lookup: (_, _, _) async {
        asked++;
        return art;
      },
    );
    expect(await Future.wait([film(service), film(service)]), [art, art]);
    expect(await film(service), art);
    expect(asked, 1);
    await saved();

    final later = unreachable();
    await later.load();
    expect(later.answered(type: 'movie', tmdbId: '1'), art);
    expect(await film(later), art);
  });

  test('a title with no picture is asked about again next time', () async {
    const none = (backdrop: null, logo: null, score: null);
    final service = CleanBackdropService(lookup: (_, _, _) async => none);
    expect(await film(service), none);
    expect(service.answered(type: 'movie', tmdbId: '1'), none);
    await saved();
    expect(await film(unreachable()), isNull);
  });

  test('a failed call is tried again', () async {
    var asked = 0;
    final service = CleanBackdropService(
      lookup: (_, _, _) async => asked++ == 0 ? null : art,
    );
    expect(await film(service), isNull);
    expect(await film(service), art);
  });

  test('an answer older than a month is asked for again', () async {
    int daysAgo(int days) => DateTime.now()
        .subtract(Duration(days: days))
        .millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'embx_backdrops': jsonEncode({
        'movie:1': ['old.jpg', null, 5, daysAgo(31)],
        'movie:2': ['recent.jpg', null, 5, daysAgo(29)],
      }),
    });
    final service = unreachable();
    await service.load();
    expect(service.answered(type: 'movie', tmdbId: '1'), isNull);
    expect(
      service.answered(type: 'movie', tmdbId: '2')?.backdrop,
      'recent.jpg',
    );
  });
}
