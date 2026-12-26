import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/repositories/item_mutation_repository.dart';
import 'package:embx/data/repositories/mdblist_repository.dart';
import 'package:embx/data/repositories/tmdb_repository.dart';
import 'package:embx/data/viewmodels/item_detail_view_model.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/navigation/destinations.dart';
import 'package:embx/ui/screens/detail/minimalist/embx_person_content.dart';
import 'package:embx/ui/screens/detail/person_dates.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:embx/util/tv_ui_scale.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Client extends Mock implements MediaServerClient {}

class _Items extends Mock implements ItemsApi {}

class _Images extends Mock implements ImageApi {}

class _Tmdb extends Mock implements TmdbRepository {}

Map<String, dynamic> _title(String type, int n) => {
  'Id': '$type$n',
  'Name': '$type $n',
  'Type': type,
  'ProductionYear': 2026 - n,
};

void main() {
  late _Client client;
  late _Items items;
  late UserPreferences prefs;
  late AppLocalizations en;

  // What the page asked for, as its types, first index and fields.
  final asked = <(String, int, String)>[];

  /// Answers a person's films and shows from [titles], and their episodes from
  /// [episodes], a hundred at a time.
  void answer(
    List<Map<String, dynamic>> titles, [
    List<Map<String, dynamic>> episodes = const [],
  ]) {
    asked.clear();
    when(
      () => items.getItems(
        personIds: any(named: 'personIds'),
        includeItemTypes: any(named: 'includeItemTypes'),
        sortBy: any(named: 'sortBy'),
        sortOrder: any(named: 'sortOrder'),
        recursive: any(named: 'recursive'),
        startIndex: any(named: 'startIndex'),
        limit: any(named: 'limit'),
        fields: any(named: 'fields'),
        enableTotalRecordCount: any(named: 'enableTotalRecordCount'),
      ),
    ).thenAnswer((call) async {
      final types = call.namedArguments[#includeItemTypes] as List<String>;
      final start = call.namedArguments[#startIndex] as int? ?? 0;
      asked.add((
        types.join(','),
        start,
        call.namedArguments[#fields] as String,
      ));
      return {
        'Items': [
          ...(types.contains('Movie') ? titles : episodes).skip(start).take(100),
        ],
      };
    });
  }

  setUp(() async {
    PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
    PlatformDetection.setTvMode(true);
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);
    client = _Client();
    items = _Items();
    when(() => client.serverType).thenReturn(ServerType.emby);
    when(() => client.baseUrl).thenReturn('srv');
    when(() => client.imageApi).thenReturn(_Images());
    when(() => client.itemsApi).thenReturn(items);
    when(() => items.getItem('mara')).thenAnswer(
      (_) async => {
        'Id': 'mara',
        'Name': 'Mara Ellison',
        'Type': 'Person',
        'PremiereDate': '1979-03-14T00:00:00.0000000Z',
        'EndDate': '2020-01-10T00:00:00.0000000Z',
        'ProductionLocations': ['Whitby, England, UK'],
        'Overview': List.filled(60, 'A stage and screen actor.').join(' '),
      },
    );
    GetIt.instance
      ..registerSingleton<UserPreferences>(prefs)
      ..registerSingleton<MediaServerClient>(client);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  tearDown(() async {
    PlatformDetection.setTvMode(false);
    await GetIt.instance.reset();
  });

  ItemDetailViewModel model({AggregatedItem? card}) {
    final tmdb = _Tmdb();
    return ItemDetailViewModel(
      itemId: 'mara',
      client: client,
      mutations: ItemMutationRepository(client),
      mdbListRepository: MdbListRepository(client, tmdb),
      tmdbRepository: tmdb,
      cardItem: card,
    );
  }

  AggregatedItem person(Map<String, dynamic> raw) =>
      AggregatedItem(id: 'p', serverId: 'srv', rawData: raw);

  test('badges give the age, or the age at death', () {
    List<String> badges(Map<String, dynamic> raw) => personBadges(
      person(raw),
      en,
      locale: 'en',
      now: DateTime(2026, 12, 24),
    );
    expect(badges({'PremiereDate': '1979-03-14T12:00:00Z'}), [
      'Born Mar 14, 1979',
      '47 years old',
    ]);
    expect(
      badges({
        'PremiereDate': '1979-03-14T12:00:00Z',
        'EndDate': '2020-01-10T12:00:00Z',
        'ProductionLocations': ['Whitby'],
      }),
      ['Born Mar 14, 1979', 'Died Jan 10, 2020 (40)', 'Whitby'],
    );
    expect(badges(const {}), isEmpty);
  });

  test('a biography loses its source note and trailing dots', () {
    expect(personBiography('An actor.\n\nDescription above from the Wikipedia '
        'article Mara, licensed under CC-BY-SA.'), 'An actor.');
    expect(personBiography('Known for her career....'), 'Known for her career.');
    expect(personBiography('Known for…'), 'Known for.');
    expect(personBiography('  '), isNull);
    expect(personInitials('Mara van Ellison'), 'MV');
    expect(personInitials(''), '?');
  });

  test('reads every film and show first, then the episodes', () async {
    answer(
      [for (var i = 0; i < 100; i++) _title('Movie', i), _title('Series', 1)],
      [_title('Episode', 1)],
    );
    final vm = model(card: person({'Type': 'Person'}).copyAs('mara'));
    await vm.load();
    await pumpEventQueue();
    expect(vm.filmographyMovies, hasLength(100));
    expect(vm.filmographySeries, hasLength(1));
    expect(vm.filmographyGuestEpisodes, hasLength(1));
    expect(vm.filmographyComplete, isTrue);
    expect(vm.filmographyEpisodesComplete, isTrue);
    expect(
      [for (final (types, start, _) in asked) (types, start)],
      [
        ('Movie,Series,MusicVideo', 0),
        ('Movie,Series,MusicVideo', 100),
        ('Episode', 0),
      ],
    );
    // The role under a title comes from its cast, which episodes don't show.
    expect(asked.first.$3, contains('People'));
    expect(asked.last.$3, isNot(contains('People')));
    vm.dispose();
  });

  test('someone in thousands of episodes stops at 300', () async {
    answer(
      [_title('Movie', 1)],
      [for (var i = 0; i < 1500; i++) _title('Episode', i)],
    );
    final vm = model();
    await vm.load();
    await pumpEventQueue();
    expect(asked, hasLength(4));
    expect(vm.filmographyEpisodes, hasLength(300));
    expect(vm.filmographyComplete, isTrue);
    expect(vm.filmographyEpisodesComplete, isFalse);
    vm.dispose();
  });

  testWidgets('buttons, grid and biography are all in reach', (tester) async {
    answer([
      for (var i = 1; i <= 8; i++) _title('Movie', i),
      for (var i = 1; i <= 2; i++) _title('Series', i),
    ]);
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = kTvTargetScale;
    addTearDown(tester.view.reset);
    final vm = model();
    await vm.load();
    final first = FocusNode(debugLabel: 'person_first');
    final opened = <String>[];
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: ListenableBuilder(
              listenable: vm,
              builder: (_, _) => EmbxPersonContent(
                viewModel: vm,
                prefs: prefs,
                initialFocusNode: first,
              ),
            ),
          ),
        ),
        GoRoute(
          path: Destinations.itemDetail,
          builder: (_, state) {
            opened.add(state.uri.path);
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
    await tester.pump(const Duration(milliseconds: 500));
    first.requestFocus();
    await tester.pump(const Duration(milliseconds: 300));

    String? focus() => FocusManager.instance.primaryFocus?.debugLabel;
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    expect(tester.takeException(), isNull);
    expect(find.text('Mara Ellison'), findsOneWidget);
    expect(find.text('10 titles'), findsOneWidget);
    expect(find.text('Guest Appearances'), findsNothing);

    await press(LogicalKeyboardKey.arrowUp);
    expect(focus(), 'person_bio');
    await press(LogicalKeyboardKey.arrowDown);
    expect(focus(), 'person_first');

    // Down past the last row's end lands on its last title.
    await press(LogicalKeyboardKey.arrowDown);
    expect(focus(), 'person_title:0');
    for (var i = 0; i < 6; i++) {
      await press(LogicalKeyboardKey.arrowRight);
    }
    expect(focus(), 'person_title:5');
    await press(LogicalKeyboardKey.arrowDown);
    expect(focus(), 'person_title:9');
    await press(LogicalKeyboardKey.select);
    expect(opened, hasLength(1));
    router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(focus(), 'person_title:9');

    await press(LogicalKeyboardKey.arrowUp);
    expect(focus(), 'person_title:3');
    await press(LogicalKeyboardKey.arrowUp);
    expect(focus(), 'person_first');

    // Shows, then the heart at the far end.
    await press(LogicalKeyboardKey.arrowRight);
    await press(LogicalKeyboardKey.arrowRight);
    expect(focus(), 'person_shows');
    await press(LogicalKeyboardKey.select);
    expect(find.text('2 titles'), findsOneWidget);
    expect(focus(), 'person_shows');
    await press(LogicalKeyboardKey.arrowRight);
    expect(focus(), 'person_favorite');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    first.dispose();
    vm.dispose();
  });
}

extension on AggregatedItem {
  AggregatedItem copyAs(String id) =>
      AggregatedItem(id: id, serverId: serverId, rawData: rawData);
}
