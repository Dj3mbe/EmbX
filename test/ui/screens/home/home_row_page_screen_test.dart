import 'package:embx/auth/repositories/user_repository.dart';
import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/models/home_row.dart';
import 'package:embx/data/repositories/user_views_repository.dart';
import 'package:embx/data/services/plugin_sync_service.dart';
import 'package:embx/data/services/user_data_sync.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/navigation/destinations.dart';
import 'package:embx/ui/screens/home/home_row_page_screen.dart';
import 'package:embx/ui/screens/home/home_row_source.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:embx/util/tv_ui_scale.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playback_core/playback_core.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Source extends Mock implements HomeRowSource {}

class _Client extends Mock implements MediaServerClient {}

class _Images extends Mock implements ImageApi {}

class _Users extends Mock implements UserRepository {}

class _Views extends Mock implements UserViewsRepository {}

class _Plugin extends Mock implements PluginSyncService {}

void main() {
  final getIt = GetIt.instance;
  const row = HomeRow(
    id: 'tmdb_popular_movies',
    title: 'Popular Movies',
    rowType: HomeRowType.pluginDynamic,
  );
  late _Source source;

  setUpAll(() => registerFallbackValue(row));

  setUp(() async {
    PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
    PlatformDetection.setTvMode(true);
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    source = _Source();
    when(() => source.imageApiForServer(any())).thenReturn(_Images());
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
    final client = _Client();
    when(() => client.baseUrl).thenReturn('srv');
    when(() => client.imageApi).thenReturn(_Images());
    getIt
      ..registerSingleton<UserRepository>(users)
      ..registerSingleton<UserViewsRepository>(views)
      ..registerSingleton<PluginSyncService>(plugin)
      ..registerSingleton<UserPreferences>(UserPreferences(store))
      ..registerSingleton<MediaServerClient>(client)
      ..registerSingleton<PlaybackManager>(PlaybackManager());
  });

  tearDown(() async {
    userDataSync.reset();
    PlatformDetection.setTvMode(false);
    await getIt.reset();
  });

  Future<List<String>> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = kTvTargetScale;
    addTearDown(tester.view.reset);
    final opened = <String>[];
    final router = GoRouter(
      initialLocation: Destinations.rowTitles,
      routes: [
        GoRoute(
          path: Destinations.rowTitles,
          builder: (_, _) => HomeRowPageScreen(row: row, source: source),
        ),
        GoRoute(
          path: Destinations.itemDetail,
          builder: (_, state) {
            opened.add(state.pathParameters['itemId']!);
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
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 300));
    return opened;
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('shows the whole row, and the remote walks it', (tester) async {
    when(() => source.loadFullRow(any())).thenAnswer(
      (_) async => [
        for (var i = 0; i < 38; i++)
          AggregatedItem(
            id: 'film$i',
            serverId: 'srv',
            rawData: {'Name': 'Film $i', 'Type': 'Movie'},
          ),
      ],
    );
    final opened = await open(tester);
    expect(find.textContaining('Popular Movies'), findsOneWidget);

    for (var i = 0; i < 5; i++) {
      await press(tester, LogicalKeyboardKey.arrowDown);
    }
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.arrowUp);
    await press(tester, LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 300));
    expect(opened.lastOrNull, 'film25');
  });

  testWidgets('a server that doesn\'t answer offers Retry', (tester) async {
    when(() => source.loadFullRow(any())).thenThrow(Exception('offline'));
    await open(tester);
    expect(find.text('Retry'), findsOneWidget);
  });
}
