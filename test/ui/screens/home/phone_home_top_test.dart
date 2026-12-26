import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/models/home_row.dart';
import 'package:embx/data/services/background_service.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/home_rows.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/home/home_row_card_image.dart';
import 'package:embx/ui/screens/home/home_row_look.dart';
import 'package:embx/ui/screens/home/phone/phone_home_top.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Backgrounds extends Mock implements BackgroundService {}

AggregatedItem _item(String id, String type, [Map<String, dynamic>? raw]) =>
    AggregatedItem(
      id: id,
      serverId: 's',
      rawData: {'Id': id, 'Name': id, 'Type': type, ...?raw},
    );

HomeRow _row(
  HomeRowType type, {
  List<AggregatedItem> items = const [],
  bool loading = false,
}) => HomeRow(
  id: type.name,
  title: type.name,
  rowType: type,
  items: items,
  isLoading: loading,
);

HomeRowsSettings _look(HomeRowKind kind, {required bool details}) =>
    HomeRowsSettings(allType: kind, allDetails: details);

void main() {
  setUpAll(() => registerFallbackValue(_item('fallback', 'Movie')));
  tearDown(() {
    PlatformDetection.setTvMode(false);
    PlatformDetection.setInterfaceLayout(InterfaceLayout.automatic);
  });

  group('the title on top', () {
    test('is the first of Continue Watching, wherever that row sits', () {
      final found = phoneHomeLead([
        _row(HomeRowType.latestMedia, items: [_item('new', 'Movie')]),
        _row(HomeRowType.resume, items: [_item('half seen', 'Episode')]),
      ]);
      expect(found.lead?.item.id, 'half seen');
      expect(found.lead?.row.rowType, HomeRowType.resume);
    });

    test('waits for Continue Watching rather than change under the viewer', () {
      final found = phoneHomeLead([
        _row(HomeRowType.latestMedia, items: [_item('new', 'Movie')]),
        _row(HomeRowType.resume, loading: true),
      ]);
      expect(found.lead, isNull);
      expect(found.pending, isTrue);
    });

    test('is the first film or show when nothing is being watched', () {
      final found = phoneHomeLead([
        _row(HomeRowType.libraryTiles, items: [_item('lib', 'CollectionFolder')]),
        _row(HomeRowType.latestMedia, items: [_item('new', 'Series')]),
      ]);
      expect(found.lead?.item.id, 'new');
    });

    test('is left out when no row has one', () {
      final found = phoneHomeLead([
        _row(HomeRowType.libraryTiles, items: [_item('lib', 'CollectionFolder')]),
      ]);
      expect(found, (lead: null, pending: false));
    });
  });

  group('who gets it', () {
    test('a phone on the TV\'s look, and nobody with details off', () {
      PlatformDetection.setInterfaceLayout(InterfaceLayout.phone);
      final classic = _look(HomeRowKind.classic, details: true);
      expect(HomeRowLook.phoneTop(classic), isTrue);
      expect(
        HomeRowLook.phoneTop(_look(HomeRowKind.classic, details: false)),
        isFalse,
      );
      expect(
        HomeRowLook.phoneTop(_look(HomeRowKind.modern, details: true)),
        isFalse,
      );
    });

    test('never a TV, which keeps its own band', () {
      PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
      expect(
        HomeRowLook.phoneTop(_look(HomeRowKind.classic, details: true)),
        isFalse,
      );
    });
  });

  test('a phone\'s Continue Watching cards are the TV\'s size', () {
    final row = _row(HomeRowType.resume);
    PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
    final tv = homeRowLandscapeHeight(row, PosterSize.large, 0.8);
    PlatformDetection.setInterfaceLayout(InterfaceLayout.phone);
    expect(homeRowLandscapeHeight(row, PosterSize.large, 1), tv);
  });

  group('on screen', () {
    setUp(() async {
      PlatformDetection.setInterfaceLayout(InterfaceLayout.phone);
      SharedPreferences.setMockInitialValues({});
      final store = PreferenceStore();
      await store.init();
      final backgrounds = _Backgrounds();
      when(() => backgrounds.browsingArtFor(any())).thenAnswer((_) async => null);
      GetIt.instance
        ..registerSingleton<UserPreferences>(UserPreferences(store))
        ..registerSingleton<BackgroundService>(backgrounds);
    });

    tearDown(() => GetIt.instance.reset());

    Future<PhoneHomeLead?> show(
      WidgetTester tester,
      AggregatedItem item, {
      Size size = const Size(392, 850),
      double textScale = 1,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      PhoneHomeLead? tapped;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: Scaffold(
                body: ListView(
                  children: [
                    PhoneHomeTop(
                      lead: (row: _row(HomeRowType.resume), item: item),
                      prefs: GetIt.instance<UserPreferences>(),
                      onTap: (lead) => tapped = lead,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byType(PhoneHeroTitle));
      return tapped;
    }

    final episode = _item('e', 'Episode', {
      'Name': 'Fog Signal',
      'SeriesName': 'Harbour Nine',
      'ParentIndexNumber': 1,
      'IndexNumber': 4,
      'OfficialRating': 'TV-MA',
      'RunTimeTicks': 52 * 60 * 10000000,
      'UserData': {'PlaybackPositionTicks': 22 * 60 * 10000000},
      'Overview': 'A storm warning comes in an hour late. ' * 6,
    });

    testWidgets('names the show, the episode and the time left', (
      tester,
    ) async {
      final tapped = await show(tester, episode);
      expect(find.text('Harbour Nine'), findsOneWidget);
      expect(find.text('TV-MA'), findsOneWidget);
      expect(find.textContaining('Fog Signal · 30m'), findsOneWidget);
      expect(tapped?.item.id, 'e');
      expect(tester.takeException(), isNull);
    });

    testWidgets('gives a half seen film\'s time left the genre\'s room', (
      tester,
    ) async {
      Map<String, dynamic> film(int minutesSeen) => {
        'ProductionYear': 2025,
        'RunTimeTicks': 128 * 60 * 10000000,
        'Genres': ['Adventure'],
        'UserData': {'PlaybackPositionTicks': minutesSeen * 60 * 10000000},
      };
      await show(tester, _item('m', 'Movie', film(39)));
      expect(find.textContaining('1h 29m'), findsOneWidget);
      expect(find.textContaining('Adventure'), findsNothing);
      await show(tester, _item('n', 'Movie', film(0)));
      expect(find.textContaining('Adventure'), findsOneWidget);
    });

    testWidgets('fits a long title, a tablet on its side and large text', (
      tester,
    ) async {
      final long = _item('m', 'Movie', {
        'Name': 'The Extraordinary and Mostly True Voyage of the Last Lantern',
        'Overview': 'A storm warning comes in an hour late. ' * 6,
        'ProductionYear': 2024,
      });
      for (final (size, scale) in [
        (const Size(360, 640), 1.0),
        (const Size(392, 850), 1.3),
        (const Size(1280, 800), 1.0),
        (const Size(800, 1280), 1.0),
      ]) {
        await show(tester, long, size: size, textScale: scale);
        expect(tester.takeException(), isNull, reason: '$size at $scale');
      }
    });
  });
}
