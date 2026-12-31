import 'dart:io';

import 'package:embx/data/services/app_update_service.dart';
import 'package:embx/data/services/pc_updates.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/ui/screens/browse/library_letter_rail.dart';
import 'package:embx/ui/screens/playback/tv/pc_player_controls.dart';
import 'package:embx/ui/screens/playback/tv/tv_player_chrome.dart';
import 'package:embx/ui/screens/playback/tv/tv_player_menu.dart';
import 'package:embx/ui/screens/settings/settings_app_bar.dart';
import 'package:embx/ui/widgets/focus/focusable_wrapper.dart';
import 'package:embx/ui/widgets/login_scaffold.dart';
import 'package:embx/ui/widgets/pc_pointed.dart';
import 'package:embx/ui/widgets/pc_scrollbar.dart';
import 'package:embx/ui/widgets/pc_update_dialog.dart';
import 'package:embx/ui/widgets/settings/embx_settings_style.dart';
import 'package:embx/util/app_distribution.dart';
import 'package:embx/util/focus/input_mode_tracker.dart';
import 'package:embx/util/pc_words.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:embx/util/tv_ui_scale.dart';
import 'package:embx/util/wheel_scroll_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Libraries, the player, settings and updates in a window on Windows, each
/// next to what a TV or a phone shows.
final _windows = TargetPlatformVariant.only(TargetPlatform.windows);
final _android = TargetPlatformVariant.only(TargetPlatform.android);

void _asTv() {
  PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
  PlatformDetection.setTvMode(true);
}

void _asPhone() => PlatformDetection.setInterfaceLayout(InterfaceLayout.phone);

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: InputModeTracker(child: Scaffold(body: child)),
  ),
);

Future<TestGesture> _pointAt(WidgetTester tester, Finder target) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(target));
  await tester.pumpAndSettle();
  return mouse;
}

Color? _fill(WidgetTester tester, Finder of) =>
    (tester
                .widget<Container>(
                  find.descendant(of: of, matching: find.byType(Container)),
                )
                .decoration!
            as BoxDecoration)
        .color;

Map<String, dynamic> _release({
  String name = 'EmbX Windows test 1.0.230',
  String file = PcUpdates.fileName,
  String folder = 'windows-test',
}) => {
  'tag_name': 'windows-test',
  'name': name,
  'html_url': 'https://github.com/Dj3mbe/EmbX/releases/tag/windows-test',
  'assets': [
    {
      'name': file,
      'digest': 'sha256:abc',
      'browser_download_url':
          'https://github.com/Dj3mbe/EmbX/releases/download/$folder/$file',
    },
  ],
};

