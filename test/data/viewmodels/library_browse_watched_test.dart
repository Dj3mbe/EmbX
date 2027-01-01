import 'package:embx/data/repositories/mdblist_repository.dart';
import 'package:embx/data/services/user_data_sync.dart';
import 'package:embx/data/viewmodels/library_browse_view_model.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A library of [titles], and what was asked about by id.
class _Items implements ItemsApi {
  _Items(this.titles, {this.episodes = const {}});

  final List<Map<String, dynamic>> titles;

  /// The show each episode belongs to.
  final Map<String, String> episodes;
  final watched = <String>{};
  final asked = <List<String>>[];
  var failing = false;

  Map<String, dynamic> _withUserData(Map<String, dynamic> title) => {
    ...title,
    'UserData': {
      'Played': watched.contains(title['Id']),
      'PlaybackPositionTicks': 0,
    },
  };

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #getItem) {
      return Future.value(<String, dynamic>{'Name': 'Library'});
    }
    if (invocation.memberName != #getItems) {
      return super.noSuchMethod(invocation);
    }
    final ids = invocation.namedArguments[#ids] as List<String>?;
    if (ids == null) {
      final start = invocation.namedArguments[#startIndex] as int? ?? 0;
      return Future.value(<String, dynamic>{
        'TotalRecordCount': titles.length,
        'Items': [for (final title in titles.skip(start)) _withUserData(title)],
      });
    }
    asked.add(ids);
    if (failing) return Future<Map<String, dynamic>>.error(Exception('down'));
    return Future.value(<String, dynamic>{
      'Items': [
        for (final title in titles)
          if (ids.contains(title['Id'])) _withUserData(title),
        for (final MapEntry(key: id, value: show) in episodes.entries)
          if (ids.contains(id))
            _withUserData({'Id': id, 'Type': 'Episode', 'SeriesId': show}),
      ],
    });
  }
}

class _Client implements MediaServerClient {
  _Client(this.itemsApi);

  @override
  final ItemsApi itemsApi;

  @override
  String get baseUrl => 'http://server.test';

  @override
  String? get userId => 'user';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Ratings implements MdbListRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<Map<String, dynamic>> _titles(String type, int count) => [
  for (var i = 0; i < count; i++)
    {'Id': '$type-$i', 'Name': '$type $i', 'Type': type},
];

Future<LibraryBrowseViewModel> _library(_Items items) async {
  SharedPreferences.setMockInitialValues({});
  final store = PreferenceStore();
  await store.init();
  final vm = LibraryBrowseViewModel(
    libraryId: 'library',
    client: _Client(items),
    prefs: UserPreferences(store),
    mdbListRepository: _Ratings(),
  );
  await vm.load();
  expect(vm.items, hasLength(items.titles.length));
  return vm;
}

bool _ticked(LibraryBrowseViewModel vm, String id) =>
    vm.items.firstWhere((item) => item.id == id).isPlayed;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(userDataSync.reset);
  tearDown(userDataSync.reset);

  test('after a film only that film is asked about', () async {
    final items = _Items(_titles('Movie', 250));
    final vm = await _library(items);
    addTearDown(vm.dispose);

    items.watched.add('Movie-3');
    userDataSync.publish('Movie-3', {'PlaybackPositionTicks': 10});
    await vm.syncUserDataIfStale();

    expect(items.asked, [
      ['Movie-3'],
    ]);
    expect(_ticked(vm, 'Movie-3'), isTrue);

    await vm.syncUserDataIfStale();
    expect(items.asked, hasLength(1));
  });

  test('after an episode its show is asked about', () async {
    final items = _Items(
      _titles('Series', 250),
      episodes: const {'episode': 'Series-7'},
    );
    final vm = await _library(items);
    addTearDown(vm.dispose);

    items.watched.addAll(['episode', 'Series-7']);
    userDataSync.publish('episode', {'Played': true});
    await vm.syncUserDataIfStale();

    expect(items.asked, [
      ['episode'],
      ['Series-7'],
    ]);
    expect(_ticked(vm, 'Series-7'), isTrue);
  });

  test('a collection is asked about after any change', () async {
    final items = _Items([..._titles('Movie', 3), ..._titles('BoxSet', 1)]);
    final vm = await _library(items);
    addTearDown(vm.dispose);

    userDataSync.publish('Movie-0', {'Played': true});
    await vm.syncUserDataIfStale();

    expect(items.asked.single, unorderedEquals(['Movie-0', 'BoxSet-0']));
  });

  test('a server that fails is asked again on the next visit', () async {
    final items = _Items(_titles('Movie', 3))..failing = true;
    final vm = await _library(items);
    addTearDown(vm.dispose);

    items.watched.add('Movie-1');
    userDataSync.publish('Movie-1', {'PlaybackPositionTicks': 10});
    await vm.syncUserDataIfStale();
    expect(_ticked(vm, 'Movie-1'), isFalse);

    items.failing = false;
    await vm.syncUserDataIfStale();

    expect(items.asked, [
      ['Movie-1'],
      ['Movie-1'],
    ]);
    expect(_ticked(vm, 'Movie-1'), isTrue);
  });
}
