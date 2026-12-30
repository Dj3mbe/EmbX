import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/viewmodels/item_detail_view_model.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/detail/minimalist/widgets/minimalist_episodes_section.dart';
import 'package:embx/ui/screens/detail/phone/phone_detail_parts.dart';
import 'package:embx/ui/screens/detail/phone/phone_episode_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ImageApi extends Mock implements ImageApi {}

class _ViewModel extends Mock implements ItemDetailViewModel {}

AggregatedItem _episode(int season, int number) => AggregatedItem(
  id: 's${season}e$number',
  serverId: 'srv1',
  rawData: {
    'Id': 's${season}e$number',
    'Name': 'Episode $number of $season',
    'Type': 'Episode',
    'ParentIndexNumber': season,
    'IndexNumber': number,
  },
);

Widget _app(Widget body) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: Scaffold(body: body),
);

void main() {
  setUpAll(() => registerFallbackValue(_episode(1, 1)));

  group('a season on a phone', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final store = PreferenceStore();
      await store.init();
      GetIt.instance.registerSingleton<UserPreferences>(UserPreferences(store));
    });

    tearDown(() => GetIt.instance.reset());

    Future<_ViewModel> open(WidgetTester tester, {required int upNext}) async {
      tester.view.physicalSize = const Size(384, 832);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final vm = _ViewModel();
      final next = _episode(1, upNext);
      when(() => vm.item).thenReturn(
        const AggregatedItem(
          id: 'show',
          serverId: 'srv1',
          rawData: {'Id': 'show', 'Type': 'Series'},
        ),
      );
      when(() => vm.imageApi).thenReturn(_ImageApi());
      when(() => vm.newestFirst).thenReturn(false);
      when(() => vm.playEpisode).thenReturn(next);
      when(() => vm.upNextEpisode).thenReturn(next);
      when(() => vm.seriesEpisodes).thenReturn([
        for (var i = 1; i <= 9; i++) _episode(1, i),
        for (var i = 1; i <= 3; i++) _episode(2, i),
      ]);
      when(() => vm.playPicked).thenReturn(() async {});
      await tester.pumpWidget(
        _app(
          CustomScrollView(
            slivers: [
              MinimalistEpisodesSection(
                viewModel: vm,
                prefs: GetIt.instance<UserPreferences>(),
                landscape: false,
                embx: true,
                phone: true,
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      return vm;
    }

    testWidgets('opens a row before the episode up next, the rest a tap away', (
      tester,
    ) async {
      await open(tester, upNext: 7);
      expect(find.text('5. Episode 5 of 1'), findsNothing);
      expect(find.text('6. Episode 6 of 1'), findsOneWidget);
      final current = tester
          .widgetList<PhoneEpisodeRow>(find.byType(PhoneEpisodeRow))
          .where((row) => row.isCurrent);
      expect(current.single.episode.id, 's1e7');

      await tester.tap(find.text('Episodes 1–5'));
      await tester.pump();
      expect(find.text('1. Episode 1 of 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a pill shows its season, and a tap on a still plays', (
      tester,
    ) async {
      final vm = await open(tester, upNext: 1);
      await tester.tap(find.text('Season 2'));
      await tester.pump();
      verify(() => vm.browseSeason(2));
      expect(find.text('3. Episode 3 of 2'), findsOneWidget);
      expect(find.text('1. Episode 1 of 1'), findsNothing);

      final row = tester.getTopLeft(find.byType(PhoneEpisodeRow).last);
      await tester.tapAt(row + const Offset(60, 40));
      await tester.pump(const Duration(milliseconds: 400));
      final picked = verify(() => vm.browseEpisode(captureAny())).captured;
      expect((picked.single as AggregatedItem).id, 's2e3');
    });
  });

  testWidgets('a long description opens in place', (tester) async {
    final text = List.filled(40, 'lantern').join(' ');
    await tester.pumpWidget(
      _app(
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 340,
            child: PhoneSynopsis(text: text, lead: 'Fog Signal', maxLines: 3),
          ),
        ),
      ),
    );
    final cut = tester.getSize(find.byType(PhoneSynopsis)).height;
    expect(find.textContaining('… More', findRichText: true), findsOneWidget);
    await tester.tap(find.byType(PhoneSynopsis));
    await tester.pump();
    expect(find.textContaining('More', findRichText: true), findsNothing);
    expect(tester.getSize(find.byType(PhoneSynopsis)).height, greaterThan(cut));
  });

  testWidgets('Show Full Descriptions never cuts one', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    final prefs = UserPreferences(store);
    GetIt.instance.registerSingleton<UserPreferences>(prefs);
    addTearDown(GetIt.instance.reset);
    await prefs.set(UserPreferences.detailFullDescriptions, true);
    final text = List.filled(80, 'lantern').join(' ');
    await tester.pumpWidget(_app(PhoneSynopsis(text: text)));
    expect(find.textContaining('More', findRichText: true), findsNothing);
    expect(find.text(text, findRichText: true), findsOneWidget);
  });

  testWidgets('a cut description always shows its More', (tester) async {
    final text = List.filled(40, 'lantern').join(' ');
    for (var width = 300.0; width <= 360; width += 5) {
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: PhoneSynopsis(text: text)),
          ),
        ),
      );
      final drawn = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byType(PhoneSynopsis),
          matching: find.byType(RichText),
        ),
      );
      expect(drawn.didExceedMaxLines, isFalse, reason: '$width wide');
    }
  });

  testWidgets('a short description has nothing to open', (tester) async {
    await tester.pumpWidget(_app(const PhoneSynopsis(text: 'Two sisters.')));
    expect(find.textContaining('More', findRichText: true), findsNothing);
    expect(find.byType(GestureDetector), findsNothing);
  });

  for (final size in const [Size(384, 832), Size(832, 384), Size(800, 1280)]) {
    testWidgets('a page fits at $size', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = PreferenceStore();
      await store.init();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          PhoneDetailPage(
            prefs: UserPreferences(store),
            artUrl: null,
            header: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PhoneTitle(title: 'A very long title for a very small film'),
                PhoneFacts(facts: ['2025', PhoneAgeRating('PG-13'), '2h 8m']),
              ],
            ),
            slivers: const [],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Back'), findsNothing);
      expect(find.bySemanticsLabel('Back'), findsOneWidget);
      final title = tester.getTopLeft(find.text('2025')).dy;
      expect(title, lessThan(size.height * 0.5));
    });
  }
}
