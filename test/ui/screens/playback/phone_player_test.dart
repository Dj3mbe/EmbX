import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/ui/screens/playback/phone/phone_player_controls.dart';
import 'package:embx/ui/screens/playback/phone/phone_player_menu.dart';
import 'package:embx/ui/screens/playback/tv/tv_player_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget body) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: Scaffold(backgroundColor: Colors.black, body: body),
);

void _screen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  group('the player menu on a phone', () {
    late TvPlayerMenuController controller;
    setUp(() => controller = TvPlayerMenuController());

    Future<void> open(
      WidgetTester tester,
      Size size,
      TvMenuPageBuilder page,
    ) async {
      _screen(tester, size);
      controller.open(page);
      await tester.pumpWidget(
        _app(
          PhonePlayerMenu(
            controller: controller,
            title: 'Subtitles',
            onClose: () {},
          ),
        ),
      );
    }

    List<TvMenuSection> tracks(int count, int current, List<int> picked) => [
      TvMenuSection(
        items: [
          for (var i = 0; i < count; i++)
            TvMenuItem(
              label: 'Track $i',
              checked: i == current,
              chevron: false,
              onSelect: () => picked.add(i),
            ),
        ],
      ),
    ];

    for (final (name, size) in [
      ('on its side', const Size(832, 384)),
      ('upright', const Size(384, 832)),
      ('on a tablet', const Size(1280, 800)),
    ]) {
      testWidgets('opens at the current track $name', (tester) async {
        final picked = <int>[];
        await open(tester, size, () => tracks(40, 30, picked));

        final row = tester.getRect(find.text('Track 30'));
        final screen = Offset.zero & size;
        expect(screen.contains(row.topLeft), isTrue);
        expect(screen.contains(row.bottomRight), isTrue);

        await tester.tap(find.text('Track 30'));
        expect(picked, [30]);
      });
    }

    testWidgets('comes back to a page where it was left', (tester) async {
      List<TvMenuSection> page() => [
        TvMenuSection(
          header: 'Appearance',
          items: [
            for (var i = 0; i < 30; i++)
              TvMenuItem(
                label: 'Row $i',
                onSelect: () => controller.pushPicker(
                  TvMenuPicker(
                    title: 'Choices $i',
                    options: const [TvMenuOption('One'), TvMenuOption('Two')],
                    closesMenu: false,
                    onChosen: (_) {},
                  ),
                ),
              ),
          ],
        ),
      ];
      await open(tester, const Size(832, 384), page);
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      final row = find.textContaining('Row').at(2);
      final label = tester.widget<Text>(row).data!;
      final at = tester.getTopLeft(row);

      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.text('One'), findsOneWidget);
      await tester.tap(find.text('One'));
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(find.text(label)), at);
    });

    testWidgets('lines the values up at the end of the rows', (tester) async {
      await open(
        tester,
        const Size(832, 384),
        () => [
          TvMenuSection(
            items: [
              for (final (label, value) in const [
                ('Speed', 'Normal'),
                ('A much longer name for a row', 'Off'),
              ])
                TvMenuItem(label: label, value: value, onSelect: () {}),
            ],
          ),
        ],
      );
      expect(
        tester.getTopRight(find.text('Normal')).dx,
        tester.getTopRight(find.text('Off')).dx,
      );
    });

    testWidgets('closes on a tap beside it, not on it', (tester) async {
      _screen(tester, const Size(832, 384));
      var closed = 0;
      controller.open(() => tracks(12, 0, []));
      await tester.pumpWidget(
        _app(
          PhonePlayerMenu(
            controller: controller,
            title: 'Subtitles',
            onClose: () => closed++,
          ),
        ),
      );
      await tester.tap(find.text('Subtitles'));
      expect(closed, 0);
      await tester.tapAt(const Offset(80, 200));
      expect(closed, 1);
    });
  });

  testWidgets('Next leaves the named buttons nearly their size upright', (
    tester,
  ) async {
    _screen(tester, const Size(411, 891));
    PhonePlayerPill pill(String label) =>
        PhonePlayerPill(label: label, narrow: true, onTap: () {});
    await tester.pumpWidget(
      _app(
        Center(
          child: SizedBox(
            width: 371,
            child: PhonePlayerRow(
              gap: 6,
              leading: [
                pill('Episodes'),
                PhonePlayerDisc(
                  icon: Icons.skip_next_rounded,
                  label: 'Next',
                  size: 42,
                  iconSize: 25,
                  onTap: () {},
                ),
              ],
              trailing: [pill('Audio'), pill('Subtitles'), pill('Playback')],
            ),
          ),
        ),
      ),
    );
    final episodes = tester.getRect(find.byType(PhonePlayerPill).first);
    final next = tester.getRect(find.byIcon(Icons.skip_next_rounded));
    expect(next.left, greaterThan(episodes.right));
    expect(
      tester.getRect(find.byType(PhonePlayerPill).last).right,
      moreOrLessEquals(391, epsilon: 0.5),
    );
  });

  testWidgets('the named buttons fit a narrow phone and large text', (
    tester,
  ) async {
    _screen(tester, const Size(320, 640));
    await tester.pumpWidget(
      _app(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2),
          ),
          child: Center(
            child: PhonePlayerRow(
              leading: [PhonePlayerPill(label: 'Episodes', onTap: () {})],
              trailing: [
                PhonePlayerPill(label: 'Audio', onTap: () {}),
                PhonePlayerPill(label: 'Subtitles', onTap: () {}),
                PhonePlayerPill(label: 'Playback', onTap: () {}),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text('Playback')).right, lessThan(320));
  });
}
