import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/ui/screens/playback/tv/tv_player_chrome.dart';
import 'package:embx/ui/widgets/playback/loading_animation_widget.dart';

void main() {
  testWidgets('covers the spinner and the controls\' shade', (tester) async {
    const screen = Size(1150, 647);
    tester.view
      ..physicalSize = screen
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    for (final size in LoadingAnimationSize.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Stack(children: [TvOverlayArea(spinnerSize: size.pixelSize)]),
        ),
      );
      final area = tester.getRect(find.byType(DecoratedBox).last);
      final spinner = Rect.fromCenter(
        center: screen.center(Offset.zero),
        width: size.pixelSize,
        height: size.pixelSize,
      );
      expect(area.expandToInclude(spinner), area, reason: size.name);
      expect(area.height, greaterThanOrEqualTo(TvPlayerChrome.scrimHeight));
      expect(area.bottom, screen.height);
    }
  });
}
