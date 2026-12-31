import 'package:embx/data/services/local_avatar.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/accent_preset.dart';
import 'package:embx/ui/screens/browse/library_bk_panels.dart';
import 'package:embx/ui/screens/browse/library_letter_rail.dart';
import 'package:embx/ui/screens/settings/avatar_pack_page.dart';
import 'package:embx/ui/theme/focus_foreground.dart';
import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Every named colour, white and silver from the custom grid, and an even
/// spread of what else a custom colour can be.
final _colors = <Color>{
  for (final preset in AccentPreset.values) ?preset.color,
  const Color(0xFFCDD2DB),
  for (var r = 0; r <= 255; r += 85)
    for (var g = 0; g <= 255; g += 85)
      for (var b = 0; b <= 255; b += 85) Color.fromARGB(255, r, g, b),
};

const _page = Color(0xFF0B0C10);

/// Checks [ink] on what [decoration] paints over a dark page.
void _expectReadable(Color ink, BoxDecoration decoration, String reason) {
  double on(Color fill) => contrastRatio(ink, Color.alphaBlend(fill, _page));
  final glass = AppColorScheme.selectedGlass;
  // Solid mid tones keep their white text, which is why they pass on less.
  expect(
    on(decoration.color!),
    greaterThanOrEqualTo(glass ? 4.5 : 2.3),
    reason: reason,
  );
  final shine = decoration.gradient;
  expect(shine, glass ? isNotNull : isNull, reason: reason);
  if (shine != null) {
    expect(on(shine.colors.first), greaterThanOrEqualTo(3), reason: reason);
    expect(shine.colors.last, decoration.color, reason: reason);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    AppColorScheme.selectedBase = null;
    AppColorScheme.selectedGlass = true;
    LocalAvatar.current.value = null;
  });

  /// Draws [child] in each colour, then hands [check] its name.
  Future<void> inEveryColor(
    WidgetTester tester,
    Widget Function() child,
    void Function(String name) check, {
    Future<void> Function()? ready,
  }) async {
    for (final glass in const [true, false]) {
      for (final color in _colors) {
        AppColorScheme.selectedGlass = glass;
        AppColorScheme.selectedBase = color;
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey((glass, color)),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: child(),
          ),
        );
        await tester.pump();
        await ready?.call();
        check('$color, glass $glass');
      }
    }
  }

  BoxDecoration around(WidgetTester tester, Finder child) =>
      tester
              .widget<Container>(
                find.ancestor(of: child, matching: find.byType(Container)).first,
              )
              .decoration!
          as BoxDecoration;

  testWidgets('the open page button', (tester) async {
    await inEveryColor(
      tester,
      () => Center(
        child: LibraryBkPill(
          label: 'Browse',
          selected: true,
          onTap: () {},
          onUp: () {},
          onDown: () {},
        ),
      ),
      (name) => _expectReadable(
        tester.widget<Text>(find.text('Browse')).style!.color!,
        around(tester, find.text('Browse')),
        name,
      ),
    );
  });

  testWidgets('the picked letter', (tester) async {
    // One each time: a node that is moved while focused doesn't report it again.
    late FocusNode node;
    await inEveryColor(
      tester,
      () => Align(
        alignment: Alignment.topRight,
        child: SizedBox(
          width: LibraryLetterRail.width,
          child: LibraryLetterRail(
            focusNode: node = FocusNode(),
            selected: 'B',
            onSelect: (_) {},
            onExit: () {},
          ),
        ),
      ),
      (name) => _expectReadable(
        tester.widget<Text>(find.text('B')).style!.color!,
        around(tester, find.text('B')),
        name,
      ),
      ready: () async {
        addTearDown(node.dispose);
        node.requestFocus();
        await tester.pump();
        await tester.pump();
      },
    );
  });

  testWidgets('the tick on the saved avatar', (tester) async {
    tester.view.physicalSize = const Size(1150, 647);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    LocalAvatar.current.value = bkAvatars.first;
    final tick = find.byIcon(Icons.check).first;
    await inEveryColor(tester, () => const AvatarPackPage(), (name) {
      _expectReadable(
        tester.widget<Icon>(tick).color!,
        around(tester, tick),
        name,
      );
      // Nothing of the avatar shows through behind it.
      final discs = tester
          .widgetList<DecoratedBox>(
            find.ancestor(of: tick, matching: find.byType(DecoratedBox)),
          )
          .map((box) => box.decoration)
          .whereType<BoxDecoration>();
      expect(
        discs.any((d) => d.color == _page && d.shape == BoxShape.circle),
        isTrue,
        reason: name,
      );
    });
  });
}
