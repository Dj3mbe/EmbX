import 'package:embx/data/services/local_avatar.dart';
import 'package:embx/ui/screens/settings/avatar_pack_page.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocalAvatar.current.value = bkAvatars.first;
  });
  tearDown(() => LocalAvatar.current.value = null);

  Future<void> open(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: AvatarPackPage()));
    await tester.pump();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  testWidgets('Left and Right turn it past either end, OK picks', (
    tester,
  ) async {
    await open(tester, const Size(1150, 647));
    expect(PlatformDetection.isTV, isFalse);
    expect(find.text('Saved'), findsOneWidget);

    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(find.text('Use This Avatar'), findsOneWidget);
    expect(LocalAvatar.current.value, bkAvatars.first);
    await press(tester, LogicalKeyboardKey.select);
    expect(LocalAvatar.current.value, bkAvatars.last);
    expect(find.text('Saved'), findsOneWidget);

    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.select);
    expect(LocalAvatar.current.value, bkAvatars[1]);
  });

  for (final size in const [
    Size(384, 740),
    Size(360, 560),
    Size(760, 260),
    Size(800, 1180),
  ]) {
    testWidgets('fits ${size.width} x ${size.height}, and a swipe turns it', (
      tester,
    ) async {
      await open(tester, size);
      expect(tester.takeException(), isNull);
      await tester.dragFrom(
        Offset(size.width / 2, size.height * 0.4),
        const Offset(-200, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Use This Avatar'), findsOneWidget);
      await tester.tap(find.text('Use This Avatar'));
      await tester.pumpAndSettle();
      expect(LocalAvatar.current.value, isNot(bkAvatars.first));
    });
  }
}
