import 'dart:async';

import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/models/episode_gap.dart';
import 'package:embx/data/viewmodels/item_detail_view_model.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/detail/minimalist/widgets/minimalist_episodes_section.dart';
import 'package:embx/ui/widgets/focus/hub_focus_memory.dart';
import 'package:embx/ui/widgets/focus/locked_focus_row.dart';
import 'package:embx/ui/widgets/sliding_pill_tabs.dart';
import 'package:flutter/material.dart';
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
    'Name': 'Episode $season.$number',
    'Type': 'Episode',
    'ParentIndexNumber': season,
    'IndexNumber': number,
  },
);

AggregatedItem _season(int number, {int episodes = 10}) => AggregatedItem(
  id: 's$number',
  serverId: 'srv1',
  rawData: {
    'Id': 's$number',
    'Type': 'Season',
    'IndexNumber': number,
    'ChildCount': episodes,
  },
);

void main() {
  late _ViewModel vm;
  late FocusNode tabs;
  late List<AggregatedItem> ahead;
  late List<AggregatedItem> all;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    GetIt.instance.registerSingleton<UserPreferences>(UserPreferences(store));
    HubFocusMemory.clearAll();
    tabs = FocusNode();
    ahead = [for (var i = 1; i <= 10; i++) _episode(3, i)];
    all = const [];
    vm = _ViewModel();
    when(() => vm.item).thenReturn(
      AggregatedItem(
        id: 'show',
        serverId: 'srv1',
        rawData: {'Id': 'show', 'Type': 'Series'},
      ),
    );
    when(() => vm.imageApi).thenReturn(_ImageApi());
    when(() => vm.newestFirst).thenReturn(false);
    when(() => vm.seasons).thenReturn([
      _season(0, episodes: 0),
      for (var i = 1; i <= 4; i++) _season(i),
    ]);
    when(() => vm.playEpisode).thenReturn(_episode(3, 5));
    when(() => vm.seriesEpisodes).thenAnswer((_) => all);
    when(() => vm.seasonAhead)
        .thenAnswer((_) => all.isEmpty ? ahead : const []);
    when(() => vm.loadAllSeriesEpisodes(seasonFirst: true))
        .thenAnswer((_) => Completer<void>().future);
  });

  tearDown(() async {
    tabs.dispose();
    await GetIt.instance.reset();
  });

  // Built again, as the page does when the view model has news.
  Future<void> pumpRail(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: MinimalistEpisodesSection(
            viewModel: vm,
            prefs: GetIt.instance<UserPreferences>(),
            landscape: true,
            embx: true,
            episodesFocusNode: tabs,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  void wholeListLands() => all = [
    for (var season = 1; season <= 4; season++)
      for (var i = 1; i <= 10; i++) _episode(season, i),
  ];

  LockedFocusRowState<EpisodeRailEntry> rail(WidgetTester tester) =>
      tester.state(find.byType(LockedFocusRow<EpisodeRailEntry>));

  List<String> cards(WidgetTester tester) => [
    for (final entry
        in tester
            .widget<LockedFocusRow<EpisodeRailEntry>>(
              find.byType(LockedFocusRow<EpisodeRailEntry>),
            )
            .items)
      if (entry is EpisodeEntry) entry.episode.id,
  ];

  SlidingPillTabs pills(WidgetTester tester) =>
      tester.widget(find.byType(SlidingPillTabs));

  testWidgets('the rail opens on the episode up next before the whole list '
      'is in, under every season\'s tab', (tester) async {
    await pumpRail(tester);
    expect(cards(tester), [for (var i = 1; i <= 10; i++) 's3e$i']);
    expect(rail(tester).focusedIndex, 4);
    expect(pills(tester).labels, hasLength(4));
    expect(pills(tester).selectedIndex, 2);
  });

  testWidgets('a viewer in the rail stays on their card when it lands', (
    tester,
  ) async {
    await pumpRail(tester);
    rail(tester).requestFocusAt(7);
    await tester.pumpAndSettle();

    wholeListLands();
    await pumpRail(tester);
    await tester.pumpAndSettle();
    expect(rail(tester).hasFocusedItem, isTrue);
    expect(rail(tester).focusedIndex, 7);
    expect(cards(tester)[7], 's3e8');
    expect(pills(tester).selectedIndex, 2);
  });

  testWidgets('a season picked meanwhile waits for its episodes', (
    tester,
  ) async {
    await pumpRail(tester);
    tabs.requestFocus();
    await tester.pump();
    pills(tester).onChanged(0);
    await tester.pumpAndSettle();
    expect(cards(tester), isEmpty);
    expect(tabs.hasFocus, isTrue);
    clearInteractions(vm);

    wholeListLands();
    await pumpRail(tester);
    await tester.pumpAndSettle();
    expect(cards(tester), [for (var i = 1; i <= 10; i++) 's1e$i']);
    expect(tabs.hasFocus, isTrue);
    expect(pills(tester).selectedIndex, 0);
    verify(() => vm.browseSeason(1)).called(1);
  });
}
