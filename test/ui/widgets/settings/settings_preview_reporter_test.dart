import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:embx/ui/widgets/settings/settings_preview_scope.dart';

void main() {
  testWidgets('the preview follows a tap and not a swipe', (tester) async {
    final controller = SettingsPreviewController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsPreviewScope(
          controller: controller,
          child: ListView(
            children: [
              for (var i = 0; i < 30; i++)
                SettingsPreviewReporter(
                  describe: () => SettingsPreviewEntry(title: 'Setting $i'),
                  child: SizedBox(height: 60, child: Text('Setting $i')),
                ),
            ],
          ),
        ),
      ),
    );

    await tester.drag(find.text('Setting 3'), const Offset(0, -90));
    await tester.pumpAndSettle();
    expect(controller.focused, isNull);

    await tester.tap(find.text('Setting 5'));
    await tester.pump(SettingsPreviewController.focusRest);
    expect(controller.focused?.title, 'Setting 5');
  });
}
