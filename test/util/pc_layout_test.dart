import 'package:embx/data/repositories/user_views_repository.dart';
import 'package:embx/auth/repositories/user_repository.dart';
import 'package:embx/data/models/aggregated_library.dart';
import 'package:embx/data/services/phone_defaults.dart';
import 'package:embx/data/services/plugin_sync_service.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/home_section_config.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/navigation/route_lifecycle_observer.dart';
import 'package:embx/ui/screens/home/home_backdrop.dart';
import 'package:embx/ui/screens/setup/embx_setup_screen.dart';
import 'package:embx/ui/widgets/media_card.dart';
import 'package:embx/ui/widgets/navigation_layout.dart';
import 'package:embx/ui/widgets/pc_page_hold.dart';
import 'package:embx/ui/widgets/pc_row_arrows.dart';
import 'package:embx/ui/widgets/pc_scrollbar.dart';
import 'package:embx/ui/widgets/settings/embx_settings_style.dart';
import 'package:embx/util/focus/input_mode_tracker.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:embx/util/tv_ui_scale.dart';
import 'package:embx/util/wheel_scroll_controller.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:playback_core/playback_core.dart';
import 'package:server_core/server_core.dart' hide PackageInfo;
import 'package:shared_preferences/shared_preferences.dart';

class _Client extends Mock implements MediaServerClient {}

class _Views extends Mock implements UserViewsRepository {}

class _Users extends Mock implements UserRepository {}

class _Plugin extends Mock implements PluginSyncService {}

/// What a window on Windows changes, each next to what a TV or a phone shows.
final _windows = TargetPlatformVariant.only(TargetPlatform.windows);
final _android = TargetPlatformVariant.only(TargetPlatform.android);

void _asTv() {
  PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
  PlatformDetection.setTvMode(true);
}

void _asPhone() =>
    PlatformDetection.setInterfaceLayout(InterfaceLayout.phone);

Future<UserPreferences> _prefs([Map<String, Object> saved = const {}]) async {
  SharedPreferences.setMockInitialValues({
    'pref_last_server_id': 'server',
    'pref_last_user_id': 'user',
    'embx_look_server_user': 4,
    ...saved,
  });
  final store = PreferenceStore();
  await store.init();
  final prefs = UserPreferences(store);
  await prefs.migrateHomeRows(['server_user']);
  return prefs;
}

