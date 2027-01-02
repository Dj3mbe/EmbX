import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:playback_core/playback_core.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:embx/auth/repositories/user_repository.dart';
import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/models/upcoming_episode_info.dart';
import 'package:embx/data/services/cast/cast_service.dart';
import 'package:embx/data/services/cast/cast_target.dart';
import 'package:embx/data/services/cast/native_airplay_channel.dart';
import 'package:embx/data/services/cast/native_cast_channel.dart';
import 'package:embx/data/services/cast/native_dlna_channel.dart';
import 'package:embx/data/services/media_server_client_factory.dart';
import 'package:embx/data/services/theme_music_service.dart';
import 'package:embx/data/services/upcoming_episode_service.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/platform/pip_service.dart';
import 'package:embx/playback/playback_lifecycle_handler.dart';
import 'package:embx/playback/sleep_timer_controller.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/playback/tv/tv_controls.dart';
import 'package:embx/ui/screens/playback/tv/tv_controls_shelf.dart';
import 'package:embx/ui/screens/playback/tv/tv_player_chrome.dart';
import 'package:embx/ui/screens/playback/tv/tv_player_info_panel.dart';
import 'package:embx/ui/screens/playback/tv/tv_player_menu.dart';
import 'package:embx/ui/screens/playback/video_player_screen.dart';
import 'package:embx/ui/screensaver/screensaver_controller.dart';
import 'package:embx/ui/widgets/playback/tv_skip_pill.dart';
import 'package:embx/util/platform_detection.dart';

class _Manager extends PlaybackManager {
  int pauses = 0;
  int resumes = 0;
  final seeks = <Duration>[];
  final played = <(String, Duration)>[];

  @override
  Future<void> pause() async {
    pauses++;
    state.setPlaying(false);
  }

  @override
  Future<void> resume() async {
    resumes++;
    state.setPlaying(true);
  }

  @override
  Future<void> seekTo(Duration position) async {
    seeks.add(position);
    state.setPosition(position);
  }

  @override
  Future<void> playItems(
    List<dynamic> items, {
    int startIndex = 0,
    Duration startPosition = Duration.zero,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
    String? mediaSourceId,
    bool pinMediaSource = false,
    bool audioSelectionExplicit = false,
    bool subtitleSelectionExplicit = false,
    bool enableDirectPlay = true,
    bool enableDirectStream = true,
    bool enableTranscoding = true,
    bool autoPlay = true,
    bool carryTrackSelections = false,
    bool stopCurrentAsFinished = false,
  }) async {
    queueService.setQueue(items, startIndex: startIndex);
    state.setPosition(startPosition);
    played.add(((items[startIndex] as AggregatedItem).id, startPosition));
  }

  @override
  Future<void> stop({bool userInitiated = true}) async {}
}

class _Items extends Fake implements ItemsApi {
  final asked = <String?>[];

  @override
  Future<List<Map<String, dynamic>>> getMediaSegments(String itemId) async => [
    {
      'Id': 'intro',
      'ItemId': itemId,
      'Type': 'Intro',
      'StartTicks': 12 * 60 * 10000000,
      'EndTicks': 13 * 60 * 10000000,
    },
  ];

  @override
  Future<Map<String, dynamic>> getEpisodes(
    String seriesId, {
    String? seasonId,
    String? fields,
  }) async {
    asked.add(seasonId);
    return {
      'Items': [for (var i = 1; i <= 6; i++) _episode(i).rawData],
    };
  }

  @override
  Future<Map<String, dynamic>> getResumeItems({
    String? parentId,
    List<String>? includeItemTypes,
    String? mediaTypes,
    int? startIndex,
    int? limit,
    String? fields,
    String? enableImageTypes,
    int? imageTypeLimit,
  }) async => {
    'Items': [
      for (final id in ['film', 'other'])
        {
          'Id': id,
          'Type': 'Movie',
          'Name': 'Title $id',
          'BackdropImageTags': ['tag'],
        },
    ],
  };

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<Map<String, dynamic>>.value({'Items': <dynamic>[]});
}

class _Images extends Fake implements ImageApi {
  final chapters = <int>{};

  @override
  String getBackdropImageUrl(
    String itemId, {
    int? maxWidth,
    int? index,
    String? tag,
  }) => '/none/$itemId.jpg';

