import 'dart:typed_data';

import 'package:embx/preference/preference_constants.dart';
import 'package:embx/ui/screens/home/home_backdrop.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:embx_design/embx_design.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// A maximized 1080p window, a laptop's, and one cut off partway through a
/// pixel at the picture's edges.
const _windows = [Size(1920, 1008), Size(1278, 672), Size(1001, 643)];

void main() {
  setUp(() => ThemeRegistry.setActiveById(ThemeRegistry.glassId));
  tearDown(() {
    ThemeRegistry.setActiveById(ThemeRegistry.embxId);
    PlatformDetection.setTvMode(false);
    GlassSettings.tier = GlassTier.solid;
  });

  for (final window in _windows) {
    Future<Uint8List> pixels(
      WidgetTester tester,
      TargetPlatform platform,
      Widget? picture,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
      PlatformDetection.setTvMode(true);
      tester.view.physicalSize = window;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: boundary,
            child: Stack(
              fit: StackFit.expand,
              children: [
                GlassBackdrop(key: ValueKey(GlassSettings.tier)),
                ColoredBox(color: AppColorScheme.background),
                if (picture != null) HomeBackdrop.cornerLayout(picture),
              ],
            ),
          ),
        ),
      );
      debugDefaultTargetPlatformOverride = null;
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(() async {
        final image = await render.toImage();
        final data = await image.toByteData();
        image.dispose();
        return data!.buffer.asUint8List();
      }))!;
    }

    const white = ColoredBox(color: Colors.white);

    testWidgets('fades as the TV\'s does at $window', (tester) async {
      GlassSettings.tier = GlassTier.sheen;
      final tv = await pixels(tester, TargetPlatform.android, white);
      final pc = await pixels(tester, TargetPlatform.windows, white);
      var most = 0;
      for (var i = 0; i < tv.length; i++) {
        final off = (tv[i] - pc[i]).abs();
        if (off > most) most = off;
      }
      expect(most, lessThan(10));
    });

    testWidgets('leaves no line on the full glass at $window', (tester) async {
      GlassSettings.tier = GlassTier.frost;
      final page = await pixels(tester, TargetPlatform.windows, null);
      final shown = await pixels(tester, TargetPlatform.windows, white);
      final width = window.width.toInt();
      List<int> at(Uint8List image, double x, double y, int dx, int dy) {
        final i =
            (((y * window.height).floor() + dy) * width +
                (x * width).floor() +
                dx) *
            4;
        return image.sublist(i, i + 3);
      }

      expect(at(shown, 0.95, 0.2, 0, 0).first, greaterThan(240));
      for (var i = -5; i <= 5; i++) {
        for (final (x, y, dx, dy) in [
          (0.36, 0.05, i, 0),
          (0.36, 0.35, i, 0),
          (0.36, 0.65, i, 0),
          (0.45, 0.7, 0, i),
          (0.7, 0.7, 0, i),
          (0.98, 0.7, 0, i),
        ]) {
          final before = at(page, x, y, dx, dy);
          final after = at(shown, x, y, dx, dy);
          for (var c = 0; c < 3; c++) {
            expect(
              (after[c] - before[c]).abs(),
              lessThan(9),
              reason: '$x, $y, $i px: page $before, with the picture $after',
            );
          }
        }
      }
    });
  }
}
