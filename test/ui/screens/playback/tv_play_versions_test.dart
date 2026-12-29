import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/ui/screens/playback/tv/tv_play_versions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:server_core/server_core.dart';

class _Client extends Mock implements MediaServerClient {}

Map<String, dynamic> _file(String id, int width, int height) => {
  'Id': id,
  'MediaStreams': [
    {'Type': 'Video', 'Width': width, 'Height': height},
  ],
};

final _uhd = _file('uhd', 3840, 2160);
final _hd = _file('hd', 1920, 1080);
final _small = _file('small', 1280, 720);

/// A server whose lists name one file per item, and whose items name them all.
class _Items implements ItemsApi {
  _Items({this.lists = const {}, this.full = const {}});

  /// Answers by the type asked for, or 'episodes/<series>' for a season.
  final Map<String, List<Map<String, dynamic>>> lists;
  final Map<String, Map<String, dynamic>> full;
  final read = <String>[];

  @override
  Object? noSuchMethod(Invocation call) {
    switch (call.memberName) {
      case #getItem:
        final id = call.positionalArguments.first as String;
        read.add(id);
        final item = full[id];
        return item == null
            ? Future<Map<String, dynamic>>.error('no answer')
            : Future<Map<String, dynamic>>.value(item);
      case #getItems:
        final types = call.namedArguments[#includeItemTypes] as List<String>;
        return _list(lists[types.single]);
      case #getEpisodes:
        return _list(lists['episodes/${call.positionalArguments.first}']);
    }
    return super.noSuchMethod(call);
  }

  Future<Map<String, dynamic>> _list(List<Map<String, dynamic>>? items) =>
      Future.value({'Items': items ?? const <Map<String, dynamic>>[]});
}

AggregatedItem _item(Map<String, dynamic> raw) =>
    AggregatedItem(id: raw['Id'] as String, serverId: 'srv', rawData: raw);

PlayVersionFinder _finder(_Items items) {
  final client = _Client();
  when(() => client.itemsApi).thenReturn(items);
  return PlayVersionFinder(client);
}

void main() {
  group('a film', () {
    Map<String, dynamic> film(String id, List<Map<String, dynamic>> files) => {
      'Id': id,
      'Type': 'Movie',
      'ProviderIds': {'Tmdb': '767'},
      'MediaSources': files,
    };

    test('has every file of its item, not the one the list names', () async {
      final items = _Items(
        lists: {
          'Movie': [
            film('a', [_hd]),
          ],
        },
        full: {
          'a': film('a', [_hd, _uhd, _small]),
        },
      );
      final found = await _finder(items).find(_item(film('a', [_hd])));

      expect(found.versions.map((v) => v.sourceId), ['uhd', 'hd', 'small']);
      expect(found.summary, startsWith('Versions: movie, 3 found'));
      expect(items.read, ['a']);
    });

    test('names a file once, under the item that is playing', () async {
      final both = [_uhd, _hd];
      final items = _Items(
        lists: {
          'Movie': [
            film('b', [_uhd]),
            film('a', [_hd]),
          ],
        },
        full: {'a': film('a', both), 'b': film('b', both)},
      );
      final found = await _finder(items).find(_item(film('a', [_hd])));

      expect(found.versions, hasLength(2));
      expect(found.versions.every((v) => v.item.id == 'a'), isTrue);
      expect(found.versions.any((v) => v.isPlaying('a', 'hd')), isTrue);
    });

    test('keeps the files it came with when an item is not read', () async {
      final items = _Items(
        lists: {
          'Movie': [
            film('a', [_hd]),
            film('b', [_uhd]),
          ],
        },
        full: {
          'a': film('a', [_hd]),
        },
      );
      final found = await _finder(items).find(_item(film('a', [_hd])));

      expect(found.versions.map((v) => v.sourceId), ['uhd', 'hd']);
    });
  });

  test('an episode has every file, and only its own are read', () async {
    Map<String, dynamic> episode(
      String id,
      int number,
      List<Map<String, dynamic>> files,
    ) => {
      'Id': id,
      'Type': 'Episode',
      'SeriesId': 'show',
      'ParentIndexNumber': 1,
      'IndexNumber': number,
      'MediaSources': files,
    };
    final items = _Items(
      lists: {
        'Series': [
          {'Id': 'show'},
        ],
        'Season': [
          {'Id': 'season', 'IndexNumber': 1},
        ],
        'episodes/show': [
          episode('e1', 1, [_hd]),
          episode('e2', 2, [_small]),
        ],
      },
      full: {
        'show': {
          'Id': 'show',
          'ProviderIds': {'Tvdb': '1'},
        },
        'e1': episode('e1', 1, [_hd, _uhd]),
        'e2': episode('e2', 2, [_small]),
      },
    );
    final found = await _finder(items).find(_item(episode('e1', 1, [_hd])));

    expect(found.versions.map((v) => v.sourceId), ['uhd', 'hd']);
    expect(found.versions.first.season.map((e) => e.id), ['e1', 'e2']);
    expect(items.read, ['show', 'e1']);
  });
}
