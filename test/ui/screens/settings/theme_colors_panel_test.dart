import 'package:embx/preference/accent_preset.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/settings/settings_side_panel.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:shared_preferences/shared_preferences.dart';

String? get _focused => FocusManager.instance.primaryFocus?.debugLabel;

void main() {
  test('each look is its own pair of colors still on offer', () {
    final pairs = {
      for (final look in ThemeLook.values) (look.accent, look.selected),
    };
    expect(pairs, hasLength(ThemeLook.values.length));
    for (final look in ThemeLook.values) {
      expect(look.accent.retired, isFalse, reason: look.label);
      expect(look.selected?.retired ?? false, isFalse, reason: look.label);
    }
  });

  test('white text reads on every color as glass', () {
    for (final preset in AccentPreset.values) {
      final color = preset.color;
      if (color == null) continue;
      final seen = Color.alphaBlend(
        AppColorScheme.glassFill(color),
        const Color(0xFF0B0C10),
      );
      expect(
        1.05 / (seen.computeLuminance() + 0.05),
        greaterThan(4.5),
        reason: preset.label,
      );
    }
  });

  group('the panel', () {
    late UserPreferences prefs;

    setUp(() async {
      PlatformDetection.setInterfaceLayout(InterfaceLayout.desktop);
      await GetIt.instance.reset();
      SharedPreferences.setMockInitialValues({});
      final store = PreferenceStore();
      await store.init();
      prefs = UserPreferences(store);
      GetIt.instance.registerSingleton<UserPreferences>(prefs);
    });

    tearDown(() {
      PlatformDetection.setInterfaceLayout(InterfaceLayout.automatic);
      return GetIt.instance.reset();
    });

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1150, 647);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          // The test font is far wider than the app's.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(0.7)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showThemeColorsPanel(context),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      // The sample spinner never settles.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump(const Duration(milliseconds: 150));
    }

    testWidgets('fits, and arrows stay within its parts', (tester) async {
      await open(tester);
      expect(tester.takeException(), isNull);
      expect(_focused, 'accent gold');

      for (var i = 0; i < AccentPreset.values.length; i++) {
        await press(tester, LogicalKeyboardKey.arrowDown);
      }
      expect(_focused, 'accent custom');
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(_focused, 'accent custom');

      for (var i = 0; i < AccentPreset.values.length; i++) {
        if (_focused == 'accent white') break;
        await press(tester, LogicalKeyboardKey.arrowUp);
      }
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(_focused, startsWith('looks '));
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(_focused, 'glass');
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(_focused, 'glass');

      await press(tester, LogicalKeyboardKey.arrowDown);
      for (var i = 0; i < ThemeLook.values.length; i++) {
        await press(tester, LogicalKeyboardKey.arrowRight);
      }
      expect(_focused, 'looks ${ThemeLook.values.last.name}');
    });

    testWidgets('Rainbow has its switch beside Glass and leaves the colors alone', (
      tester,
    ) async {
      PlatformDetection.setTvMode(true);
      addTearDown(() => PlatformDetection.setTvMode(false));
      await open(tester);
      for (var i = 0; i < AccentPreset.values.length; i++) {
        if (_focused == 'glass') break;
        await press(tester, LogicalKeyboardKey.arrowUp);
      }
      expect(_focused, 'glass');
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(_focused, 'rainbow');

      expect(prefs.get(UserPreferences.rainbow), isTrue);
      await press(tester, LogicalKeyboardKey.enter);
      expect(prefs.get(UserPreferences.rainbow), isFalse);
      expect(prefs.get(UserPreferences.accentPreset), AccentPreset.gold);
      await prefs.applyThemeLook(ThemeLook.ocean);
      expect(prefs.get(UserPreferences.rainbow), isFalse);
      expect(tester.takeException(), isNull);

      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(_focused, 'glass');
      await press(tester, LogicalKeyboardKey.arrowLeft);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused, startsWith('looks '));
    });

    testWidgets('a color no longer offered shows while it is the pick', (
      tester,
    ) async {
      await prefs.set(UserPreferences.accentPreset, AccentPreset.navy);
      await open(tester);
      expect(_focused, 'accent navy');
      expect(find.text('Navy'), findsOneWidget);

      await prefs.set(UserPreferences.accentPreset, AccentPreset.cyan);
      await tester.pump();
      expect(find.text('Navy'), findsNothing);
    });
  });
}
