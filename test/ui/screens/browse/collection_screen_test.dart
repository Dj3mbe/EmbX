import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:embx/auth/repositories/user_repository.dart';
import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/repositories/user_views_repository.dart';
import 'package:embx/data/services/media_server_client_factory.dart';
import 'package:embx/data/services/plugin_sync_service.dart';
import 'package:embx/data/services/user_data_sync.dart';
import 'package:embx/data/viewmodels/collection_view_model.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/navigation/destinations.dart';
import 'package:embx/ui/navigation/route_lifecycle_observer.dart';
import 'package:embx/ui/screens/browse/collection_screen.dart';
import 'package:embx/ui/widgets/settings/embx_settings_style.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:embx/util/tv_ui_scale.dart';
import 'package:playback_core/playback_core.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Client extends Mock implements MediaServerClient {}

class _Items extends Mock implements ItemsApi {}

class _Images extends Mock implements ImageApi {}

class _Users extends Mock implements UserRepository {}

class _Views extends Mock implements UserViewsRepository {}

class _Plugin extends Mock implements PluginSyncService {}

class _Factory extends Mock implements MediaServerClientFactory {}

Map<String, dynamic> _film(
  int n, {
  int? year,
  bool played = false,
  int position = 0,
  String? tmdb,
}) => {
  'Id': 'film$n',
  'Name': 'Film $n',
  'Type': 'Movie',
  'ProductionYear': year ?? 2000 + n,
  'ProviderIds': {'Tmdb': ?tmdb},
  'UserData': {'Played': played, 'PlaybackPositionTicks': position},
};

