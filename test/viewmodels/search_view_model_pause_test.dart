import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/repositories/search_repository.dart';
import 'package:embx/data/viewmodels/search_view_model.dart';
import 'package:server_core/server_core.dart';

class _Client extends Mock implements MediaServerClient {}

/// Leaves every search open until the test answers it, and keeps the scope
/// each was asked in, which is what stops it on its way to the server.
class _Search extends Fake implements SearchRepository {
  final titles = <Completer<List<AggregatedItem>>>[];
  final rest = <Completer<List<AggregatedItem>>>[];
  final people = <Completer<List<AggregatedItem>>>[];
  final scopes = <RequestScope?>[];

  Future<List<AggregatedItem>> _ask(
    List<Completer<List<AggregatedItem>>> asked,
  ) {
    scopes.add(currentRequestScope);
    asked.add(Completer());
    return asked.last.future;
  }

  @override
  Future<List<AggregatedItem>> searchTitles(
    String query, {
    required int limit,
  }) => _ask(titles);

  @override
  Future<List<AggregatedItem>> searchGroups(
    String query,
    List<List<String>> groups, {
    required int perGroup,
    required int limit,
    List<String> except = const [],
  }) => _ask(rest);

  @override
  Future<List<AggregatedItem>> searchPeople(String query, {int limit = 24}) =>
      _ask(people);
}

AggregatedItem _item(String id, String type) => AggregatedItem(
  id: id,
  serverId: 'srv',
  rawData: {'Id': id, 'Type': type, 'Name': id},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Search search;
  late SearchViewModel vm;

  setUp(() {
    search = _Search();
    vm = SearchViewModel(search, _Client());
  });
  tearDown(() => vm.dispose());

  List<String> shown() => [
    for (final group in vm.results)
      for (final item in group.items) item.id,
  ];

  Future<void> titlesIn() async {
    vm.searchImmediate('sherlock');
    await pumpEventQueue();
    search.titles.last.complete([_item('show', 'Series')]);
    await pumpEventQueue();
  }

  test('opening a title stops the rest and keeps what is on screen', () async {
    await titlesIn();
    expect(search.rest, hasLength(1));

    vm.pause();
    expect(search.scopes.every((scope) => scope!.isClosed), isTrue);
    expect(search.scopes.every((scope) => scope!.stopsRunning), isTrue);
    search.rest.single.completeError(Exception('stopped'));
    search.people.single.completeError(Exception('stopped'));
    await pumpEventQueue();

    expect(vm.state, SearchState.ready);
    expect(shown(), ['show']);
  });

  test('coming back asks only for what was cut off', () async {
    await titlesIn();
    search.people.single.complete([_item('actor', 'Person')]);
    await pumpEventQueue();
    vm.pause();
    search.rest.single.completeError(Exception('stopped'));
    await pumpEventQueue();

    vm.resume();
    await pumpEventQueue();
    expect(search.titles, hasLength(1));
    expect(search.people, hasLength(1));
    expect(search.rest, hasLength(2));
    expect(search.scopes.last!.isClosed, isFalse);
    expect(shown(), ['show', 'actor']);

    search.rest.last.complete([_item('episode', 'Episode')]);
    await pumpEventQueue();
    expect(shown(), ['show', 'episode', 'actor']);
  });

  test('a search with no titles yet starts over on the way back', () async {
    vm.searchImmediate('sherlock');
    await pumpEventQueue();
    vm.pause();
    search.titles.single.completeError(Exception('stopped'));
    await pumpEventQueue();
    expect(vm.state, SearchState.loading);

    vm.resume();
    await pumpEventQueue();
    search.titles.last.complete([_item('show', 'Series')]);
    await pumpEventQueue();
    expect(search.titles, hasLength(2));
    expect(vm.state, SearchState.ready);
    expect(shown(), ['show']);
  });

  test('a search typed just before a page opens runs on the way back', () async {
    vm.searchDebounced('sherlock');
    vm.pause();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(search.titles, isEmpty);

    vm.resume();
    await pumpEventQueue();
    expect(search.titles, hasLength(1));
  });

  test('a finished search is left alone', () async {
    await titlesIn();
    search.rest.single.complete(const []);
    search.people.single.complete(const []);
    await pumpEventQueue();

    vm.pause();
    vm.resume();
    await pumpEventQueue();
    expect(search.scopes, hasLength(3));
    expect(search.scopes.every((scope) => scope!.isClosed), isFalse);
    expect(shown(), ['show']);
  });

  test('other words stop the search for the ones before', () async {
    vm.searchImmediate('sher');
    await pumpEventQueue();
    vm.searchDebounced('sherlock');
    expect(search.scopes.single!.isClosed, isTrue);
    search.titles.single.completeError(Exception('stopped'));
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(vm.state, SearchState.loading);

    expect(search.titles, hasLength(2));
    expect(search.scopes.last!.isClosed, isFalse);
    search.titles.last.complete([_item('show', 'Series')]);
    await pumpEventQueue();
    expect(shown(), ['show']);
  });

  test('a letter typed and taken back shows no error', () async {
    vm.searchImmediate('sher');
    await pumpEventQueue();
    vm.searchDebounced('sherl');
    vm.searchDebounced('sher');
    search.titles.single.completeError(Exception('stopped'));
    await pumpEventQueue();
    expect(vm.state, SearchState.loading);

    await Future<void>.delayed(const Duration(milliseconds: 400));
    search.titles.last.complete([_item('show', 'Series')]);
    await pumpEventQueue();
    expect(search.titles, hasLength(2));
    expect(shown(), ['show']);
  });

  test('a new search after coming back replaces the one cut off', () async {
    await titlesIn();
    vm.pause();
    vm.resume();
    await pumpEventQueue();
    vm.searchImmediate('watson');
    await pumpEventQueue();
    search.titles.last.complete([_item('film', 'Movie')]);
    search.rest[1].complete([_item('old', 'Episode')]);
    await pumpEventQueue();

    expect(shown(), ['film']);
  });
}
