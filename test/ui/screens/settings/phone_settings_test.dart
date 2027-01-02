import 'package:embx/auth/models/server.dart';
import 'package:embx/auth/models/user.dart';
import 'package:embx/auth/repositories/server_repository.dart';
import 'package:embx/auth/repositories/server_user_repository.dart';
import 'package:embx/auth/repositories/session_repository.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/playback/auto_bitrate_service.dart';
import 'package:embx/playback/external_player_service.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/settings/settings_side_panel.dart';
import 'package:embx/ui/widgets/settings/embx_settings_style.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:server_core/server_core.dart' show DeviceInfo, ServerType;
import 'package:shared_preferences/shared_preferences.dart';

/// Every row a phone's Settings may draw: the TV's own, and below them the ones
/// that only make sense on a phone. A row that isn't here has no place on a
/// phone, so a new one is added to the TV's pages first.
const _tvRows = {
  'General': {
    'Profile Selection',
    'Confirm Exit',
    'App language',
    '24-Hour Clock',
    'Date Format',
  },
  'Appearance': {
    'Change Avatar',
    'Home Sections',
    'Poster Size',
    'Theme Colors',
    'Episodes left on posters',
    'On movie and show pages',
    'Blur unwatched episode images',
    'Hide unwatched episode descriptions',
  },
  'Appearance › Theme Colors': {'Accent', 'Selected', 'Glass'},
  'Playback': {
    'Resolution',
    'Maximum Bitrate',
    'Lower quality when buffering',
    'Connection speed',
    'Audio Language',
    'Next episode',
    'Skip Intros',
    'Auto-skip recaps',
    'Skip Credits',
    'Still Watching Prompt',
    'Night Mode',
    'Skip Back',
    'Skip Forward',
    'Resume Rewind',
    'Unpause Rewind',
    'Advanced',
  },
  'Playback › Advanced': {
    'Video & Decoding',
    'Audio',
    'Player',
    'Skip Button & Next Up',
    'Subtitles',
  },
  'Playback › Advanced › Video & Decoding': {
    'Buffer Ahead',
    'Direct Play HEVC (Software Decode)',
  },
  'Playback › Advanced › Audio': {
    'Passthrough',
    'Downmix to Stereo',
    'Max Audio Channels',
    'Audio Delay (Decoded)',
    'Audio Delay (Passthrough)',
    'Fallback Audio Language',
    'Prefer Default Audio Track',
    'Prefer Audio Description Tracks',
    'Audio Fallback Codec',
    'Transcode Audio Codecs',
    'Re-detect & apply recommended',
  },
  'Playback › Advanced › Player': {
    'Player Zoom Mode',
    'Crop Black Bars',
    'Recrop Interval',
    'Show Description on Pause',
    'Hide Controls After',
    'Dim Controls in HDR',
    'Chapter Marks',
    'Trick Play',
    'Pause While Scrubbing',
    'Always Use External Player',
    'External Player App',
  },
  'Playback › Advanced › Skip Button & Next Up': {
    'Auto Hide Skip Button',
    'Next Up Display',
    'Next Up Timeout',
    'Replace Skip Outro with Next Up Display',
    'Next air date at the end',
  },
  'Playback › Advanced › Subtitles': {
    'Prefer SDH Subtitles',
    'Prefer Text Subtitles',
    'Prefer External Subtitles',
    'Subtitles on Short Rewind',
    'Use Embedded Subtitle Styles',
    'Use Embedded Subtitle Font Sizes',
    'PGS Direct Play',
    'ASS/SSA Direct Play',
  },
  'Subtitles': {
    'Language',
    'Behavior',
    'Show Forced Subtitles',
    'Fallback Subtitle Language',
    'Subtitle Download Languages',
    'Quick Subtitle Toggle',
    'Subtitle Toggle Notification',
    'Use system captions',
    'Font Size',
    'Font Family',
    'Font Color',
    'Text Opacity',
    'Background Style',
    'Background Opacity',
    'Background Color',
    'Text Outline',
    'Outline Color',
    'Position',
    'SDR Brightness',
    'HDR Brightness',
    'Dolby Vision Brightness',
    'Reset subtitle style',
  },
  'Account & Server': {
    'Server',
    'Address',
    'Always Authenticate',
    'PIN Code',
    'Kids Mode',
    'Parental Controls',
  },
  'Support & About': {
    'Version',
    'Check for Updates',
    'Licenses',
    'Image Cache Limit',
    'Send error reports',
    'Show Lab readout',
  },
  'Support & About › Storage': {'Image Cache Limit', 'Clear Image Cache'},
};

