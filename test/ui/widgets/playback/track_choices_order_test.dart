import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/widgets/playback/track_choices.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playback_core/playback_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Manager extends Mock implements PlaybackManager {}

void main() {
  late UserPreferences prefs;
  final manager = _Manager();
  final l10n = lookupAppLocalizations(const Locale('en'));

  Map<String, dynamic> track(int index, String language, {bool own = true}) => {
    'Type': 'Subtitle',
    'Index': index,
    'Language': language,
    'DisplayTitle': language,
    'IsExternal': !own,
  };

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);
    GetIt.instance.registerSingleton<UserPreferences>(prefs);
    when(() => manager.currentResolution).thenReturn(null);
    when(() => manager.currentOfflineMetadata).thenReturn({
      'MediaStreams': [
        track(2, 'dan'),
        track(3, 'eng'),
        track(4, 'fre'),
        track(5, 'eng', own: false),
      ],
    });
    when(manager.getSubtitleStreamIndexAsync).thenAnswer((_) async => 4);
  });

  tearDown(() => GetIt.instance.reset());

  Future<TrackChoices> load() =>
      TrackChoices.load(manager, l10n, audio: false);

  List<Object?> order(TrackChoices choices) => [
    for (final stream in choices.optionStreams) stream['Index'],
  ];

  test("the viewer's subtitle language comes first, and every row still picks "
      'its own track', () async {
    await prefs.set(UserPreferences.defaultSubtitleLanguage, 'eng');
    final choices = await load();
    expect(order(choices), [3, 5, 2, 4]);
    expect(choices.options.first.label, l10n.off);
    expect(choices.streamIndexFor(0), -1);
    expect([for (var i = 1; i <= 4; i++) choices.streamIndexFor(i)], [
      3,
      5,
      2,
      4,
    ]);
    expect(choices.selectedIndex, 4);
  });

  test("without a language the list keeps the file's order", () async {
    expect(order(await load()), [2, 3, 4, 5]);
  });
}