void main() {
  final getIt = GetIt.instance;
  late _Client client;
  late _Items items;

  void answer(List<Map<String, dynamic>> films) => when(
    () => items.getItems(
      parentId: any(named: 'parentId'),
      ids: any(named: 'ids'),
      includeItemTypes: any(named: 'includeItemTypes'),
      recursive: any(named: 'recursive'),
      limit: any(named: 'limit'),
      fields: any(named: 'fields'),
      enableImageTypes: any(named: 'enableImageTypes'),
      imageTypeLimit: any(named: 'imageTypeLimit'),
      enableTotalRecordCount: any(named: 'enableTotalRecordCount'),
    ),
  ).thenAnswer((_) async => {'Items': films});

  setUp(() async {
    PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
    PlatformDetection.setTvMode(true);
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    client = _Client();
    items = _Items();
    when(() => client.baseUrl).thenReturn('srv');
    when(() => client.imageApi).thenReturn(_Images());
    when(() => client.itemsApi).thenReturn(items);
    when(
      () => items.getItem('set', fields: any(named: 'fields')),
    ).thenAnswer(
      (_) async => {
        'Id': 'set',
        'Name': 'Lantern Keep',
        'Type': 'BoxSet',
        'Overview': 'Four children find a lighthouse.',
      },
    );
    final factory = _Factory();
    when(() => factory.clientForServerOrActive(any())).thenReturn(client);
    final users = _Users();
    when(
      () => users.currentUserStream,
    ).thenAnswer((_) => const Stream.empty());
    final views = _Views();
    when(views.getUserViews).thenAnswer((_) async => const []);
    final plugin = _Plugin();
    when(() => plugin.calendarAvailable).thenReturn(false);
    when(() => plugin.pluginAvailable).thenReturn(false);
    when(() => plugin.smartSearchEnabled).thenReturn(false);
    getIt
      ..registerSingleton<UserRepository>(users)
      ..registerSingleton<UserViewsRepository>(views)
      ..registerSingleton<PluginSyncService>(plugin)
      ..registerSingleton<UserPreferences>(UserPreferences(store))
      ..registerSingleton<MediaServerClient>(client)
      ..registerSingleton<MediaServerClientFactory>(factory)
      ..registerSingleton<PlaybackManager>(PlaybackManager());
  });

  tearDown(() async {
    CollectionViewModel.forgetLarge();
    userDataSync.reset();
    PlatformDetection.setTvMode(false);
    await getIt.reset();
  });

  group('CollectionViewModel', () {
    CollectionViewModel model({AggregatedItem? card}) =>
        CollectionViewModel(collectionId: 'set', client: client, card: card);

    test('puts films oldest first and folds a 4K and HD pair', () async {
      answer([
        _film(3, year: 2011),
        _film(1, year: 2001, tmdb: '1', played: true),
        _film(2, year: 2005),
        _film(4, year: 2001, tmdb: '1', played: true),
      ]);
      final vm = model();
      await vm.load();
      expect(vm.films.map((film) => film.id), ['film1', 'film2', 'film3']);
      expect(vm.years, (first: 2001, last: 2011));
      expect(vm.watchedCount, 1);
      expect(vm.next?.id, 'film2');
      expect(vm.isStarted, isTrue);
      vm.dispose();
    });

    test('plays the first film again once all are watched', () async {
      answer([_film(1, played: true), _film(2, played: true)]);
      final vm = model();
      await vm.load();
      expect(vm.next?.id, 'film1');
      expect(vm.isStarted, isFalse);
      vm.dispose();
    });

    test('leaves more than 30 films to the grid, and remembers', () async {
      answer([for (var i = 1; i <= 31; i++) _film(i)]);
      final vm = model();
      await vm.load();
      expect(vm.state, CollectionPageState.large);
      vm.dispose();

      final again = model();
      await again.load();
      expect(again.state, CollectionPageState.large);
      verify(
        () => items.getItem('set', fields: any(named: 'fields')),
      ).called(1);
      again.dispose();
    });

    test('a card that counts too many goes straight to the grid', () async {
      final vm = model(
        card: const AggregatedItem(
          id: 'set',
          serverId: 'srv',
          rawData: {'Name': 'Top 500', 'ChildCount': 500},
        ),
      );
      await vm.load();
      expect(vm.state, CollectionPageState.large);
      verifyNever(() => items.getItem('set', fields: any(named: 'fields')));
      vm.dispose();
    });

    test('a card with the description saves the request for it', () async {
      answer([_film(1)]);
      final vm = model(
        card: const AggregatedItem(
          id: 'set',
          serverId: 'srv',
          rawData: {
            'Name': 'Lantern Keep',
            'Overview': 'Text',
            'ProviderIds': <String, dynamic>{},
          },
        ),
      );
      await vm.load();
      expect(vm.collection?.overview, 'Text');
      verifyNever(() => items.getItem(any(), fields: any(named: 'fields')));
      vm.dispose();
    });
  });

  group('CollectionScreen', () {
    late GoRouter router;
    final opened = <String>[];

    Future<void> open(
      WidgetTester tester, {
      Size size = const Size(1920, 1080),
      double ratio = kTvTargetScale,
    }) async {
      opened.clear();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = ratio;
      addTearDown(tester.view.reset);
      router = GoRouter(
        initialLocation: Destinations.collection('set'),
        observers: [routeLifecycleObserver],
        routes: [
          GoRoute(
            path: Destinations.collectionBrowse,
            builder: (_, state) =>
                CollectionScreen(collectionId: state.pathParameters['collectionId']!),
          ),
          GoRoute(
            path: Destinations.itemDetail,
            builder: (_, state) {
              opened.add(state.uri.toString());
              return const Scaffold();
            },
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
    }

    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    }

    String? focus() => FocusManager.instance.primaryFocus?.debugLabel;

    testWidgets('opens on Play, and Down and Up move to the films and back', (
      tester,
    ) async {
      answer([
        _film(1, played: true),
        _film(2, position: 600),
        _film(3),
      ]);
      await open(tester);
      expect(find.text('LANTERN KEEP'), findsOneWidget);
      expect(
        find.text('3 films  ·  2001 – 2003  ·  1 of 3 watched'),
        findsOneWidget,
      );
      expect(find.text('Continue · Film 2'), findsOneWidget);
      expect(focus(), 'collection_play');
      expect(tester.takeException(), isNull);

      final heading = tester.getTopLeft(find.text('Films'));
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(focus(), 'LockedFocusRow:collection:set');
      expect(tester.getTopLeft(find.text('Films')), heading);
      expect(
        tester.getBottomLeft(find.text('2001')).dy,
        lessThan(tester.view.physicalSize.height / tester.view.devicePixelRatio),
      );

      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.select);
      expect(opened, ['/item/film2?serverId=srv']);

      router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(focus(), 'LockedFocusRow:collection:set');

      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(focus(), 'collection_play');
      await press(tester, LogicalKeyboardKey.select);
      expect(opened.last, '/item/film2?serverId=srv&autoPlay=true');
      await close(tester);
    });

    testWidgets('a window on Windows has a back arrow and no top bar', (
      tester,
    ) async {
      answer([_film(1), _film(2)]);
      await open(tester, size: const Size(1278, 672), ratio: 1);
      final arrow = find.byType(EmbxPcBack).hitTestable();
      expect(arrow, findsOneWidget);
      expect(
        tester.getTopLeft(find.text('LANTERN KEEP')).dy,
        greaterThan(tester.getBottomLeft(arrow).dy),
      );
      expect(find.text('Home').hitTestable(), findsNothing);
      expect(tester.takeException(), isNull);
      await close(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('a TV has neither', (tester) async {
      answer([_film(1), _film(2)]);
      await open(tester);
      expect(find.byType(EmbxPcBack), findsNothing);
      await close(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('a phone lists the films under Play', (tester) async {
      PlatformDetection.setTvMode(false);
      PlatformDetection.setInterfaceLayout(InterfaceLayout.phone);
      answer([
        {
          ..._film(1),
          'RunTimeTicks': 126 * 600000000,
          'Overview': 'Nine lights guard the pass.',
        },
        {..._film(2), 'RunTimeTicks': 60 * 600000000},
      ]);
      await open(tester, size: const Size(384, 832), ratio: 1);
      expect(find.text('Lantern Keep'), findsOneWidget);
      expect(find.text('3h 6m'), findsOneWidget);
      expect(find.text('Play Film 1'), findsOneWidget);
      expect(find.text('2001 · 2h 6m'), findsOneWidget);
      expect(find.text('Nine lights guard the pass.'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Film 2'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(opened, ['/item/film2?serverId=srv']);
      await close(tester);
    });

    testWidgets('an empty set says so', (tester) async {
      answer(const []);
      await open(tester);
      expect(find.text('No items found'), findsOneWidget);
      await close(tester);
    });
  });
}
