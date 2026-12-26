import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/ui/screens/search/search_key_grid.dart';
import 'package:embx/ui/screens/search/search_recent_row.dart';
import 'package:embx/util/tv_ui_scale.dart';

Widget _page(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: tvPx(520), height: 500, child: child),
    ),
  ),
);

void main() {
  Future<void> press(WidgetTester tester, List<LogicalKeyboardKey> keys) async {
    for (final key in keys) {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }
  }

  const up = LogicalKeyboardKey.arrowUp;
  const down = LogicalKeyboardKey.arrowDown;
  const left = LogicalKeyboardKey.arrowLeft;
  const right = LogicalKeyboardKey.arrowRight;
  const ok = LogicalKeyboardKey.select;

  testWidgets('types, deletes, clears, and leaves on every side', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final log = <String>[];
    await tester.pumpWidget(
      _page(
        SearchKeyGrid(
          focusNode: node,
          onCharacter: log.add,
          onDelete: () => log.add('delete'),
          onClear: () => log.add('clear'),
          onUp: (fromLastColumn) => log.add('up $fromLastColumn'),
          onDown: (fromClear) => log.add('down $fromClear'),
          onLeft: () => log.add('left'),
          onRight: () => log.add('right'),
        ),
      ),
    );
    node.requestFocus();
    await tester.pump();

    await press(tester, [ok, left, up, right, right, ok, down, ok]);
    expect(log, ['a', 'left', 'up false', 'c', 'i']);
    log.clear();

    await press(tester, [right, right, right, right, up, up]);
    expect(log, ['right', 'up true']);
    log.clear();

    // Under the last column is Clear, then Delete and Space beside it.
    await press(tester, [for (var i = 0; i < 6; i++) down, ok]);
    await press(tester, [left, ok, left, ok, left, down]);
    expect(log, ['clear', 'delete', ' ', 'left', 'down false']);
    log.clear();

    await press(tester, [right, right, down]);
    expect(log, ['down true']);
  });

  testWidgets('recent searches wrap, and Up from the top line leaves', (
    tester,
  ) async {
    final newest = FocusNode();
    final clear = FocusNode();
    addTearDown(newest.dispose);
    addTearDown(clear.dispose);
    final log = <String>[];
    await tester.pumpWidget(
      _page(
        SearchRecentWrap(
          queries: const ['harbor at night', 'cold lantern', 'low orbit'],
          newestFocusNode: newest,
          clearFocusNode: clear,
          onSelect: log.add,
          onClearAll: () => log.add('clear all'),
          onUp: () => log.add('up'),
          onLeft: () => log.add('left'),
          onRight: () => log.add('right'),
        ),
      ),
    );
    newest.requestFocus();
    await tester.pump();

    await press(tester, [ok, left, up]);
    expect(log, ['harbor at night', 'left', 'up']);
    log.clear();

    // The end of the first line leads up to Clear all, and on to the results.
    for (var i = 0; i < 4 && log.isEmpty; i++) {
      await press(tester, [right]);
    }
    expect(log, ['right']);
    log.clear();
    await press(tester, [ok, down, ok]);
    expect(log, ['clear all', 'harbor at night']);
    log.clear();

    // Down stops on the last line.
    await press(tester, [down, down, down, down, ok]);
    expect(log.single, isNot('harbor at night'));
  });
}
