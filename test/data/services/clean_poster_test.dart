import 'dart:async';

import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/services/clean_poster.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

AggregatedItem _film(String id, {String? tmdb, String type = 'Movie'}) =>
    AggregatedItem(
      id: id,
      serverId: 'srv',
      rawData: {
        'Name': id,
        'Type': type,
        'ProviderIds': {'Tmdb': ?tmdb},
      },
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a title is asked about once, for all its copies', () async {
    final asked = <String>[];
    final posters = CleanPoster(
      lookup: (type, id, _) async {
        asked.add('$type:$id');
        return '/clean.jpg';
      },
    );
    expect(posters.pathFor(_film('hd', tmdb: '1'), 'key'), isNull);
    expect(posters.pathFor(_film('4k', tmdb: '1'), 'key'), isNull);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(posters.pathFor(_film('4k', tmdb: '1'), 'key'), '/clean.jpg');
    expect(asked, ['movie:1']);

    // And never again, even after a restart.
    await Future<void>.delayed(const Duration(seconds: 2));
    final later = CleanPoster(lookup: (_, _, _) => throw StateError('asked'));
    await later.load();
    expect(later.pathFor(_film('hd', tmdb: '1'), 'key'), '/clean.jpg');
  });

  test('the server keeps its poster where TMDB cannot help', () {
    final posters = CleanPoster(lookup: (_, _, _) => throw StateError('asked'));
    expect(posters.pathFor(_film('no id'), 'key'), '');
    expect(posters.pathFor(_film('no key', tmdb: '1'), ''), '');
    expect(posters.pathFor(_film('ep', tmdb: '1', type: 'Episode'), 'key'), '');
  });

  test('no more than four at once, and none while TMDB is out of reach',
      () async {
    final gate = Completer<String?>();
    var asked = 0;
    final posters = CleanPoster(
      lookup: (_, _, _) {
        asked++;
        return gate.future;
      },
    );
    for (var i = 0; i < 10; i++) {
      posters.pathFor(_film('f$i', tmdb: '$i'), 'key');
    }
    expect(asked, 4);
    gate.complete(null);
    await Future<void>.delayed(Duration.zero);
    expect(asked, 4);
    expect(posters.pathFor(_film('f9', tmdb: '9'), 'key'), '');
  });
}
