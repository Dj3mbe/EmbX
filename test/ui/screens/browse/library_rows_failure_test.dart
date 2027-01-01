import 'dart:async';

import 'package:embx/auth/repositories/user_repository.dart';
import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/models/home_row.dart';
import 'package:embx/data/repositories/mdblist_repository.dart';
import 'package:embx/data/repositories/user_views_repository.dart';
import 'package:embx/data/services/background_service.dart';
import 'package:embx/data/services/media_server_client_factory.dart';
import 'package:embx/data/services/plugin_sync_service.dart';
import 'package:embx/data/services/row_data_source.dart';
import 'package:embx/data/services/theme_music_service.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/library_page_layout.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/browse/library_rows_view_model.dart';
import 'package:embx/ui/screens/browse/library_screen.dart';
import 'package:embx/ui/screensaver/screensaver_controller.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:embx/util/tv_ui_scale.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:playback_core/playback_core.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Client extends Mock implements MediaServerClient {}

class _Images extends Mock implements ImageApi {}

class _Factory extends Mock implements MediaServerClientFactory {}

class _Background extends Mock implements BackgroundService {}

class _MdbList extends Mock implements MdbListRepository {}

class _Users extends Mock implements UserRepository {}

class _Views extends Mock implements UserViewsRepository {}

class _Plugin extends Mock implements PluginSyncService {}

class _ThemeMusic extends Mock implements ThemeMusicService {}

class _Screensaver extends Mock implements ScreensaverController {}

/// No folder, so only what's kept in memory outlives a page.
class _NoFolder extends PathProviderPlatform with MockPlatformInterfaceMixin {
  @override
  Future<String?> getApplicationSupportPath() async => null;
}

/// A server that answers its lists with [titles], or not at all.
class _Server extends Fake implements RowDataSource {
  bool answers = true;
  bool chartAnswers = true;
  List<String> titles = const [];

  @override
  final ImageApi imageApi = _Images();

  Future<HomeRow> _row(String id, HomeRowType type) async {
    if (!answers) throw TimeoutException('no answer');
    return HomeRow(
      id: id,
      title: '',
      rowType: type,
      items: [
        for (final title in titles)
          AggregatedItem(id: title, serverId: 'srv', rawData: {'Id': title}),
      ],
    );
  }

  @override
  Future<HomeRow> loadLibraryResume(
    String parentId,
    String serverId, {
    int limit = 20,
  }) => _row('resume_$parentId', HomeRowType.resume);

  @override
  Future<HomeRow> loadLatestMedia(
    String parentId,
    String libraryName,
    String serverId, [
    String? collectionType,
    int limit = 20,
  ]) => _row('latest_$parentId', HomeRowType.latestMedia);

  @override
  Future<HomeRow> loadRecentlyReleased(
    String parentId,
    String libraryName,
    String serverId, [
    String? collectionType,
    int limit = 20,
  ]) => _row('recently_released_$parentId', HomeRowType.recentlyReleased);

