import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:embx/auth/models/user.dart';
import 'package:embx/auth/repositories/user_repository.dart';
import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/repositories/item_mutation_repository.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/widgets/focus/context_action.dart';

class _MockClient extends Mock implements MediaServerClient {}

class _MockMutations extends Mock implements ItemMutationRepository {}

/// An ItemsApi without hides of its own for Home cards.
class _ItemsApi extends Mock implements ItemsApi {}

AggregatedItem _episode({bool started = true}) => AggregatedItem(
  id: 'ep-1',
  serverId: 'server-1',
  rawData: {
    'Id': 'ep-1',
    'Type': 'Episode',
    'Name': 'Pilot',
    'SeriesId': 'series-1',
    'UserData': {
      'PlaybackPositionTicks': started ? 6000000000 : 0,
      'Played': false,
    },
  },
);

AggregatedItem _audiobookChapter() => AggregatedItem(
  id: 'chapter-1',
  serverId: 'server-1',
  rawData: {
    'Id': 'chapter-1',
    'Type': 'Audio',
    'Name': 'Chapter 1',
    'UserData': {'PlaybackPositionTicks': 6000000000, 'Played': false},
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockMutations mutations;
  late UserPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);

    final client = _MockClient();
    when(() => client.serverType).thenReturn(ServerType.emby);
    // The menu asks the item's server whether it hides Home cards itself, and
    // Emby doesn't.
    when(() => client.baseUrl).thenReturn('https://emby.example');
    when(() => client.itemsApi).thenReturn(_ItemsApi());

    final users = UserRepository();
    users.setCurrentUser(
      PrivateUser(
        id: 'u1',
        name: 'Test',
        serverId: 'server-1',
        accessToken: 'token',
        lastUsed: DateTime(2026),
      ),
    );

    mutations = _MockMutations();
    when(
      () => mutations.setPlayed(any(), isPlayed: any(named: 'isPlayed')),
    ).thenAnswer((_) async {});

    GetIt.instance.registerSingleton<MediaServerClient>(client);
    GetIt.instance.registerSingleton<UserRepository>(users);
    GetIt.instance.registerSingleton<UserPreferences>(prefs);
    GetIt.instance.registerSingleton<ItemMutationRepository>(mutations);
  });

  tearDown(() => GetIt.instance.reset());

  Future<List<ItemContextAction>> actionsFor(
    WidgetTester tester,
    AggregatedItem item, {
    bool isContinueWatchingOrNextUp = true,
  }) async {
    late List<ItemContextAction> actions;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            actions = contextActionsFor(
              context,
              item,
              isContinueWatchingOrNextUp: isContinueWatchingOrNextUp,
            );
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    return actions;
  }

  Future<ItemContextAction> action(
    WidgetTester tester,
    String label, {
    AggregatedItem? item,
  }) async => (await actionsFor(
    tester,
    item ?? _episode(),
  )).firstWhere((a) => a.label == label);

  Iterable<String> removals(List<ItemContextAction> actions) =>
      actions.map((a) => a.label).where((label) => label.startsWith('Remove from '));

  testWidgets('a card gets one removal, named after the list it came from', (
    tester,
  ) async {
    expect(removals(await actionsFor(tester, _episode())), [
      'Remove from Continue Watching',
    ]);
    await tester.pumpWidget(const SizedBox());
    expect(removals(await actionsFor(tester, _episode(started: false))), [
      'Remove from Next Up',
    ]);
    await tester.pumpWidget(const SizedBox());
    expect(
      removals(
        await actionsFor(
          tester,
          _episode(),
          isContinueWatchingOrNextUp: false,
        ),
      ),
      isEmpty,
    );
  });

  group('Remove from Continue Watching', () {
    testWidgets('on Emby hides it on the server too and keeps the progress', (
      tester,
    ) async {
      when(() => mutations.hideFromResume('ep-1')).thenAnswer((_) async => true);

      await (await action(tester, 'Remove from Continue Watching')).onSelect();

      verify(() => mutations.hideFromResume('ep-1')).called(1);
      verifyNever(
        () => mutations.setPlayed(any(), isPlayed: any(named: 'isPlayed')),
      );
      expect(prefs.getHiddenContinueWatchingItems().keys, ['series-1']);
    });

    testWidgets('on Emby audio still resets', (tester) async {
      when(() => mutations.hideFromResume(any())).thenAnswer((_) async => true);

      await (await action(
        tester,
        'Remove from Continue Watching',
        item: _audiobookChapter(),
      )).onSelect();

      verifyNever(() => mutations.hideFromResume(any()));
      verify(() => mutations.setPlayed('chapter-1', isPlayed: false)).called(1);
    });

    testWidgets('without server support hides locally and resets as before', (
      tester,
    ) async {
      when(
        () => mutations.hideFromResume('ep-1'),
      ).thenAnswer((_) async => false);

      await (await action(tester, 'Remove from Continue Watching')).onSelect();

      verify(() => mutations.setPlayed('ep-1', isPlayed: false)).called(1);
      expect(prefs.getHiddenContinueWatchingItems().keys, ['series-1']);
    });

    testWidgets('a failed Emby call hides locally but never resets', (
      tester,
    ) async {
      when(
        () => mutations.hideFromResume('ep-1'),
      ).thenThrow(Exception('offline'));

      await (await action(tester, 'Remove from Continue Watching')).onSelect();

      verifyNever(
        () => mutations.setPlayed(any(), isPlayed: any(named: 'isPlayed')),
      );
      expect(prefs.getHiddenContinueWatchingItems().keys, ['series-1']);
    });
  });

  group('Remove from Next Up', () {
    testWidgets('takes the show off both lists and leaves the server alone', (
      tester,
    ) async {
      await (await action(
        tester,
        'Remove from Next Up',
        item: _episode(started: false),
      )).onSelect();

      verifyNever(() => mutations.hideFromResume(any()));
      verifyNever(
        () => mutations.setPlayed(any(), isPlayed: any(named: 'isPlayed')),
      );
      expect(prefs.getHiddenNextUpSeries().keys, ['series-1']);
      expect(prefs.getHiddenContinueWatchingItems().keys, ['series-1']);
    });

    testWidgets('a started card takes its show off Next Up too', (
      tester,
    ) async {
      when(() => mutations.hideFromResume('ep-1')).thenAnswer((_) async => true);

      await (await action(tester, 'Remove from Continue Watching')).onSelect();

      expect(prefs.getHiddenNextUpSeries().keys, ['series-1']);
    });
  });
}