  @override
  String getChapterImageUrl(
    String itemId, {
    required int index,
    int? maxWidth,
    String? tag,
  }) {
    chapters.add(index);
    return '/none/$index.jpg';
  }
}

class _Client extends Fake implements MediaServerClient {
  @override
  final _Items itemsApi = _Items();
  @override
  final _Images imageApi = _Images();
  @override
  ServerType get serverType => ServerType.emby;
  @override
  TrickplayApi? get trickplayApi => null;
}

class _Factory extends Fake implements MediaServerClientFactory {
  @override
  MediaServerClient? getClientIfExists(String id) => null;
}

class _Cast extends Fake implements CastService {
  @override
  final activeKindNotifier = ValueNotifier<CastTargetKind?>(null);
  @override
  final remoteStateNotifier = ValueNotifier<String?>(null);
  @override
  final remotePositionNotifier = ValueNotifier<int>(0);
  @override
  CastTargetKind? get activeKind => null;
}

class _AirDates extends Fake implements UpcomingEpisodeService {
  Future<UpcomingEpisodeInfo?> answer = Future.value();
  final asked = <({String seriesId, bool builtInKey})>[];

  @override
  Future<UpcomingEpisodeInfo?> resolveUpcomingEpisode({
    required String seriesId,
    required Map<String, String?> providerIds,
    bool builtInKey = false,
  }) {
    asked.add((seriesId: seriesId, builtInKey: builtInKey));
    return answer;
  }
}

/// Episode [number] of season 1, three days from now.
UpcomingEpisodeInfo _airsSoon(int number) {
  final now = DateTime.now();
  return UpcomingEpisodeInfo(
    seasonNumber: 1,
    episodeNumber: number,
    airDate: DateTime(now.year, now.month, now.day + 3),
    title: 'Part $number',
  );
}

class _ThemeMusic extends Fake implements ThemeMusicService {
  @override
  void setExternalAudioActive(bool active) {}
}

class _Screensaver extends Fake implements ScreensaverController {
  @override
  void setPlaybackActive(bool active) {}
}

class _Lifecycle extends Fake implements PlaybackLifecycleHandler {}

AggregatedItem _episode(int number, {bool withStreams = false, int? last}) =>
    AggregatedItem(
      id: 'e$number',
      serverId: 'server',
      rawData: {
        'Id': 'e$number',
        'Type': 'Episode',
        'Name': 'Part $number',
        'SeriesName': 'Harbor Nine',
        'SeriesId': 'show',
        'SeasonId': 's1',
        'ParentIndexNumber': 1,
        'IndexNumber': number,
        'IndexNumberEnd': ?last,
        'RunTimeTicks': 30 * 60 * 10000000,
        if (withStreams) ...{
          'Chapters': [
            for (var i = 0; i < 6; i++)
              {
                'Name': 'Chapter ${i + 1}',
                'StartPositionTicks': i * 5 * 60 * 10000000,
              },
          ],
          'MediaStreams': [
            {'Type': 'Audio', 'Index': 1, 'DisplayTitle': 'English'},
            {'Type': 'Audio', 'Index': 2, 'DisplayTitle': 'French'},
          ],
        },
      },
    );