void main() {
  tearDown(() {
    PlatformDetection.setTvMode(false);
    PlatformDetection.setInterfaceLayout(InterfaceLayout.automatic);
  });

  group('a highlight', () {
    testWidgets('on a TV and a phone is the focus and nothing more', (
      tester,
    ) async {
      const child = SizedBox();
      for (final layout in [_asTv, _asPhone]) {
        layout();
        for (final focused in [true, false]) {
          bool? lit;
          final built = PcPointed.wrap(focused, (value) {
            lit = value;
            return child;
          });
          expect(built, same(child));
          expect(lit, focused);
        }
        expect(PcScrollbar.everywhere(child), same(child));
      }
    }, variant: _android);

    testWidgets('on Windows follows the mouse until a key is pressed', (
      tester,
    ) async {
      _asTv();
      await _pump(
        tester,
        Column(
          children: [
            for (final name in ['one', 'two'])
              PcPointed.wrap(
                name == 'one',
                (lit) => SizedBox(
                  height: 40,
                  width: 200,
                  child: Text('$name ${lit ? 'lit' : 'dark'}'),
                ),
              ),
          ],
        ),
      );
      expect(find.text('one lit'), findsOneWidget);
      await _pointAt(tester, find.text('two dark'));
      expect(find.text('one dark'), findsOneWidget);
      expect(find.text('two lit'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(find.text('one lit'), findsOneWidget);
      expect(find.text('two dark'), findsOneWidget);
    }, variant: _windows);
  });

  group('a focusable button', () {
    Future<List<String>> open(WidgetTester tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      final picked = <String>[];
      await _pump(
        tester,
        Column(
          children: [
            FocusableWrapper(
              focusNode: node,
              onSelect: () => picked.add('one'),
              child: const SizedBox(width: 200, height: 40, child: Text('one')),
            ),
            FocusableWrapper(
              onSelect: () => picked.add('two'),
              child: const SizedBox(width: 200, height: 40, child: Text('two')),
            ),
          ],
        ),
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      return picked;
    }

    bool ringed(String name) => find
        .descendant(
          of: find.ancestor(
            of: find.text(name),
            matching: find.byType(FocusableWrapper),
          ),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Container &&
                widget.decoration is BoxDecoration &&
                (widget.decoration! as BoxDecoration).border != null,
          ),
        )
        .evaluate()
        .isNotEmpty;

    testWidgets('on a TV keeps its ring whatever a mouse does', (tester) async {
      _asTv();
      await open(tester);
      await _pointAt(tester, find.text('two'));
      expect(ringed('one'), isTrue);
      expect(ringed('two'), isFalse);
    }, variant: _android);

    testWidgets('on Windows takes its ring from the mouse and a click', (
      tester,
    ) async {
      _asTv();
      final picked = await open(tester);
      expect(ringed('one'), isTrue);
      await _pointAt(tester, find.text('two'));
      expect(ringed('one'), isFalse);
      expect(ringed('two'), isTrue);
      await tester.tap(find.text('two'), kind: PointerDeviceKind.mouse);
      expect(picked, ['two']);
    }, variant: _windows);
  });

  group('the room at the sides', () {
    testWidgets('stays as it is on a TV and a phone', (tester) async {
      for (final layout in [_asTv, _asPhone]) {
        layout();
        expect(pageSide(48), 48);
        expect(pageSide(64), 64);
      }
    }, variant: _android);

    testWidgets('is one size on Windows', (tester) async {
      _asTv();
      expect(pageSide(48), pcPageSide);
      expect(pageSide(64), pcPageSide);
    }, variant: _windows);
  });

  testWidgets('a wheel stops only where a list may rest', (tester) async {
    _asTv();
    final asked = <(double, double)>[];
    final controller = WheelScrollController(
      landing: (from, to) {
        asked.add((from, to));
        return to > from ? 300 : 0;
      },
    );
    addTearDown(controller.dispose);
    await _pump(
      tester,
      ListView(
        controller: controller,
        children: [for (var i = 0; i < 40; i++) const SizedBox(height: 100)],
      ),
    );
    final wheel = TestPointer(1, PointerDeviceKind.mouse);
    wheel.hover(tester.getCenter(find.byType(ListView)));
    await tester.sendEventToBinding(wheel.scroll(const Offset(0, 100)));
    await tester.pumpAndSettle();
    expect(asked, hasLength(1));
    expect(controller.offset, 300);
    await tester.sendEventToBinding(wheel.scroll(const Offset(0, -100)));
    await tester.pumpAndSettle();
    expect(controller.offset, 0);
  }, variant: _windows);

  group('a sign-in page', () {
    Future<int> open(WidgetTester tester) async {
      var backs = 0;
      await _pump(
        tester,
        SignInBackScope(onBack: () => backs++, child: const Text('Sign in')),
      );
      final arrow = find.byType(EmbxPcBack);
      if (PlatformDetection.isPc) {
        await tester.tap(arrow);
      } else {
        expect(arrow, findsNothing);
      }
      return backs;
    }

    testWidgets('has no arrow on a TV', (tester) async {
      _asTv();
      expect(await open(tester), 0);
    }, variant: _android);

    testWidgets('goes back by its arrow on Windows', (tester) async {
      _asTv();
      expect(await open(tester), 1);
    }, variant: _windows);
  });

  group('a pick list', () {
    Future<void> open(WidgetTester tester) async {
      await _pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const EmbxPickerCard(
                title: 'Quality',
                subtitle: 'Pick one',
                children: [SizedBox(height: 40)],
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Quality'), findsOneWidget);
    }

    testWidgets('has no arrow on a TV', (tester) async {
      _asTv();
      await open(tester);
      expect(find.byType(EmbxPcBack), findsNothing);
    }, variant: _android);

    testWidgets('closes by its arrow on Windows', (tester) async {
      _asTv();
      await open(tester);
      await tester.tap(find.byType(EmbxPcBack));
      await tester.pumpAndSettle();
      expect(find.text('Quality'), findsNothing);
    }, variant: _windows);
  });

  group('the letters beside a library', () {
    Future<List<String>> open(WidgetTester tester) async {
      final picked = <String>[];
      final node = FocusNode();
      addTearDown(node.dispose);
      await _pump(
        tester,
        SizedBox(
          width: 60,
          child: LibraryLetterRail(
            focusNode: node,
            selected: '',
            onSelect: picked.add,
            onExit: () {},
          ),
        ),
      );
      await _pointAt(tester, find.byType(LibraryLetterRail));
      return picked;
    }

    testWidgets('stay dots on a TV until they have focus', (tester) async {
      _asTv();
      await open(tester);
      expect(find.byType(ListView), findsNothing);
    }, variant: _android);

    testWidgets('open under the mouse on Windows and take a click', (
      tester,
    ) async {
      _asTv();
      final picked = await open(tester);
      await tester.tap(find.text('B'));
      expect(picked, ['B']);
    }, variant: _windows);
  });

  group('the player', () {
    TvTimelineBar bar({bool byMouse = false}) => TvTimelineBar(
      played: 0.5,
      buffered: 0.6,
      chapters: const [],
      bands: const [],
      focused: false,
      scrubbing: false,
      byMouse: byMouse,
    );
    Finder puck() => find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.decoration is BoxDecoration &&
          (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
    );

    testWidgets("shows the timeline's puck without focus only by mouse", (
      tester,
    ) async {
      _asTv();
      await _pump(tester, bar());
      expect(puck(), findsNothing);
      await _pump(tester, bar(byMouse: true));
      expect(puck(), findsOneWidget);
    }, variant: _android);

    Future<List<int>> delay(WidgetTester tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      final steps = <int>[];
      await _pump(
        tester,
        SizedBox(
          width: 500,
          child: TvMenuRow(
            focusNode: node,
            label: 'Coarse',
            value: '100 ms',
            onSelect: () {},
            onStep: steps.add,
          ),
        ),
      );
      return steps;
    }

    testWidgets('has no delay buttons on a TV', (tester) async {
      _asTv();
      await delay(tester);
      expect(find.byIcon(Icons.remove_rounded), findsNothing);
      expect(find.byIcon(Icons.add_rounded), findsNothing);
    }, variant: _android);

    testWidgets('steps a delay by its buttons on Windows', (tester) async {
      _asTv();
      final steps = await delay(tester);
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.tap(find.byIcon(Icons.remove_rounded));
      expect(steps, [1, 1, -1]);
    }, variant: _windows);

    Future<(Offset, Offset)> labelAtRestAndLit(WidgetTester tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await _pump(
        tester,
        SizedBox(
          width: 500,
          child: TvMenuRow(
            focusNode: node,
            label: 'Speed',
            detail: 'How fast it plays',
            onSelect: () {},
          ),
        ),
      );
      final rest = tester.getTopLeft(find.text('Speed'));
      node.requestFocus();
      await tester.pump();
      return (rest, tester.getTopLeft(find.text('Speed')));
    }

    testWidgets('keeps a menu row still as it lights up on Windows', (
      tester,
    ) async {
      _asTv();
      final (rest, lit) = await labelAtRestAndLit(tester);
      expect(lit, rest);
    }, variant: _windows);

    testWidgets('draws a menu row on a TV as it did', (tester) async {
      _asTv();
      final (rest, lit) = await labelAtRestAndLit(tester);
      expect(
        lit - rest,
        offsetMoreOrLessEquals(
          const Offset(TvPlayerChrome.focusBorder, TvPlayerChrome.focusBorder),
        ),
      );
    }, variant: _android);

    testWidgets('sets the volume where its bar is pressed', (tester) async {
      _asTv();
      final set = <double>[];
      var muted = 0;
      await _pump(
        tester,
        Center(
          child: PcVolumeControl(
            volume: 1,
            onChanged: set.add,
            onToggleMute: () => muted++,
          ),
        ),
      );
      final right = tester.getTopRight(find.byType(PcVolumeControl));
      await tester.tapAt(right + const Offset(-PcVolumeControl.barWidth / 2, 20));
      expect(set.single, closeTo(0.5, 0.02));
      await tester.tap(find.byIcon(Icons.volume_up_rounded));
      expect(muted, 1);
    }, variant: _windows);
  });

  group('settings', () {
    Future<EmbxCaptionController> rows(WidgetTester tester) async {
      final caption = EmbxCaptionController();
      addTearDown(caption.dispose);
      await _pump(
        tester,
        EmbxCaptionScope(
          controller: caption,
          child: Column(
            children: [
              EmbxSettingsRow(
                title: const Text('One'),
                caption: 'Saved on this TV.',
                autofocus: true,
                onTap: () {},
              ),
              EmbxSettingsRow(
                title: const Text('Two'),
                caption: 'Press OK to choose.',
                onTap: () {},
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      return caption;
    }

    Finder row(String title) => find.ancestor(
      of: find.text(title),
      matching: find.byType(EmbxSettingsRow),
    );

    testWidgets('on a TV light the focused row and keep its words', (
      tester,
    ) async {
      _asTv();
      final caption = await rows(tester);
      expect(find.byType(PcPointed), findsNothing);
      await _pointAt(tester, row('Two'));
      expect(_fill(tester, row('One')), EmbxSettingsMetrics.focusedFill);
      expect(_fill(tester, row('Two')), EmbxSettingsMetrics.restingFill);
      expect(caption.value, 'Saved on this TV.');
    }, variant: _android);

    testWidgets('on Windows light the row under the mouse and say what it '
        'does', (tester) async {
      _asTv();
      final caption = await rows(tester);
      expect(caption.value, 'Saved on this PC.');
      await _pointAt(tester, row('Two'));
      expect(_fill(tester, row('One')), EmbxSettingsMetrics.restingFill);
      expect(_fill(tester, row('Two')), EmbxSettingsMetrics.focusedFill);
      expect(caption.value, 'Click to choose.');
    }, variant: _windows);

    Future<void> openPage(WidgetTester tester) async {
      await _pump(
        tester,
        Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (context) => Scaffold(
              appBar: buildSettingsAppBar(context, const Text('General')),
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => Scaffold(
                      appBar: buildSettingsAppBar(
                        context,
                        const Text('Advanced'),
                      ),
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(EmbxPcBack), findsNothing);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Advanced'), findsOneWidget);
    }

    testWidgets('have no back arrow on a TV', (tester) async {
      _asTv();
      await openPage(tester);
      expect(find.byType(EmbxPcBack), findsNothing);
    }, variant: _android);

    testWidgets('go back a page by an arrow on Windows', (tester) async {
      _asTv();
      await openPage(tester);
      await tester.tap(find.byType(EmbxPcBack));
      await tester.pumpAndSettle();
      expect(find.text('Advanced'), findsNothing);
      expect(find.text('General'), findsOneWidget);
    }, variant: _windows);

    Future<int> step(WidgetTester tester) async {
      var value = 5;
      await _pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showEmbxStepperBox(
              context,
              title: 'Delay',
              onStep: (direction) => value += direction,
              builder: (_) => EmbxStepperValue(label: '$value'),
            ),
            child: const Text('Open'),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      if (PlatformDetection.isPc) {
        await tester.tap(find.byIcon(Icons.chevron_right));
        await tester.tap(find.byIcon(Icons.chevron_right));
        await tester.tap(find.byIcon(Icons.chevron_left));
        await tester.pump();
        expect(find.text('6'), findsOneWidget);
      } else {
        expect(find.byIcon(Icons.chevron_right), findsNothing);
        expect(find.text('‹   5   ›'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(find.text('‹   6   ›'), findsOneWidget);
      }
      return value;
    }

    testWidgets('step a value by the remote on a TV', (tester) async {
      _asTv();
      expect(await step(tester), 6);
    }, variant: _android);

    testWidgets('step a value by its arrows on Windows', (tester) async {
      _asTv();
      expect(await step(tester), 6);
    }, variant: _windows);

    testWidgets('show a bar beside a long list on Windows', (tester) async {
      _asTv();
      await _pump(
        tester,
        PcScrollbar.everywhere(
          ListView(
            children: [
              for (var i = 0; i < 60; i++) SizedBox(height: 40, child: Text('$i')),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RawScrollbar), findsOneWidget);
    }, variant: _windows);

    testWidgets("keep a TV's words on a TV", (tester) async {
      _asTv();
      const text = 'The level this TV reports. Press OK to choose.';
      expect(pcWords(text), text);
    }, variant: _android);

    test("say a PC's words for a TV's", () {
      expect(forPc('Pick an avatar for this TV'), 'Pick an avatar for this PC');
      expect(
        forPc('Checks which HDR formats your TV supports.'),
        'Checks which HDR formats your screen supports.',
      );
      expect(
        forPc('OK tests again. Auto quality goes by the first number.'),
        'Click to test again. Auto quality goes by the first number.',
      );
    });
  });

  group('updates', () {
    test('come from the Windows release, by its name', () {
      final update = PcUpdates.read(_release())!;
      expect(update.version, '1.0.230');
      expect(update.sha256, 'abc');
      expect(
        '${update.downloadUri}',
        'https://github.com/Dj3mbe/EmbX/releases/download/windows-test/'
        'EmbX-Windows-Setup.exe',
      );
    });

    test('never take a TV release or a file from elsewhere', () {
      expect(PcUpdates.read(_release(file: 'EmbX-tv.apk')), isNull);
      expect(PcUpdates.read(_release(name: 'EmbX Lab')), isNull);
      final elsewhere = _release();
      ((elsewhere['assets'] as List).first as Map)['browser_download_url'] =
          'https://example.com/${PcUpdates.fileName}';
      expect(PcUpdates.read(elsewhere), isNull);
      expect(PcUpdates.releasePath, isNot(contains('latest')));
    });

    test('a test copy keeps to the tests', () {
      expect(PcUpdates.releasePath, endsWith('/releases/tags/windows-test'));
      expect(PcUpdates.read(_release(folder: 'embx-windows')), isNull);
    });

    test('a test copy says so after its version, and no other', () {
      expect(PcUpdates.versionLabel('1.0.230'), '1.0.230');
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      _asTv();
      expect(PcUpdates.versionLabel('1.0.230'), '1.0.230 Test');
      expect(
        PcUpdates.versionLabel('1.0.230', release: PcUpdates.forEveryone),
        '1.0.230',
      );
      debugDefaultTargetPlatformOverride = null;
    });

    test('a TV never reads the Windows release', () {
      final updater = File(
        'android/app/src/main/kotlin/com/bingekings/embx/androidtv/'
        'EmbxUpdater.kt',
      ).readAsStringSync();
      expect(updater, contains('releases/latest'));
      expect(updater, isNot(contains('windows')));
      expect(updater, isNot(contains('.exe')));
    });

    testWidgets('are not asked for here on a TV or a phone', (tester) async {
      expect(AppDistribution.supportsInAppUpdates, isFalse);
    }, variant: _android);

    final update = DesktopUpdateInfo(
      version: '1.0.230',
      downloadUri: Uri.parse('https://github.com/'),
      releaseNotesUrl: '',
    );

    testWidgets('install nothing after Later', (tester) async {
      _asTv();
      await _pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showPcUpdate(context, update),
            child: const Text('Check'),
          ),
        ),
      );
      await tester.tap(find.text('Check'));
      await tester.pumpAndSettle();
      expect(find.text('EmbX 1.0.230 is ready.'), findsOneWidget);
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(find.byType(PcUpdateCard), findsNothing);
    }, variant: _windows);

    testWidgets('say what went wrong and try again', (tester) async {
      _asTv();
      var tries = 0;
      File? installed;
      await _pump(
        tester,
        PcUpdateCard(
          update: update,
          download: (_, {required onProgress, required cancelled}) async {
            onProgress(0.42);
            if (++tries == 1) {
              throw const PcUpdateException("The download didn't arrive whole.");
            }
            return File('setup.exe');
          },
          install: (file) async => installed = file,
        ),
      );
      await tester.pump();
      expect(find.text('Update failed'), findsOneWidget);
      expect(find.text("The download didn't arrive whole."), findsOneWidget);
      expect(installed, isNull);
      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pump();
      expect(installed?.path, 'setup.exe');
      expect(find.text('EmbX opens again by itself.'), findsOneWidget);
    }, variant: _windows);
  });
}
