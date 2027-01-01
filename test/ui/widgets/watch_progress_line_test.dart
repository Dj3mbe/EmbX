import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/widgets/watch_progress_line.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() {
    PlatformDetection.setTvMode(false);
    return GetIt.instance.reset();
  });

  testWidgets("a card's progress follows the rainbow switch", (tester) async {
    PlatformDetection.setTvMode(true);
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    final prefs = UserPreferences(store);
    GetIt.instance.registerSingleton<UserPreferences>(prefs);
    await tester.pumpWidget(
      const MaterialApp(
        home: Align(
          child: SizedBox(
            width: 200,
            child: WatchProgressLine(value: 0.4, background: Colors.black),
          ),
        ),
      ),
    );
    final rainbow = find.byWidgetPredicate(
      (widget) =>
          widget is DecoratedBox &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).gradient == rainbowBarGradient,
    );
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(rainbow, findsNothing);

    await prefs.set(UserPreferences.rainbowProgressBar, true);
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(tester.getSize(rainbow), const Size(80, 4));

    await prefs.set(UserPreferences.rainbowProgressBar, false);
    await tester.pump();
    expect(rainbow, findsNothing);
  });
}