void main() {
  late _Manager manager;
  late _Client client;
  late UserPreferences prefs;
  late _AirDates airDates;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    manager = _Manager();
    manager.queueService.setQueue([
      _episode(1, withStreams: true),
      for (var i = 2; i <= 6; i++) _episode(i),
    ]);
    manager.state
      ..setPlaying(true)
      ..setDuration(const Duration(minutes: 30))
      ..setPosition(const Duration(minutes: 11));
    client = _Client();
    airDates = _AirDates();
    prefs = UserPreferences(store);
    final get = GetIt.instance;
    get.registerSingleton<PlaybackManager>(manager);
    get.registerSingleton<UserPreferences>(prefs);
    get.registerSingleton<UserRepository>(UserRepository());
    get.registerSingleton<MediaServerClient>(client);
    get.registerSingleton<MediaServerClientFactory>(_Factory());
    get.registerSingleton<UpcomingEpisodeService>(airDates);
    get.registerSingleton<CastService>(_Cast());
    get.registerSingleton<NativeCastChannel>(NativeCastChannel());
    get.registerSingleton<NativeDlnaChannel>(NativeDlnaChannel());
    get.registerSingleton<NativeAirPlayChannel>(NativeAirPlayChannel());
    get.registerSingleton<PipService>(PipService());
    get.registerSingleton<PlaybackLifecycleHandler>(_Lifecycle());
    get.registerSingleton<ThemeMusicService>(_ThemeMusic());
    get.registerSingleton<ScreensaverController>(_Screensaver());
    get.registerSingleton<SleepTimerController>(SleepTimerController(manager));
    PlatformDetection.setTvMode(true);
  });

  tearDown(() async {
    PlatformDetection.setTvMode(false);
    manager.dispose();
    await GetIt.instance.reset();
  });

  /// Opens the player and runs [body]. The player's own slow lookups end
  /// before the test does.
  void playerTest(String name, Future<void> Function(WidgetTester t) body) =>
      testWidgets(name, (tester) async {
        await tester.binding.setSurfaceSize(const Size(1150, 647));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: const [Locale('en')],
            home: const VideoPlayerScreen(),
          ),
        );
        await tester.pump();
        await tester.pump();
        await body(tester);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 20));
      });

  Future<void> press(WidgetTester tester, List<LogicalKeyboardKey> keys) async {
    for (final key in keys) {
      await tester.sendKeyEvent(key);
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// The controls are down, and nothing of them is left.
  Future<void> hide(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(TvControlsFrame), findsNothing);
  }

  String? focusedButton(WidgetTester tester) => tester
      .widgetList<TvControlsButtonView>(find.byType(TvControlsButtonView))
      .where((button) => button.focused)
      .map((button) => button.label)
      .firstOrNull;

  const up = LogicalKeyboardKey.arrowUp;
  const down = LogicalKeyboardKey.arrowDown;
  const left = LogicalKeyboardKey.arrowLeft;
  const right = LogicalKeyboardKey.arrowRight;
  const ok = LogicalKeyboardKey.select;
  const back = LogicalKeyboardKey.escape;

  playerTest('opens on Pause with the named buttons in order', (tester) async {
    expect(focusedButton(tester), 'Pause');
    expect(
      tester
          .widgetList<TvControlsButtonView>(find.byType(TvControlsButtonView))
          .map((button) => button.label),
      ['Pause', 'Audio', 'Playback'],
    );
    double edge(String label) =>
        tester.getTopRight(find.widgetWithText(TvControlsButtonView, label)).dx;
    expect(edge('Pause'), lessThan(300));
    expect(edge('Playback'), closeTo(1150 - TvControlsMetrics.side, 1));
    expect(find.byType(TvControlsShelf), findsNothing);
    expect(find.text('Harbor Nine'), findsOneWidget);
    expect(find.textContaining('Part 1'), findsOneWidget);
  });

  for (final (name, key) in [('Up', up), ('Down', down)]) {
    playerTest('$name over the picture only opens the controls', (
      tester,
    ) async {
      await hide(tester);
      await tester.sendKeyDownEvent(key);
      await tester.sendKeyRepeatEvent(key);
      await tester.sendKeyRepeatEvent(key);
      await tester.sendKeyUpEvent(key);
      await tester.pump();
      expect(focusedButton(tester), 'Pause');
      expect(manager.pauses, 0);
    });
  }

  playerTest('OK over the picture pauses under the controls, however long it is '
      'held, and OK again plays on without them', (tester) async {
    await hide(tester);
    await tester.sendKeyDownEvent(ok);
    await tester.sendKeyRepeatEvent(ok);
    await tester.sendKeyRepeatEvent(ok);
    await tester.sendKeyUpEvent(ok);
    await tester.pump(const Duration(seconds: 1));
    expect((manager.pauses, manager.resumes), (1, 0));
    expect(focusedButton(tester), 'Play');
    await press(tester, [ok]);
    await tester.pump(const Duration(milliseconds: 300));
    expect((manager.pauses, manager.resumes), (1, 1));
    expect(find.byType(TvControlsFrame), findsNothing);
  });

  playerTest('OK on Pause pauses', (tester) async {
    await press(tester, [ok]);
    expect(manager.pauses, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(focusedButton(tester), 'Play');
  });

  playerTest('Right over the picture skips and shows the timeline alone', (
    tester,
  ) async {
    await hide(tester);
    await press(tester, [right]);
    expect(manager.seeks.single, greaterThan(const Duration(minutes: 11)));
    expect(find.byType(TvTimelinePeek), findsOneWidget);
    expect(find.byType(TvControlsFrame), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(TvTimelinePeek), findsNothing);
  });

  playerTest('the rows go down in order and Back leaves them step by step', (
    tester,
  ) async {
    await press(tester, [down]);
    expect(focusedButton(tester), isNull);
    expect(find.text('Next Episodes').hitTestable(), findsOneWidget);
    expect(find.text('Chapters').hitTestable(), findsNothing);
    await press(tester, [down]);
    expect(find.text('Next Episodes').hitTestable(), findsNothing);
    expect(find.text('Chapters').hitTestable(), findsOneWidget);
    expect(
      tester
          .widgetList<TvTextCard>(find.byType(TvTextCard))
          .where((card) => card.focused)
          .single
          .name,
      'Chapter 3',
    );
    await press(tester, [back]);
    expect(focusedButton(tester), 'Pause');
    expect(find.byType(TvControlsShelf), findsNothing);
    await press(tester, [back]);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(TvControlsFrame), findsNothing);
  });

  playerTest('a chapter plays and hides the controls, with a way back', (
    tester,
  ) async {
    await press(tester, [ok]);
    await press(tester, [down, down, right, right, ok]);
    expect(manager.seeks.single, const Duration(minutes: 20));
    expect(manager.resumes, 1);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(TvControlsFrame), findsNothing);
    expect(find.text('Return to 11:00'), findsOneWidget);
    await press(tester, [ok]);
    expect(manager.seeks.last, const Duration(minutes: 11));
    expect(find.text('Return to 11:00'), findsNothing);
  });

  playerTest('OK on the timeline picks a place and OK again jumps there', (
    tester,
  ) async {
    await press(tester, [up, ok]);
    expect(manager.pauses, 1);
    expect(find.textContaining('Press Select to jump here'), findsOneWidget);
    await press(tester, [right, right, right]);
    expect(manager.seeks, isEmpty);
    await press(tester, [ok]);
    expect(manager.seeks, hasLength(1));
    await tester.pump(const Duration(seconds: 3));
    expect(manager.resumes, 1);
    expect(find.textContaining('Press Select to jump here'), findsNothing);
  });

  playerTest('Back cancels the pick and plays on', (tester) async {
    await press(tester, [up, ok, right, right, back]);
    expect(manager.seeks, isEmpty);
    expect(manager.resumes, 1);
    expect(find.byType(TvControlsFrame), findsOneWidget);
  });

  playerTest('presses faster than the screen land where they aimed', (
    tester,
  ) async {
    await tester.pump(const Duration(seconds: 4));
    await press(tester, [down, right, right, ok]);
    expect(manager.played.single.$1, 'e4');
  });

  playerTest('an episode picked by mistake has a way back to the last one', (
    tester,
  ) async {
    await tester.pump(const Duration(seconds: 4));
    await press(tester, [down, ok]);
    expect(manager.played.single.$1, 'e2');
    await press(tester, [ok]);
    expect(find.text('Return to E1'), findsOneWidget);
    await press(tester, [right, ok]);
    expect(manager.played.last, ('e1', const Duration(minutes: 11)));
  });

  playerTest('a skip prompt over open controls takes the remote in the corner', (
    tester,
  ) async {
    manager.state.setPosition(const Duration(minutes: 12, seconds: 1));
    await tester.pump();
    await tester.pump();
    expect(find.byType(TvControlsFrame), findsOneWidget);
    final pill = tester.widget<TvSkipCapsule>(find.byType(TvSkipCapsule));
    expect((pill.label, pill.lit), ('Skip Intro', true));
    expect(focusedButton(tester), isNull);
    await press(tester, [ok]);
    expect(manager.seeks.single, const Duration(minutes: 13));
    expect(focusedButton(tester), 'Pause');
  });

  playerTest('a skip prompt over the picture wins OK', (tester) async {
    await hide(tester);
    manager.state.setPosition(const Duration(minutes: 12, seconds: 1));
    await tester.pump();
    await tester.pump();
    await press(tester, [ok]);
    expect(manager.seeks.single, const Duration(minutes: 13));
    expect(find.byType(TvControlsFrame), findsNothing);
  });

  playerTest('chapter pictures wait for their row, and only the cards on '
      'screen ask for one', (tester) async {
    manager.queueService.setQueue([
      AggregatedItem(
        id: 'film',
        serverId: 'server',
        rawData: {
          'Type': 'Movie',
          'Name': 'Landfall',
          'Chapters': [
            for (var i = 0; i < 30; i++)
              {
                'Name': 'Chapter ${i + 1}',
                'StartPositionTicks': i * 60 * 10000000,
                'ImageTag': 'tag',
              },
          ],
        },
      ),
    ]);
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await press(tester, [ok]);
    expect(find.byType(TvPictureCard), findsNothing);
    expect(client.imageApi.chapters, isEmpty);
    await press(tester, [down]);
    expect(find.byType(TvPictureCard), findsWidgets);
    expect(client.imageApi.chapters, contains(11));
    expect(client.imageApi.chapters.length, lessThan(9));
  });

  playerTest('a film has On Deck after its chapters, without itself', (
    tester,
  ) async {
    manager.queueService.setQueue([
      AggregatedItem(
        id: 'film',
        serverId: 'server',
        rawData: {
          'Type': 'Movie',
          'Name': 'Landfall',
          'Chapters': [
            {'Name': 'Chapter 1', 'StartPositionTicks': 0},
          ],
        },
      ),
    ]);
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await press(tester, [ok]);
    await press(tester, [down]);
    expect(find.text('Chapters').hitTestable(), findsOneWidget);
    await press(tester, [down]);
    expect(find.text('On Deck').hitTestable(), findsOneWidget);
    expect(find.text('Title other'), findsOneWidget);
    expect(find.text('Title film'), findsNothing);
    await press(tester, [down]);
    expect(find.text('Info').hitTestable(), findsOneWidget);
  });

  playerTest('the next row is ready before Down, and both ways slide', (
    tester,
  ) async {
    await tester.pump(const Duration(seconds: 4));
    await tester.sendKeyEvent(down);
    await tester.pump();
    double top() => tester.getTopLeft(find.byType(TvTimelineBar)).dy;
    final rest = top();
    await tester.pump(const Duration(milliseconds: 100));
    final between = top();
    await tester.pump(const Duration(milliseconds: 200));
    expect(between, lessThan(rest));
    expect(between, greaterThan(top()));
    expect(find.byType(TvTextCard), findsNothing);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.byType(TvTextCard), findsWidgets);
    expect(find.byType(TvTextCard).hitTestable(), findsNothing);
  });

  playerTest('the season is asked for once, after the play has started', (
    tester,
  ) async {
    expect(client.itemsApi.asked, isEmpty);
    await tester.pump(const Duration(seconds: 4));
    expect(client.itemsApi.asked, ['s1']);
    await press(tester, [down]);
    expect(find.byType(TvEpisodeCard), findsNWidgets(5));
    await tester.pump(const Duration(seconds: 30));
    expect(client.itemsApi.asked, ['s1']);
  });

  playerTest('a menu opens when its button is reached, and Left closes it '
      'beside Pause', (tester) async {
    await press(tester, [right]);
    expect(find.byType(TvPlayerMenuPanel), findsOneWidget);
    expect(focusedButton(tester), 'Audio');
    final timeline = tester.getTopLeft(find.byType(TvTimelineBar)).dy;
    final menu = find
        .descendant(
          of: find.byType(TvPlayerMenuPanel),
          matching: find.byType(Container),
        )
        .first;
    expect(tester.getBottomRight(menu).dy, lessThan(timeline));
    final edge = tester.getBottomRight(menu);
    await press(tester, [right]);
    expect(focusedButton(tester), 'Playback');
    expect(tester.getBottomRight(menu), edge);
    await press(tester, [left]);
    await press(tester, [left]);
    expect(find.byType(TvPlayerMenuPanel), findsNothing);
    expect(focusedButton(tester), 'Pause');
  });

  playerTest('two quick presses reach the second menu', (tester) async {
    await press(tester, [right, right]);
    expect(focusedButton(tester), 'Playback');
    expect(find.byType(TvPlayerMenuPanel), findsOneWidget);
  });

  playerTest('Back closes a menu and stays on its button', (tester) async {
    await press(tester, [right]);
    await press(tester, [back]);
    expect(find.byType(TvPlayerMenuPanel), findsNothing);
    expect(focusedButton(tester), 'Audio');
    await press(tester, [down]);
    expect(find.byType(TvControlsShelf), findsOneWidget);
  });

  playerTest('Info opens from its row and closes back to it', (tester) async {
    await tester.pump(const Duration(seconds: 4));
    await press(tester, [down, down, down, ok]);
    expect(find.byType(TvPlayerInfoPanel), findsOneWidget);
    await press(tester, [back]);
    expect(find.byType(TvPlayerInfoPanel), findsNothing);
    expect(
      tester.widget<TvInfoCard>(find.byType(TvInfoCard)).focused,
      isTrue,
    );
  });

  playerTest('the switch brings the old controls back', (tester) async {
    await prefs.set(UserPreferences.labNewPlayerControls, false);
    await tester.pump();
    await press(tester, [ok]);
    expect(find.byType(TvControlsFrame), findsNothing);
    expect(find.byType(TvTransportButton), findsWidgets);
  });

  group('at the end of the latest episode', () {
    setUp(
      () => manager.queueService.setQueue([
        _episode(5),
        _episode(6),
      ], startIndex: 1),
    );

    Future<void> playToTheEnd(WidgetTester tester) async {
      // The test font is far wider than the app's.
      tester.platformDispatcher.textScaleFactorTestValue = 0.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      manager.state.setPosition(const Duration(minutes: 29, seconds: 59));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('End of playback'), findsOneWidget);
    }

    final line = find.textContaining('Next episode: In 3 days (');

    playerTest('no date is asked for while there is more to watch', (
      tester,
    ) async {
      final before = airDates.asked.length;
      manager.queueService.setQueue([_episode(5), _episode(6)]);
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(airDates.asked, hasLength(before));
    });

    playerTest('without a date the screen says nothing of one', (tester) async {
      await playToTheEnd(tester);
      expect(airDates.asked, [(seriesId: 'show', builtInKey: true)]);
      expect(find.textContaining('Next episode:'), findsNothing);
    });

    group('known from the start', () {
      setUp(() => airDates.answer = Future.value(_airsSoon(7)));

      playerTest('the screen says when the next one airs', (tester) async {
        await playToTheEnd(tester);
        expect(line, findsOneWidget);
        expect(airDates.asked, hasLength(1));
      });
    });

    group('a later episode than the next', () {
      setUp(() => airDates.answer = Future.value(_airsSoon(8)));

      playerTest('is not called the next one', (tester) async {
        await playToTheEnd(tester);
        expect(find.textContaining('Next episode:'), findsNothing);
      });

      playerTest('is the next one after a double episode', (tester) async {
        manager.queueService.setQueue([_episode(6, last: 7)]);
        await tester.pump();
        await playToTheEnd(tester);
        expect(line, findsOneWidget);
      });
    });

    group('known late', () {
      late Completer<UpcomingEpisodeInfo?> answer;
      setUp(() {
        answer = Completer();
        airDates.answer = answer.future;
      });

      playerTest('the line joins the open screen', (tester) async {
        await playToTheEnd(tester);
        expect(line, findsNothing);
        answer.complete(_airsSoon(7));
        await tester.pump();
        await tester.pump();
        expect(line, findsOneWidget);
      });
    });

    group('on a phone', () {
      setUp(() {
        PlatformDetection.setTvMode(false);
        PlatformDetection.setInterfaceLayout(InterfaceLayout.phone);
        airDates.answer = Future.value(_airsSoon(7));
      });
      tearDown(
        () => PlatformDetection.setInterfaceLayout(InterfaceLayout.automatic),
      );

      playerTest('the card says when the next one airs', (tester) async {
        manager.state.setPosition(const Duration(minutes: 29, seconds: 59));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('S1:E7'), findsOneWidget);
        expect(find.textContaining('In 3 days ('), findsOneWidget);
        expect(find.text('End of playback'), findsNothing);
      });
    });
  });
}
