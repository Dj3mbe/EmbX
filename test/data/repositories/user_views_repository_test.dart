import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:embx/data/repositories/user_views_repository.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockClient extends Mock implements MediaServerClient {}

class _MockUsersApi extends Mock implements UsersApi {}

class _MockViewsApi extends Mock implements UserViewsApi {}

void main() {
  late _MockUsersApi users;
  late _MockViewsApi views;
  late UserViewsRepository repo;

  setUp(() {
    users = _MockUsersApi();
    views = _MockViewsApi();
    final client = _MockClient();
    when(() => client.usersApi).thenReturn(users);
    when(() => client.userViewsApi).thenReturn(views);
    repo = UserViewsRepository(client);
  });

  // Answers on the next event loop turn, so callers that ask together are all
  // waiting on the same request rather than each finding the cache empty.
  Future<T> later<T>(T value) => Future.delayed(Duration.zero, () => value);

  test('rows asking together share one configuration request', () async {
    when(() => users.getUserConfiguration()).thenAnswer(
      (_) => later(const UserConfiguration(myMediaExcludes: ['hidden'])),
    );
    when(() => views.getUserViews(includeHidden: true)).thenAnswer(
      (_) => later({
        'Items': [
          {'Id': 'movies', 'Name': 'Movies'},
          {'Id': 'hidden', 'Name': 'Hidden'},
        ],
      }),
    );

    final results = await Future.wait([
      repo.getUserViews(),
      repo.getUserViews(),
      repo.getUserViews(),
    ]);

    verify(() => users.getUserConfiguration()).called(1);
    verify(() => views.getUserViews(includeHidden: true)).called(1);
    expect(results.every((r) => r.single.id == 'movies'), isTrue);
  });

  test('the raw and parsed views share one request', () async {
    when(
      () => users.getUserConfiguration(),
    ).thenAnswer((_) => later(const UserConfiguration()));
    when(() => views.getUserViews(includeHidden: true)).thenAnswer(
      (_) => later({
        'Items': [
          {'Id': 'movies', 'Name': 'Movies'},
        ],
      }),
    );

    final raw = repo.getVisibleViewsResponse();
    final parsed = repo.getAllViewsIncludingHidden();
    expect((await raw)['Items'], hasLength(1));
    expect((await parsed).single.name, 'Movies');
    verify(() => views.getUserViews(includeHidden: true)).called(1);
  });

  group('the views are kept for the session', () {
    setUpAll(() => registerFallbackValue(const UserConfiguration()));

    setUp(() {
      when(
        () => users.getUserConfiguration(),
      ).thenAnswer((_) => later(const UserConfiguration()));
      when(() => views.getUserViews(includeHidden: true)).thenAnswer(
        (_) => later({
          'Items': [
            {'Id': 'movies', 'Name': 'Movies'},
          ],
        }),
      );
    });

    test('a later screen reads them without a request', () async {
      await repo.getUserViews();
      await repo.getUserViews();

      verify(() => views.getUserViews(includeHidden: true)).called(1);
    });

    test('invalidating reads them again and tells the nav chrome', () async {
      var notified = 0;
      repo.addListener(() => notified++);
      await repo.getUserViews();

      repo.invalidateViews();
      await repo.getUserViews();

      expect(notified, 1);
      verify(() => views.getUserViews(includeHidden: true)).called(2);
    });

    test('saving the configuration reads them again', () async {
      when(() => users.updateUserConfiguration(any())).thenAnswer((_) async {});
      await repo.getUserViews();

      await repo.updateUserConfiguration(
        const UserConfiguration(orderedViews: ['movies']),
      );
      await repo.getUserViews();

      verify(() => views.getUserViews(includeHidden: true)).called(2);
    });
  });

  test(
    'a forced configuration read still collapses while one is in flight',
    () async {
      when(
        () => users.getUserConfiguration(),
      ).thenAnswer((_) => later(const UserConfiguration()));

      await Future.wait([
        repo.getUserConfiguration(),
        repo.getUserConfiguration(),
      ]);
      verify(() => users.getUserConfiguration()).called(1);

      await repo.getUserConfiguration();
      verify(() => users.getUserConfiguration()).called(1);
    },
  );

  group('checking for a library hidden on another TV', () {
    late DateTime now;

    setUpAll(() => registerFallbackValue(const UserConfiguration()));

    setUp(() {
      now = DateTime(2026, 12, 28, 12);
      final client = _MockClient();
      when(() => client.usersApi).thenReturn(users);
      when(() => client.userViewsApi).thenReturn(views);
      repo = UserViewsRepository(client, now: () => now);
      when(
        () => users.getUserConfiguration(),
      ).thenAnswer((_) => later(const UserConfiguration()));
    });

    void hideElsewhere() => when(() => users.getUserConfiguration()).thenAnswer(
      (_) => later(const UserConfiguration(myMediaExcludes: ['hidden'])),
    );

    test('a configuration read moments ago is not read again', () async {
      await repo.getMyMediaExcludes();
      now = now.add(const Duration(seconds: 3));
      await repo.refreshConfiguration();

      verify(() => users.getUserConfiguration()).called(1);
    });

    test('an older one is, and the change is picked up', () async {
      await repo.getMyMediaExcludes();
      hideElsewhere();
      now = now.add(const Duration(seconds: 10));
      await repo.refreshConfiguration();

      expect(await repo.getMyMediaExcludes(), {'hidden'});
    });

    test('so is one from before the clock was set back', () async {
      await repo.getMyMediaExcludes();
      hideElsewhere();
      now = now.subtract(const Duration(hours: 1));
      await repo.refreshConfiguration();

      expect(await repo.getMyMediaExcludes(), {'hidden'});
    });

    test('so is one when a fresh Home was asked for or it was saved', () async {
      when(() => users.updateUserConfiguration(any())).thenAnswer((_) async {});
      await repo.getMyMediaExcludes();
      repo.invalidateViews();
      await repo.refreshConfiguration();
      verify(() => users.getUserConfiguration()).called(2);

      await repo.updateUserConfiguration(const UserConfiguration());
      await repo.refreshConfiguration();
      verify(() => users.getUserConfiguration()).called(1);
    });

    test('the next start reads it from the server', () async {
      await repo.getMyMediaExcludes();
      hideElsewhere();
      final client = _MockClient();
      when(() => client.usersApi).thenReturn(users);
      final nextStart = UserViewsRepository(client, now: () => now);

      expect(await nextStart.getMyMediaExcludes(), {'hidden'});
    });
  });

  group('a library row', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    late List<String> read;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      read = [];
    });

    Map<String, dynamic> library(String id, String name, String type) => {
      'Id': id,
      'Name': name,
      'CollectionType': type,
    };

    void answer(Future<Map<String, dynamic>> Function() views_) => when(
      () => views.getUserViews(includeHidden: true),
    ).thenAnswer((_) => views_());

    Future<String?> row() => repo.readLibrary('tv', (library) async {
      read.add('${library.name} ${library.collectionType}');
      return library.name;
    });

    UserViewsRepository restarted() {
      final client = _MockClient();
      when(() => client.usersApi).thenReturn(users);
      when(() => client.userViewsApi).thenReturn(views);
      return UserViewsRepository(client);
    }

    /// A start that has read the libraries once, then the next one.
    Future<void> startAgain() async {
      answer(() => later({'Items': [library('tv', 'TV Shows', 'tvshows')]}));
      expect(await row(), 'TV Shows');
      await pumpEventQueue();
      read.clear();
      repo = restarted();
    }

    test('waits for the libraries on the first start', () async {
      final libraries = Completer<Map<String, dynamic>>();
      answer(() => libraries.future);
      final loading = row();
      await pumpEventQueue();
      expect(read, isEmpty);

      libraries.complete({'Items': [library('tv', 'TV Shows', 'tvshows')]});
      expect(await loading, 'TV Shows');
    });

    test('is read beside the libraries on the next, and once', () async {
      await startAgain();
      final libraries = Completer<Map<String, dynamic>>();
      answer(() => libraries.future);
      final loading = row();
      await pumpEventQueue();
      expect(read, ['TV Shows tvshows']);

      libraries.complete({'Items': [library('tv', 'TV Shows', 'tvshows')]});
      expect(await loading, 'TV Shows');
      expect(read, hasLength(1));
    });

    test('of a library gone since is dropped', () async {
      await startAgain();
      answer(() => later({'Items': [library('films', 'Movies', 'movies')]}));
      expect(await row(), isNull);
    });

    test('of a library renamed since is read again', () async {
      await startAgain();
      answer(() => later({'Items': [library('tv', 'Series', 'tvshows')]}));
      expect(await row(), 'Series');
      expect(read, ['TV Shows tvshows', 'Series tvshows']);
    });

    test('stands when the libraries can\'t be read', () async {
      await startAgain();
      answer(() async => throw Exception('connection dropped'));
      expect(await row(), 'TV Shows');
    });

    test('fails with the libraries when none are known', () async {
      answer(() async => throw Exception('connection dropped'));
      await expectLater(row(), throwsException);
    });
  });
}