Future<void> _pointAt(WidgetTester tester, Finder target) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(target));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() async {
    PlatformDetection.setTvMode(false);
    PlatformDetection.setInterfaceLayout(InterfaceLayout.automatic);
    await GetIt.instance.reset();
  });

  group('only the TV layout on Windows is a PC', () {
    testWidgets('a TV and a phone are not', (tester) async {
      _asTv();
      expect(PlatformDetection.isPc, isFalse);
      _asPhone();
      expect(PlatformDetection.isPc, isFalse);
    }, variant: _android);

    testWidgets('Windows is', (tester) async {
      _asTv();
      expect(PlatformDetection.isPc, isTrue);
      PlatformDetection.setInterfaceLayout(InterfaceLayout.desktop);
      expect(PlatformDetection.isPc, isFalse);
    }, variant: _windows);
  });

  group('size', () {
    Future<Size> canvas(WidgetTester tester, Size size, {Key? key}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late Size seen;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData.fromView(tester.view),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: TvUiScale(
              child: Builder(
                key: key,
                builder: (context) {
                  seen = MediaQuery.sizeOf(context);
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      );
      return seen;
    }

    testWidgets('every TV keeps the one canvas', (tester) async {
      _asTv();
      for (final panel in const [
        Size(960, 540),
        Size(1280, 720),
        Size(1920, 1080),
        Size(3840, 2160),
      ]) {
        final size = await canvas(tester, panel);
        expect(size.width, closeTo(kTvDesignWidth, 0.01));
        expect(size.height, closeTo(kTvDesignWidth * 9 / 16, 0.01));
      }
      // At the canvas's own width nothing goes around the page.
      await canvas(tester, const Size(kTvDesignWidth, 647));
      expect(find.byType(FittedBox), findsNothing);
    }, variant: _android);

    testWidgets('a window lays out on its own width', (tester) async {
      _asTv();
      expect(await canvas(tester, const Size(1278, 672)), const Size(1278, 672));
      expect(await canvas(tester, const Size(1900, 980)), const Size(1900, 980));
      final small = await canvas(tester, const Size(800, 500));
      expect(small.width, greaterThanOrEqualTo(1000));
      expect(small.height, greaterThanOrEqualTo(640));
      expect((await canvas(tester, const Size(3840, 2100))).width, 1920);
    }, variant: _windows);

    testWidgets('dragging a window keeps what is on the page', (tester) async {
      _asTv();
      final key = GlobalKey();
      await canvas(tester, const Size(1400, 800), key: key);
      final before = key.currentContext;
      await canvas(tester, const Size(kTvDesignWidth, 700), key: key);
      expect(key.currentContext, same(before));
      expect(find.byType(FittedBox), findsOneWidget);
    }, variant: _windows);
  });

  group('the top bar', () {
    Future<void> open(WidgetTester tester, {bool back = false}) async {
      final prefs = await _prefs();
      final client = _Client();
      when(() => client.baseUrl).thenReturn('srv');
      final views = _Views();
      AggregatedLibrary library(String id, String type) => AggregatedLibrary(
        id: id,
        name: id,
        collectionType: type,
        serverId: 'srv',
      );
      when(views.getUserViews).thenAnswer(
        (_) async => [
          library('Films', 'movies'),
          library('Films 4K', 'movies'),
          library('Shows', 'tvshows'),
          library('Shows 4K', 'tvshows'),
          library('Sets', 'boxsets'),
          library('Home videos', 'homevideos'),
          library('Music', 'music'),
        ],
      );
      final users = _Users();
      when(
        () => users.currentUserStream,
      ).thenAnswer((_) => const Stream.empty());
      final plugin = _Plugin();
      when(() => plugin.calendarAvailable).thenReturn(false);
      when(() => plugin.pluginAvailable).thenReturn(false);
      GetIt.instance
        ..registerSingleton<UserPreferences>(prefs)
        ..registerSingleton<MediaServerClient>(client)
        ..registerSingleton<UserViewsRepository>(views)
        ..registerSingleton<UserRepository>(users)
        ..registerSingleton<PluginSyncService>(plugin)
        ..registerSingleton<PlaybackManager>(PlaybackManager());
      await prefs.set(UserPreferences.topNavbarStyle, TopNavbarStyle.tabline);
      tester.view.physicalSize = const Size(1278, 672);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          navigatorObservers: [pageRouteLifecycleObserver],
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: InputModeTracker(
            child: Scaffold(
              body: NavigationLayout(
                showBackButton: back,
                child: Focus(
                  autofocus: true,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    Finder group(String id) => find.byKey(ValueKey('toolbar_libraries_$id'));
    Finder entry(String id) => find.byKey(ValueKey('toolbar_panel_srv:$id'));

    testWidgets('a TV has its groups and no back arrow', (tester) async {
      _asTv();
      await open(tester, back: true);
      expect(group('movies'), findsOneWidget);
      expect(group('shows'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsNothing);
      expect(find.byType(TapRegion), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }, variant: _android);

    testWidgets('Windows has the same groups, with a back arrow', (
      tester,
    ) async {
      _asTv();
      await open(tester, back: true);
      expect(group('movies'), findsOneWidget);
      expect(group('shows'), findsOneWidget);
      expect(find.byKey(const ValueKey('toolbar_libraries')), findsNothing);
      final arrow = find.descendant(
        of: find.byType(EmbxPcBack),
        matching: find.byType(Icon),
      );
      Color? ink() => tester.widget<Icon>(arrow).color;
      final rest = ink();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(600, 500));
      await mouse.moveTo(tester.getCenter(arrow));
      await tester.pump();
      expect(ink(), isNot(rest));
      await tester.pumpWidget(const SizedBox());
    }, variant: _windows);

    testWidgets('a click opens a list, and one on its tab or the page closes '
        'it', (tester) async {
      _asTv();
      await open(tester);
      await tester.tap(group('movies'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(entry('Films'), findsOneWidget);
      expect(entry('Films 4K'), findsOneWidget);

      await tester.tap(group('movies'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(entry('Films'), findsNothing);

      await tester.tap(group('movies'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await tester.tap(group('shows'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(entry('Films'), findsNothing);
      expect(entry('Shows'), findsOneWidget);

      await tester.tapAt(
        const Offset(900, 600),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(entry('Shows'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }, variant: _windows);

    Decoration? outline(WidgetTester tester, Finder inside) => tester
        .widgetList<AnimatedContainer>(
          find.ancestor(
            of: inside,
            matching: find.byType(AnimatedContainer),
          ),
        )
        .map((pill) => pill.foregroundDecoration)
        .nonNulls
        .first;

    testWidgets('lights the search pill from its crown on Windows', (
      tester,
    ) async {
      _asTv();
      await open(tester);
      final search = find.byKey(const ValueKey('toolbar_search'));
      final before = outline(tester, search);
      final left = tester.getTopLeft(search);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(600, 500));
      await mouse.moveTo(left + const Offset(-20, 20));
      await tester.pumpAndSettle();
      expect(outline(tester, search), isNot(before));
      await tester.pumpWidget(const SizedBox());
    }, variant: _windows);
  });

  group('a card under the mouse', () {
    Future<void> pump(WidgetTester tester) async {
      GetIt.instance.registerSingleton<UserPreferences>(await _prefs());
      Widget card(String name, {bool focused = false}) => MediaCard(
        key: ValueKey(name),
        title: name,
        width: 150,
        aspectRatio: 2 / 3,
        externalIsFocused: focused,
        cardFocusExpansion: true,
        focusColor: const Color(0xFFFF0000),
        onTap: () {},
      );
      await tester.pumpWidget(
        MaterialApp(
          home: InputModeTracker(
            child: Scaffold(
              body: Row(children: [card('one', focused: true), card('two')]),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    double scaleOf(WidgetTester tester, String name) => tester
        .widget<AnimatedScale>(
          find.descendant(
            of: find.byKey(ValueKey(name)),
            matching: find.byType(AnimatedScale),
          ),
        )
        .scale;

    testWidgets('grows on a TV, beside the one with focus', (tester) async {
      _asTv();
      await pump(tester);
      expect(scaleOf(tester, 'one'), 1.12);
      expect(scaleOf(tester, 'two'), 1);
      await _pointAt(tester, find.byKey(const ValueKey('two')));
      expect(scaleOf(tester, 'one'), 1.12);
      expect(scaleOf(tester, 'two'), 1.12);
    }, variant: _android);

    testWidgets('keeps its size on Windows and takes the ring', (tester) async {
      _asTv();
      await pump(tester);
      expect(scaleOf(tester, 'one'), 1.12);
      await _pointAt(tester, find.byKey(const ValueKey('two')));
      expect(scaleOf(tester, 'one'), 1);
      expect(scaleOf(tester, 'two'), 1);
    }, variant: _windows);
  });

  testWidgets('rows and pages on a TV and a phone are handed back as they are', (
    tester,
  ) async {
    const child = SizedBox();
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    for (final layout in [_asTv, _asPhone]) {
      layout();
      expect(PcRowArrows.wrap(child, edge: 14, outset: 64), same(child));
      expect(
        PcScrollbar.wrap(context, controller: controller, page: child),
        same(child),
      );
    }
  }, variant: _android);

  testWidgets('a row on Windows pages both ways by its arrows', (tester) async {
    _asTv();
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 400,
            height: 60,
            child: PcRowArrows.wrap(
              ListView(
                controller: controller,
                scrollDirection: Axis.horizontal,
                children: [
                  for (var i = 0; i < 10; i++) const SizedBox(width: 100),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.chevron_left), findsNothing);
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();
    expect(controller.offset, closeTo(320, 0.1));
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(controller.offset, 0);
  }, variant: _windows);

  testWidgets('a cleared row shows nothing past its left arrow', (
    tester,
  ) async {
    _asTv();
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 400,
            height: 60,
            child: PcRowArrows.wrap(
              ListView(
                controller: controller,
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                children: [
                  for (var i = 0; i < 10; i++) const SizedBox(width: 100),
                ],
              ),
              clear: true,
            ),
          ),
        ),
      ),
    );
    Rect kept() => tester
        .widget<ClipRect>(
          find.descendant(
            of: find.byType(ShaderMask),
            matching: find.byType(ClipRect),
          ),
        )
        .clipper!
        .getClip(const Size(400, 60));
    await tester.pump();
    expect(kept().left, lessThan(-100));
    controller.jumpTo(150);
    await tester.pumpAndSettle();
    expect(kept().left, 0);
    expect(kept().right, greaterThan(500));
  }, variant: _windows);

  group('a page under the top bar', () {
    Widget page(ScrollController controller) => Builder(
      builder: (context) => PcScrollbar.wrap(
        context,
        controller: controller,
        fades: true,
        page: ListView(
          controller: controller,
          children: const [SizedBox(height: 3000)],
        ),
      ),
    );

    testWidgets('is left alone on a TV', (tester) async {
      _asTv();
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(MaterialApp(home: page(controller)));
      expect(find.byType(ShaderMask), findsNothing);
    }, variant: _android);

    testWidgets('fades there on Windows', (tester) async {
      _asTv();
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(MaterialApp(home: page(controller)));
      expect(find.byType(ShaderMask), findsOneWidget);
      controller.jumpTo(300);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }, variant: _windows);
  });

  testWidgets('a page with only a back arrow fades under that', (tester) async {
    _asTv();
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => PcScrollbar.wrap(
            context,
            controller: controller,
            top: pcBackRoom,
            fades: true,
            page: ListView(
              controller: controller,
              children: const [SizedBox(height: 3000)],
            ),
          ),
        ),
      ),
    );
    controller.jumpTo(300);
    await tester.pump();
    expect(find.byType(ShaderMask), findsOneWidget);
    expect(
      tester.widget<RawScrollbar>(find.byType(RawScrollbar)).padding,
      const EdgeInsets.only(top: pcBackRoom, bottom: 8),
    );
  }, variant: _windows);

  group('a page scrolled down when something opens over it', () {
    late PcPageHold hold;
    late WheelScrollController scroll;

    // Its button at the top takes the page back up with the focus, as Play
    // does on a title's page.
    Future<void> openAndClose(WidgetTester tester) async {
      hold = PcPageHold();
      scroll = WheelScrollController(stays: () => hold.holding);
      addTearDown(hold.dispose);
      addTearDown(scroll.dispose);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          navigatorObservers: [routeLifecycleObserver],
          home: Builder(
            builder: (context) {
              hold.follow(context);
              return SingleChildScrollView(
                controller: scroll,
                child: SizedBox(
                  height: 3000,
                  child: Focus(
                    autofocus: true,
                    onFocusChange: (focused) {
                      if (!focused) return;
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => scroll.animateTo(
                          0,
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOut,
                        ),
                      );
                    },
                    child: const Text('Play'),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      scroll.jumpTo(400);
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Focus(autofocus: true, child: Text('Trailer')),
        ),
      );
      await tester.pumpAndSettle();
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
    }

    testWidgets('follows the focus on a TV', (tester) async {
      _asTv();
      await openAndClose(tester);
      expect(scroll.offset, 0);
    }, variant: _android);

    testWidgets('stays put on Windows until a key is pressed', (tester) async {
      _asTv();
      await openAndClose(tester);
      expect(scroll.offset, 400);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      expect(hold.holding, isFalse);
    }, variant: _windows);

    testWidgets('or the mouse is', (tester) async {
      _asTv();
      await openAndClose(tester);
      await tester.tapAt(const Offset(300, 300));
      expect(hold.holding, isFalse);
    }, variant: _windows);
  });

  group('the picture behind Home', () {
    Future<void> pump(WidgetTester tester) => tester.pumpWidget(
      const MaterialApp(
        home: HomeBackdrop(
          blurAmount: 0,
          style: UserPreferences.homeBackdropCorner,
        ),
      ),
    );

    testWidgets('is painted over on a TV', (tester) async {
      _asTv();
      await pump(tester);
      expect(find.byType(ShaderMask), findsNothing);
    }, variant: _android);

    testWidgets('fades itself on Windows', (tester) async {
      _asTv();
      await pump(tester);
      expect(find.byType(ShaderMask), findsNWidgets(2));
    }, variant: _windows);
  });

  group('a first install', () {
    void installed({required bool updated}) => PackageInfo.setMockInitialValues(
      appName: 'EmbX',
      packageName: 'embx',
      version: '1.0.1',
      buildNumber: '1',
      buildSignature: '',
      installTime: DateTime(2026, 12, 1),
      updateTime: DateTime(2026, 12, updated ? 2 : 1),
    );

    testWidgets('runs setup on a TV', (tester) async {
      _asTv();
      installed(updated: false);
      final prefs = await _prefs();
      await EmbxSetup.prepare(prefs);
      expect(EmbxSetup.due, isTrue);
      expect(prefs.get(UserPreferences.setupDone), isFalse);
      expect(prefs.get(UserPreferences.defaultHomeFollowed), isTrue);
      await PhoneDefaults.prepareColors(prefs);
      await PhoneDefaults.prepareHome(prefs);
      expect(prefs.containsPreference(UserPreferences.phoneTvColors), isFalse);
      expect(prefs.get(UserPreferences.phoneTvHomeChecked), isFalse);
    }, variant: _android);

    testWidgets('a TV updated from before setup keeps its Home', (
      tester,
    ) async {
      _asTv();
      installed(updated: true);
      final prefs = await _prefs();
      await EmbxSetup.prepare(prefs);
      await PhoneDefaults.prepareColors(prefs);
      await PhoneDefaults.prepareHome(prefs);
      expect(prefs.get(UserPreferences.setupDone), isTrue);
      expect(prefs.get(UserPreferences.defaultHomeFollowed), isFalse);
      expect(prefs.get(UserPreferences.defaultThemeFollowed), isFalse);
    }, variant: _android);

    testWidgets('takes the default Home on Windows whatever its files say', (
      tester,
    ) async {
      _asTv();
      installed(updated: true);
      final prefs = await _prefs();
      await EmbxSetup.prepare(prefs);
      expect(prefs.get(UserPreferences.setupDone), isTrue);
      expect(prefs.get(UserPreferences.defaultHomeFollowed), isTrue);
      expect(prefs.get(UserPreferences.defaultThemeFollowed), isTrue);
    }, variant: _windows);

    testWidgets('a Windows copy set up without it takes it later, once', (
      tester,
    ) async {
      _asTv();
      final prefs = await _prefs({'embx_setup_done': true});
      await EmbxSetup.prepare(prefs);
      expect(prefs.get(UserPreferences.defaultHomeFollowed), isFalse);
      await PhoneDefaults.prepareHome(prefs);
      expect(prefs.get(UserPreferences.defaultHomeFollowed), isTrue);
      prefs.homeEdited();
      await PhoneDefaults.prepareHome(prefs);
      expect(prefs.get(UserPreferences.defaultHomeFollowed), isFalse);
    }, variant: _windows);

    testWidgets('a Windows copy with its own Home keeps it', (tester) async {
      _asTv();
      final prefs = await _prefs({'embx_setup_done': true});
      await prefs.setHomeSectionsConfig(const [
        HomeSectionConfig(type: HomeSectionType.nextUp, order: 0),
      ]);
      await PhoneDefaults.prepareHome(prefs);
      expect(prefs.get(UserPreferences.defaultHomeFollowed), isFalse);
    }, variant: _windows);
  });
}
