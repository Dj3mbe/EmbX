import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/ui/widgets/info_area.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));
  const minute = 600000000;

  List<String> facts({int? minutes, int watched = 0}) => heroFacts(
    AggregatedItem(
      id: 'e5',
      serverId: 'srv',
      rawData: {
        'Id': 'e5',
        'Name': 'What the Tide Kept',
        'Type': 'Episode',
        'ParentIndexNumber': 1,
        'IndexNumber': 5,
        'RunTimeTicks': minutes == null ? null : minutes * minute,
        'UserData': {'PlaybackPositionTicks': watched * minute},
      },
    ),
    l10n,
  );

  test('an episode not started yet says how long it is', () {
    expect(facts(minutes: 52), ['S01E05', 'What the Tide Kept', '52m']);
  });

  test('a started one says what is left instead', () {
    expect(facts(minutes: 52, watched: 22), [
      'S01E05',
      'What the Tide Kept',
      l10n.bookTimeLeft('30m'),
    ]);
  });

  test('one of unknown length says neither', () {
    expect(facts(), ['S01E05', 'What the Tide Kept']);
  });
}