  @override
  Future<HomeRow> loadLibraryTopRated(
    String parentId,
    String serverId,
    String collectionType,
  ) async {
    if (!chartAnswers) throw StateError('No top rated chart from TMDB');
    return _row('topRated_$parentId', HomeRowType.latestMedia);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Server server;
  late UserPreferences prefs;
  late MediaServerClient client;
  var library = 0;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PathProviderPlatform.instance = _NoFolder();
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);
    server = _Server();
    client = _Client();
    when(() => client.baseUrl).thenReturn('srv');
    when(() => client.userId).thenReturn('user');
    // The last visit is remembered by library, across tests too.
    library++;
  });

  LibraryRowsViewModel openPage() {
    final page = LibraryRowsViewModel(
      libraryId: 'lib$library',
      collectionType: 'movies',
      dataSource: server,
      prefs: prefs,
      client: client,
    );
    addTearDown(page.dispose);
    return page;
  }

  /// Opens the rows below the first two as well, as scrolling to them does.
  Future<void> scrollThrough(LibraryRowsViewModel page) async {
    while (page.hasDeferredSections) {
      page.loadSectionsNear(page.rows);
      await pumpEventQueue();
    }
  }

  test('a server that answers nothing is an error to try again', () async {
    server.answers = false;
    final page = openPage();
    await page.load();
    await scrollThrough(page);
    expect(page.rows, isEmpty);
    expect(page.error, isA<TimeoutException>());

    server
      ..answers = true
      ..titles = const ['film'];
    final asked = page.retry();
    expect(page.error, isNull);
    await asked;
    await scrollThrough(page);
    expect(page.rows, hasLength(4));
    expect(page.error, isNull);
  });

  test('coming back to a page that failed asks for all of it', () async {
    server.answers = false;
    final page = openPage();
    await page.load();
    await scrollThrough(page);

    server
      ..answers = true
      ..titles = const ['film'];
    await page.refreshWatching();
    await scrollThrough(page);
    expect(page.rows, hasLength(4));
  });

  test('a failed visit leaves the next one its placeholders', () async {
    server.answers = false;
    final first = openPage();
    await first.load();
    await scrollThrough(first);

    // Rows that were saved as empty would have none waiting below the first two.
    final next = openPage();
    await next.load();
    expect(next.hasDeferredSections, isTrue);
  });

  test('an empty library is not an error', () async {
    final page = openPage();
    await page.load();
    await scrollThrough(page);
    expect(page.rows, isEmpty);
    expect(page.error, isNull);
  });

  test('a missing TMDB chart does not blame the server', () async {
    server.chartAnswers = false;
    final page = openPage();
    await page.load();
    await scrollThrough(page);
    expect(page.rows, isEmpty);
    expect(page.error, isNull);
  });

  test('a failed refresh keeps the rows it has and is not an error', () async {
    server.titles = const ['film'];
    final page = openPage();
    await page.load();
    await scrollThrough(page);

    server.answers = false;
    await page.refresh();
    expect(page.rows, hasLength(4));
    expect(page.error, isNull);
  });

  group('the Recommended page', () {
    setUp(() {
      PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
      PlatformDetection.setTvMode(true);
      when(() => client.serverType).thenReturn(ServerType.emby);
      when(() => client.imageApi).thenReturn(_Images());
      final factory = _Factory();
      when(() => factory.clientForServerOrActive(any())).thenReturn(client);
      final backgrounds = _Background();
      when(
        () => backgrounds.backgroundStream,
      ).thenAnswer((_) => const Stream.empty());
      when(() => backgrounds.request).thenReturn(0);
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
      final screensaver = _Screensaver();
      when(() => screensaver.visible).thenReturn(ValueNotifier(false));
      GetIt.instance
        ..registerSingleton<UserPreferences>(prefs)
        ..registerSingleton<MediaServerClient>(client)
        ..registerSingleton<MediaServerClientFactory>(factory)
        ..registerSingleton<RowDataSource>(server)
        ..registerSingleton<BackgroundService>(backgrounds)
        ..registerSingleton<MdbListRepository>(_MdbList())
        ..registerSingleton<UserRepository>(users)
        ..registerSingleton<UserViewsRepository>(views)
        ..registerSingleton<PluginSyncService>(plugin)
        ..registerSingleton<ThemeMusicService>(_ThemeMusic())
        ..registerSingleton<ScreensaverController>(screensaver)
        ..registerSingleton<PlaybackArbiter>(PlaybackArbiter())
        ..registerSingleton<PlaybackManager>(PlaybackManager());
    });

    tearDown(() async {
      PlatformDetection.setTvMode(false);
      PlatformDetection.setInterfaceLayout(InterfaceLayout.automatic);
      await GetIt.instance.reset();
    });

    testWidgets('says the server failed, with a button to ask again', (
      tester,
    ) async {
      server.answers = false;
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = kTvTargetScale;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          // The rows are laid out for the app's font, and the test's is bigger.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(0.5)),
            child: child!,
          ),
          home: LibraryScreen(
            libraryId: 'lib$library',
            collectionType: 'movies',
            view: LibraryPageView.recommended,
          ),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }

      String? focus() => FocusManager.instance.primaryFocus?.debugLabel;
      expect(find.text('No items found'), findsNothing);
      expect(find.text('Unable to connect to server'), findsOneWidget);
      expect(focus(), 'library_retry');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(focus(), 'library_recommended');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(focus(), 'library_retry');

      server.answers = true;
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(find.text('Unable to connect to server'), findsNothing);
      expect(find.text('No items found'), findsOneWidget);
      expect(focus(), 'library_recommended');

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    });
  });
}
