import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/playback/tv/tv_up_next_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _next = AggregatedItem(
  id: 'e2',
  serverId: 'srv',
  rawData: {
    'Id': 'e2',
    'Name': 'The Next One',
    'Type': 'Episode',
    'SeriesName': 'A Show',
    'ParentIndexNumber': 1,
    'IndexNumber': 2,
  },
);

void main() {
  late FocusNode focus;
  late ValueNotifier<UpNextClock> clock;
  late int timeouts;

  setUp(() async {
    await GetIt.instance.reset();
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    final prefs = UserPreferences(store);
    await prefs.set(UserPreferences.autoplayNextEpisode, true);
    GetIt.instance.registerSingleton<UserPreferences>(prefs);
    focus = FocusNode();
    clock = ValueNotifier((left: const Duration(minutes: 10), playing: false));
    timeouts = 0;
  });

  tearDown(() async {
    focus.dispose();
    clock.dispose();
    await GetIt.instance.reset();
  });

  Future<void> show(
    WidgetTester tester, {
    required bool videoEnded,
    bool endedEarly = false,
    bool openedByViewer = false,
  }) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // The test font is far wider than the app's, and the buttons are
        // laid out for that one.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(0.5)),
          child: child!,
        ),
        home: Scaffold(
          body: TvUpNextScreen(
            next: _next,
            videoEnded: videoEnded,
            endedEarly: endedEarly,
            stillWatching: endedEarly,
            openedByViewer: openedByViewer,
            videoInBox: false,
            timeoutMs: 5000,
            primaryFocus: focus,
            onPlayNext: () {},
            onKeepWatching: () {},
            onExit: () {},
            onTimeout: () => timeouts++,
            onVideoBox: (_) {},
            clock: clock,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('a video that ended early says so and waits', (tester) async {
    await show(tester, videoEnded: true, endedEarly: true);
    expect(find.text('THIS VIDEO ENDED EARLY'), findsOneWidget);
    expect(find.text('Play Next Up'), findsOneWidget);
    expect(find.text('Keep Watching'), findsNothing);
    await tester.pump(const Duration(seconds: 30));
    expect(timeouts, 0);
  });

  testWidgets('it waits too when the screen was already open', (tester) async {
    await show(tester, videoEnded: false, openedByViewer: true);
    await show(
      tester,
      videoEnded: true,
      endedEarly: true,
      openedByViewer: true,
    );
    expect(find.text('THIS VIDEO ENDED EARLY'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    expect(timeouts, 0);
  });

  testWidgets('a finished one still counts down to the next', (tester) async {
    await show(tester, videoEnded: true);
    expect(find.text('PLAYING NEXT'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 6));
    expect(timeouts, 1);
  });
}