const _phoneRows = {
  'General': {'Remote playback notification'},
  'Appearance': {'Bottom Bar Tabs', 'Show Full Descriptions'},
  'Playback': {
    'Volume and Brightness Swipes',
    'Invert Gesture Indicators',
    'Swipe to Seek',
    'OSD Lock Button',
  },
  // The TV has a code to scan in its place.
  'Support & About': {'EmbX support'},
};

Set<String> _allowed(String place) => {
  ...?_tvRows[place],
  ...?_phoneRows[place],
};

class _Sessions extends Fake implements SessionRepository {
  @override
  String? get activeServerId => 'server';

  @override
  String? get activeUserId => 'user';
}

class _Servers extends Fake implements ServerRepository {
  @override
  Server? getServer(String serverId) => Server(
    id: serverId,
    name: 'Home',
    address: 'https://media.example',
    version: '4.9',
    serverType: ServerType.emby,
    dateAdded: DateTime(2027),
  );
}

class _Users extends Fake implements ServerUserRepository {
  @override
  List<PrivateUser> getStoredServerUsers(String serverId) => const [];

  @override
  Future<List<PublicUser>> getPublicServerUsers(Server server) async =>
      const [];
}

class _Bitrate extends Fake implements AutoBitrateService {
  @override
  int? lastParallelBps;

  @override
  String? lastTestMethod;

  @override
  Future<({int bps, DateTime measuredAt})?> lastMeasurement() async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final l10n = lookupAppLocalizations(const Locale('en'));
  late UserPreferences prefs;

  setUp(() async {
    await GetIt.instance.reset();
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('embx/external_player'),
          (_) async => null,
        );
    GetIt.instance
      ..registerSingleton<PreferenceStore>(store)
      ..registerSingleton<ExternalPlayerService>(const ExternalPlayerService())
      ..registerSingleton<UserPreferences>(prefs)
      ..registerSingleton<SessionRepository>(_Sessions())
      ..registerSingleton<ServerRepository>(_Servers())
      ..registerSingleton<ServerUserRepository>(_Users())
      ..registerSingleton<AutoBitrateService>(_Bitrate())
      ..registerSingleton<DeviceInfo>(
        const DeviceInfo(
          id: 'id',
          name: 'phone',
          appName: 'EmbX',
          appVersion: '1.0',
        ),
      );
  });

  tearDown(() => GetIt.instance.reset());

  Future<void> draw(WidgetTester tester, Widget page) async {
    // Tall enough for the longest page's rows to be built at once.
    tester.view.physicalSize = const Size(900, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: page,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Set<String> drawnRows() => {
    for (final row in find.byType(EmbxSettingsRow).evaluate())
      (find
                  .descendant(
                    of: find.byElementPredicate((e) => e == row),
                    matching: find.byType(Text),
                  )
                  .evaluate()
                  .first
                  .widget
              as Text)
          .data!,
  };

  // With the rows that wait on another setting, and without them.
  for (final everyRow in [false, true]) {
    testWidgets('a phone draws and finds only the rows it may, '
        '${everyRow ? 'with every row open' : 'as installed'}', (tester) async {
      expect(PlatformDetection.useMobileUi, isTrue);
      if (everyRow) {
        await prefs.set(UserPreferences.playerSwipeGestures, true);
        await prefs.set(UserPreferences.quickSubtitleToggle, true);
        await prefs.set(UserPreferences.subtitlesStrokeWidth, 100);
      }
      for (final (:place, :page, :rows) in phoneSettingsPagesForTesting(l10n)) {
        final allowed = _allowed(place);
        expect(rows.toSet().difference(allowed), isEmpty, reason: place);

        await draw(tester, page);
        expect(tester.takeException(), isNull, reason: place);
        expect(drawnRows().difference(allowed), isEmpty, reason: place);
        for (final row in rows) {
          expect(
            find.text(row, skipOffstage: false),
            findsWidgets,
            reason: 'the search opens $place for "$row"',
          );
        }
        // Lets a page's own timers finish before the next one.
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      }
    });
  }

  test('the search finds rows, and nothing that was taken away', () {
    expect(
      searchPhoneSettingsForTesting(l10n, 'captions'),
      contains('Subtitles: Font Size'),
    );
    expect(
      searchPhoneSettingsForTesting(l10n, 'accent').first,
      'Appearance › Theme Colors: Accent',
    );
    for (final gone in [
      'theme music',
      'media bar',
      'seasonal',
      'glass style',
      'detail screen style',
      'navbar',
      'screensaver',
      'seerr',
      'plugin',
      'rating labels',
      'loading animation',
      'calendar',
      'downloads',
      'mpv',
    ]) {
      expect(searchPhoneSettingsForTesting(l10n, gone), isEmpty, reason: gone);
    }
  });
}
