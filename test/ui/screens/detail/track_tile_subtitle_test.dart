import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/detail/item_detail_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

AggregatedItem _item({
  required String name,
  Map<String, Object> extra = const {},
  int? runtimeSeconds,
}) => AggregatedItem(
  id: 'item-1',
  serverId: 'server-1',
  rawData: {
    'Id': 'item-1',
    'Name': name,
    'Type': 'Movie',
    if (runtimeSeconds != null) 'RunTimeTicks': runtimeSeconds * 10000000,
    ...extra,
  },
);

Future<void> _pump(
  WidgetTester tester,
  AggregatedItem track, {
  VoidCallback? onTap,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: TrackTile(
          track: track,
          index: 1,
          currentIndex: 0,
          totalCount: 1,
          reorderable: false,
          reorderIndex: 0,
          onTap: onTap ?? () {},
        ),
      ),
    ),
  );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    GetIt.instance.registerSingleton<UserPreferences>(UserPreferences(store));
  });

  tearDown(() => GetIt.instance.reset());

  testWidgets('an episode\'s number, name and runtime share a line', (
    tester,
  ) async {
    final episode = _item(
      name: 'Pilot',
      runtimeSeconds: 52 * 60,
      extra: {
        'Type': 'Episode',
        'SeriesName': 'Fringe',
        'ParentIndexNumber': 1,
        'IndexNumber': 1,
      },
    );
    await _pump(tester, episode);

    expect(find.text('Fringe'), findsOneWidget);
    expect(
      find.text('${episode.seasonEpisodeCode} - Pilot • 52m'),
      findsOneWidget,
    );
  });

  testWidgets('the year never reaches the row', (tester) async {
    await _pump(
      tester,
      _item(
        name: 'Heat',
        runtimeSeconds: 170 * 60,
        extra: {'ProductionYear': 1995},
      ),
    );

    expect(find.textContaining('1995'), findsNothing);
  });

  testWidgets('a film shows its runtime alone', (tester) async {
    await _pump(tester, _item(name: 'Heat', runtimeSeconds: 170 * 60));

    expect(find.text('2h 50m'), findsOneWidget);
  });

  testWidgets('the row plays without a separate play button', (tester) async {
    var taps = 0;
    await _pump(tester, _item(name: 'Heat'), onTap: () => taps++);

    expect(find.byIcon(Icons.play_arrow), findsNothing);
    await tester.tap(find.text('Heat'));
    expect(taps, 1);
  });
}
