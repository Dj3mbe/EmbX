import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:embx/auth/repositories/user_repository.dart';
import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/repositories/search_repository.dart';
import 'package:embx/data/repositories/user_views_repository.dart';
import 'package:embx/data/services/plugin_sync_service.dart';
import 'package:embx/data/services/voice_search_controller.dart';
import 'package:embx/data/services/recent_searches_store.dart';
import 'package:embx/data/services/row_data_source.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/navigation/route_lifecycle_observer.dart';
import 'package:embx/ui/screens/search/search_key_grid.dart';
import 'package:embx/ui/screens/search/search_screen.dart';
import 'package:embx/ui/widgets/overlay_sheet.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:embx/util/tv_ui_scale.dart';
import 'package:playback_core/playback_core.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Client extends Mock implements MediaServerClient {}

class _Images extends Mock implements ImageApi {}

class _Rows extends Mock implements RowDataSource {}

class _Search extends Mock implements SearchRepository {}

class _Views extends Mock implements UserViewsRepository {}

class _Users extends Mock implements UserRepository {}

class _Plugin extends Mock implements PluginSyncService {}

List<AggregatedItem> _titles(String prefix, String type) => [
  for (var i = 1; i <= 9; i++)
    AggregatedItem(
      id: '$prefix$i',
      serverId: 'srv',
      rawData: {'Name': '$prefix $i', 'Type': type, 'ProductionYear': 2024},
    ),
];

void main() {
  final getIt = GetIt.instance;
  late _Search search;

  setUp(() async {
    PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
    PlatformDetection.setTvMode(true);
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    final recent = RecentSearchesStore(store);
    await recent.add('harbor');

    final client = _Client();
    when(() => client.baseUrl).thenReturn('srv');
    when(() => client.imageApi).thenReturn(_Images());
    final rows = _Rows();
    when(
      () => rows.loadTrending(any(), shows: false),
    ).thenAnswer((_) async => _titles('Film', 'Movie'));
    when(
      () => rows.loadTrending(any(), shows: true),
    ).thenAnswer((_) async => _titles('Show', 'Series'));
    search = _Search();
    when(
      () => search.searchTitles(any(), limit: any(named: 'limit')),
    ).thenAnswer((_) async => _titles('Star', 'Movie'));
    when(
      () => search.searchGroups(
        any(),
        any(),
        perGroup: any(named: 'perGroup'),
        limit: any(named: 'limit'),
        except: any(named: 'except'),
      ),
    ).thenAnswer((_) async => const []);
    when(
      () => search.searchPeople(any(), limit: any(named: 'limit')),
    ).thenAnswer((_) async => const []);
    final views = _Views();
    when(views.getUserViews).thenAnswer((_) async => const []);
    final users = _Users();
    when(
      () => users.currentUserStream,
    ).thenAnswer((_) => const Stream.empty());
    final plugin = _Plugin();
    when(() => plugin.calendarAvailable).thenReturn(false);
    when(() => plugin.pluginAvailable).thenReturn(false);
    when(() => plugin.smartSearchEnabled).thenReturn(false);

    getIt
      ..registerSingleton<UserPreferences>(UserPreferences(store))
      ..registerSingleton<RecentSearchesStore>(recent)
      ..registerSingleton<MediaServerClient>(client)
      ..registerSingleton<RowDataSource>(rows)
      ..registerSingleton<SearchRepository>(search)
      ..registerSingleton<UserViewsRepository>(views)
      ..registerSingleton<UserRepository>(users)
      ..registerSingleton<PluginSyncService>(plugin)
      ..registerSingleton<PlaybackManager>(PlaybackManager());
  });

  tearDown(() async {
    PlatformDetection.setTvMode(false);
    await getIt.reset();
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = kTvTargetScale;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [pageRouteLifecycleObserver],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const SearchScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> press(WidgetTester tester, List<LogicalKeyboardKey> keys) async {
    for (final key in keys) {
      await tester.sendKeyEvent(key);
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  FocusNode? focus() => FocusManager.instance.primaryFocus;

  testWidgets('results sit beside the keys and every side is in reach', (
    tester,
  ) async {
    await open(tester);
    if (VoiceSearchController.isSupported) {
      expect(focus()?.debugLabel, 'search_mic');
      await press(tester, [LogicalKeyboardKey.arrowDown]);
    }
    expect(focus()?.debugLabel, 'search_keys');
    expect(find.text('Trending movies'), findsOneWidget);
    expect(find.text('Trending shows'), findsOneWidget);
    expect(find.text('harbor'), findsOneWidget);

    final keys = tester.getRect(find.byType(SearchKeyGrid));
    final card = tester.getRect(find.text('Film 1').last);
    expect(card.left, greaterThan(keys.right));
    expect(keys.bottom, lessThan(1080 / kTvTargetScale));

    // Right, off the last column, is the first trending card; Left is back.
    await press(tester, [
      for (var i = 0; i < 6; i++) LogicalKeyboardKey.arrowRight,
    ]);
    expect(focus()?.debugLabel, 'search_all_trendingMovies:0');
    await press(tester, [LogicalKeyboardKey.arrowDown]);
    expect(focus()?.debugLabel, 'search_all_trendingShows:0');
    await press(tester, [LogicalKeyboardKey.arrowLeft]);
    expect(focus()?.debugLabel, 'search_keys');

    // Typing keeps focus on the keys while the results change beside them.
    await press(tester, [LogicalKeyboardKey.select]);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('Trending movies'), findsNothing);
    expect(find.text('Star 1'), findsWidgets);
    expect(find.text('Movies 9'), findsOneWidget);
    expect(focus()?.debugLabel, 'search_keys');
    verify(() => search.searchTitles('f', limit: any(named: 'limit')));

    await press(tester, [LogicalKeyboardKey.arrowRight]);
    expect(focus()?.debugLabel, 'search_tabs');
    await press(tester, [LogicalKeyboardKey.arrowDown]);
    expect(focus()?.debugLabel, 'search_all_Movie:0');

    // Back goes to the keys first, then leaves.
    expect(InlineBackInterceptor.handleBack(), isTrue);
    await tester.pump();
    expect(focus()?.debugLabel, 'search_keys');
    expect(InlineBackInterceptor.handleBack(), isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
  });

  testWidgets('a page over the results stops the search until Back', (
    tester,
  ) async {
    var asked = 0;
    final answers = <Completer<List<AggregatedItem>>>[];
    when(
      () => search.searchGroups(
        any(),
        any(),
        perGroup: any(named: 'perGroup'),
        limit: any(named: 'limit'),
        except: any(named: 'except'),
      ),
    ).thenAnswer((_) {
      asked++;
      answers.add(Completer());
      return answers.last.future;
    });
    await open(tester);
    if (VoiceSearchController.isSupported) {
      await press(tester, [LogicalKeyboardKey.arrowDown]);
    }
    await press(tester, [LogicalKeyboardKey.select]);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('Star 1'), findsWidgets);
    expect(asked, 1);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const SizedBox.expand()),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    answers.single.completeError(Exception('stopped'));
    await tester.pump();

    navigator.pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(asked, 2);
    expect(find.text('Star 1'), findsWidgets);

    answers.last.complete(_titles('Part', 'Episode'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Episodes 9'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
  });
}
