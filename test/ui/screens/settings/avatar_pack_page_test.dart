import 'package:embx/data/services/local_avatar.dart';
import 'package:embx/ui/screens/settings/avatar_pack_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the saved avatar stays beside the focused one', (tester) async {
    tester.view.physicalSize = const Size(1150, 647);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    LocalAvatar.current.value = bkAvatars.first;
    addTearDown(() => LocalAvatar.current.value = null);

    await tester.pumpWidget(const MaterialApp(home: AvatarPackPage()));
    await tester.pump();
    expect(find.text('Saved'), findsNWidgets(2));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Press OK to choose'), findsOneWidget);
  });
}
