import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:embx/auth/repositories/user_repository.dart';
import 'package:embx/data/repositories/mdblist_repository.dart';
import 'package:embx/data/repositories/user_views_repository.dart';
import 'package:embx/data/services/background_service.dart';
import 'package:embx/data/services/media_server_client_factory.dart';
import 'package:embx/data/services/plugin_sync_service.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/browse/library_bk_panels.dart';
import 'package:embx/ui/screens/browse/library_browse_screen.dart';
import 'package:embx/ui/screens/browse/library_letter_rail.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:embx/util/tv_ui_scale.dart';
import 'package:playback_core/playback_core.dart';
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

/// A library of 40 titles, M's last, that records each list it's asked for.
class _Library implements ItemsApi {
  String type = 'movies';
  bool answers = true;
  final asked = <Map<Symbol, dynamic>>[];

  @override
  Future<Map<String, dynamic>> getItem(
    String itemId, {
    String? mediaSourceId,
    String? fields,
  }) async => {'Name': 'Movies', 'CollectionType': type};

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #getItems) {
      return super.noSuchMethod(invocation);
    }
    asked.add(invocation.namedArguments);
    if (!answers) {
      return Future<Map<String, dynamic>>.error(
        DioException.connectionError(
          requestOptions: RequestOptions(path: '/Items'),
          reason: 'refused',
        ),
      );
    }
    final letter = invocation.namedArguments[#nameStartsWith] as String?;
    final count = switch (letter) {
      null => 40,
      'B' => 3,
      _ => 0,
    };
    return Future<Map<String, dynamic>>.value({
      'TotalRecordCount': count,
      'Items': [
        for (var i = 0; i < count; i++)
          {'Id': '${letter ?? 'x'}$i', 'Name': 'Title $i', 'Type': 'Movie'},
      ],
    });
  }

  String? get letter => asked.last[#nameStartsWith] as String?;
}

void main() {
  final getIt = GetIt.instance;
  late _Library library;
  late UserPreferences prefs;

  setUp(() async {
    PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
    PlatformDetection.setTvMode(true);
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);
    await prefs.set(UserPreferences.libraryPreserveBrowse, true);
    await prefs.set(
      UserPreferences.librarySortBy('lib'),
      LibrarySortBy.name,
    );
    library = _Library();
    final client = _Client();
    when(() => client.baseUrl).thenReturn('srv');
    when(() => client.serverType).thenReturn(ServerType.emby);
    when(() => client.imageApi).thenReturn(_Images());
    when(() => client.itemsApi).thenReturn(library);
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
      ..registerSingleton<UserPreferences>(prefs)
      ..registerSingleton<MediaServerClient>(client)
      ..registerSingleton<MediaServerClientFactory>(factory)
      ..registerSingleton<BackgroundService>(_Background())
      ..registerSingleton<MdbListRepository>(_MdbList())
      ..registerSingleton<UserRepository>(users)
      ..registerSingleton<UserViewsRepository>(views)
      ..registerSingleton<PluginSyncService>(plugin)
      ..registerSingleton<PlaybackManager>(PlaybackManager());
  });

  tearDown(() async {
    PlatformDetection.setTvMode(false);
    await getIt.reset();
  });

  String? focus() => FocusManager.instance.primaryFocus?.debugLabel;

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, [
    int times = 1,
  ]) async {
    for (var i = 0; i < times; i++) {
      await tester.sendKeyEvent(key);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = kTvTargetScale;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LibraryBrowseScreen(libraryId: 'lib'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
  }

  testWidgets('a letter asks the server for its titles alone', (tester) async {
    await open(tester);
    expect(find.byType(LibraryLetterRail), findsOneWidget);
    // One page, not the whole library.
    expect(library.asked, hasLength(1));

    // The page opens on Sort without a press.
    expect(focus(), 'library_bk_first_pill');
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focus(), 'grid_item:0');
    await press(tester, LogicalKeyboardKey.arrowRight, 12);
    expect(focus(), 'library_letter_rail');

    // All, #, A, B.
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(focus(), 'library_letter_rail');
    await press(tester, LogicalKeyboardKey.arrowDown, 3);
    await press(tester, LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 500));
    expect(library.letter, 'B');
    expect(find.text('Title 2'), findsWidgets);
    expect(find.text('Title 3'), findsNothing);
    expect(focus(), 'library_letter_rail');

    // A letter with nothing under it says so, with a way back out.
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 500));
    expect(library.letter, 'C');
    expect(find.text('No titles match the current filters.'), findsOneWidget);
    expect(focus(), 'library_letter_rail');
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(focus(), 'library_empty_clear');
    await press(tester, LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 500));
    expect(library.letter, isNull);
    expect(find.text('Title 3'), findsWidgets);
    await close(tester);
  });

  testWidgets('a library that failed can be asked for again', (tester) async {
    library.answers = false;
    await open(tester);
    expect(find.text('Unable to connect to server'), findsOneWidget);
    expect(focus(), 'library_retry');
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(focus(), 'library_bk_first_pill');
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focus(), 'library_retry');

    // Still nothing, so the button is there to press once more.
    await press(tester, LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 500));
    expect(focus(), 'library_retry');

    library.answers = true;
    await press(tester, LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Title 0'), findsWidgets);
    expect(focus(), 'library_bk_first_pill');
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focus(), 'grid_item:0');
    await close(tester);
  });

  testWidgets('# asks for what sorts before A', (tester) async {
    await open(tester);
    final rail = tester.widget<LibraryLetterRail>(
      find.byType(LibraryLetterRail),
    );
    rail.onSelect('#');
    await tester.pump(const Duration(milliseconds: 500));
    expect(library.asked.last[#nameLessThan], 'A');
    expect(library.letter, isNull);
    await close(tester);
  });

  testWidgets('there are no letters on the collections list', (tester) async {
    library.type = 'boxsets';
    await open(tester);
    expect(find.text('Title 0'), findsWidgets);
    expect(find.byType(LibraryLetterRail), findsNothing);
    await close(tester);
  });

  testWidgets('there are no letters in another order', (tester) async {
    await prefs.set(
      UserPreferences.librarySortBy('lib'),
      LibrarySortBy.dateAdded,
    );
    await open(tester);
    expect(find.text('Title 0'), findsWidgets);
    expect(find.byType(LibraryLetterRail), findsNothing);
    await close(tester);
  });
}
