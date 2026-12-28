import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/models/episode_gap.dart';
import 'package:embx/data/viewmodels/item_detail_view_model.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/detail/minimalist/widgets/minimalist_episodes_section.dart';
import 'package:embx/ui/widgets/focus/hub_focus_memory.dart';
import 'package:embx/ui/widgets/focus/locked_focus_row.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ImageApi extends Mock implements ImageApi {}

class _ViewModel extends Mock implements ItemDetailViewModel {}

AggregatedItem _episode(int number) => AggregatedItem(
  id: 'e$number',
  serverId: 'srv1',
  rawData: {
    'Id': 'e$number',
    'Name': 'Episode $number',
    'Type': 'Episode',
    'ParentIndexNumber': 1,
    'IndexNumber': number,
  },
);

void main() {
  setUpAll(() => registerFallbackValue(_episode(0)));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    GetIt.instance.registerSingleton<UserPreferences>(UserPreferences(store));
    HubFocusMemory.clearAll();
  });

  tearDown(() => GetIt.instance.reset());

  testWidgets('focus goes from the card to Play once the player closes, and '
      'the card isn\'t picked again', (tester) async {
    final closed = Completer<void>();
    final play = FocusNode();
    final rail = FocusNode();
    addTearDown(play.dispose);
    addTearDown(rail.dispose);
    final vm = _ViewModel();
    when(() => vm.item).thenReturn(
      AggregatedItem(
        id: 'show',
        serverId: 'srv1',
        rawData: {'Id': 'show', 'Type': 'Series'},
      ),
    );
    when(() => vm.imageApi).thenReturn(_ImageApi());
    when(() => vm.newestFirst).thenReturn(false);
    when(() => vm.seasonAhead).thenReturn(const []);
    when(() => vm.seriesEpisodes)
        .thenReturn([for (var i = 1; i <= 4; i++) _episode(i)]);
    when(() => vm.playPicked).thenReturn(() => closed.future);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: Column(
            children: [
              Focus(focusNode: play, child: const Text('Play')),
              MinimalistEpisodesSection(
                viewModel: vm,
                prefs: GetIt.instance<UserPreferences>(),
                landscape: true,
                embx: true,
                episodesFocusNode: rail,
                entryFocusNode: play,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    tester
        .state<LockedFocusRowState<EpisodeRailEntry>>(
          find.byType(LockedFocusRow<EpisodeRailEntry>),
        )
        .requestFocusAt(2);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(rail.hasFocus, isTrue);
    verify(() => vm.browseEpisode(any(that: isA<AggregatedItem>())));
    clearInteractions(vm);

    closed.complete();
    await tester.pump(const Duration(milliseconds: 300));
    expect(play.hasFocus, isTrue);
    verifyNever(() => vm.browseEpisode(any()));
  });
}
