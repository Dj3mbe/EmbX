import 'package:custom_tv_text_field/custom_tv_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pages treat Enter, Space and Backspace as OK and Back. On a desktop they
/// have to reach the text instead.
void main() {
  Future<(TextEditingController, List<LogicalKeyboardKey>)> open(
    WidgetTester tester,
  ) async {
    final field = GlobalKey<CustomTVTextFieldState>();
    final controller = TextEditingController(text: 'embx');
    final page = <LogicalKeyboardKey>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Focus(
            onKeyEvent: (_, event) {
              if (event is KeyDownEvent) page.add(event.logicalKey);
              return KeyEventResult.handled;
            },
            child: CustomTVTextField(
              key: field,
              controller: controller,
              keyboardStyle: KeyboardStyle.native,
            ),
          ),
        ),
      ),
    );
    field.currentState!.openKeyboard();
    // Focus is asked for over two frames and once more after 48 ms.
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    controller.selection = const TextSelection.collapsed(offset: 4);
    await tester.pump();
    return (controller, page);
  }

  testWidgets(
    'backspace deletes and the page never sees the typing keys',
    (tester) async {
      final (controller, page) = await open(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);

      expect(controller.text, 'emb');
      expect(page, isEmpty);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'a TV page still gets them',
    (tester) async {
      final (controller, page) = await open(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);

      expect(controller.text, 'embx');
      expect(page, [LogicalKeyboardKey.backspace]);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
