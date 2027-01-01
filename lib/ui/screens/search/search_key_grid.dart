import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:embx_design/embx_design.dart';

import '../../../l10n/app_localizations.dart';
import '../../../util/focus/dpad_keys.dart';
import '../../../util/tv_ui_scale.dart';

/// The letters beside a TV's search results, so typing never covers them. One
/// focus stop that keeps its own cursor: moving along it redraws the keys and
/// nothing else.
class SearchKeyGrid extends StatefulWidget {
  const SearchKeyGrid({
    super.key,
    required this.focusNode,
    required this.onCharacter,
    required this.onDelete,
    required this.onClear,
    required this.onUp,
    required this.onDown,
    required this.onLeft,
    required this.onRight,
  });

  final FocusNode focusNode;
  final ValueChanged<String> onCharacter;
  final VoidCallback onDelete;
  final VoidCallback onClear;

  /// Up from the top row, with whether it left from the last column.
  final ValueChanged<bool> onUp;

  /// Down from the bottom row, with whether it left from Clear.
  final ValueChanged<bool> onDown;
  final VoidCallback onLeft;
  final VoidCallback onRight;

  @override
  State<SearchKeyGrid> createState() => _SearchKeyGridState();
}

class _SearchKeyGridState extends State<SearchKeyGrid> {
  static const _characters = 'abcdefghijklmnopqrstuvwxyz1234567890';
  static const _columns = 6;

  /// Space, delete and clear sit under the letters, two columns wide each.
  static const _actionRow = _characters.length ~/ _columns;
  static const _actionSpan = 2;

  int _row = 0;
  int _column = 0;
  bool _focused = false;

  void _moveTo(int row, int column) => setState(() {
    _row = row;
    _column = column;
  });

  void _press(int row, int column) {
    if (row < _actionRow) {
      widget.onCharacter(_characters[row * _columns + column]);
      return;
    }
    switch (column ~/ _actionSpan) {
      case 0:
        widget.onCharacter(' ');
      case 1:
        widget.onDelete();
      default:
        widget.onClear();
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!event.isActionable) return KeyEventResult.ignored;
    final key = event.logicalKey;
    // A connected keyboard types straight into the field.
    if (key == LogicalKeyboardKey.backspace) {
      widget.onDelete();
      return KeyEventResult.handled;
    }
    final typed = event.character;
    if (typed != null && typed.length == 1 && typed.codeUnitAt(0) >= 0x20) {
      widget.onCharacter(typed);
      return KeyEventResult.handled;
    }
    if (key.isSelectKey) {
      final deletes = _row == _actionRow && _column ~/ _actionSpan == 1;
      // Holding OK repeats delete only.
      if (event is KeyDownEvent || deletes) _press(_row, _column);
      return KeyEventResult.handled;
    }
    final span = _row == _actionRow ? _actionSpan : 1;
    final start = _column - _column % span;
    if (key.isUpKey) {
      if (_row > 0) {
        _moveTo(_row - 1, _column);
      } else if (event is KeyDownEvent) {
        widget.onUp(_column == _columns - 1);
      }
    } else if (key.isDownKey) {
      if (_row < _actionRow) {
        _moveTo(_row + 1, _column);
      } else if (event is KeyDownEvent) {
        widget.onDown(_column ~/ _actionSpan == 2);
      }
    } else if (key.isLeftKey) {
      if (start > 0) {
        _moveTo(_row, start - 1);
      } else if (event is KeyDownEvent) {
        widget.onLeft();
      }
    } else if (key.isRightKey) {
      if (start + span < _columns) {
        _moveTo(_row, start + span);
      } else if (event is KeyDownEvent) {
        widget.onRight();
      }
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  Widget _key(int row, int column, String label) {
    final span = row == _actionRow ? _actionSpan : 1;
    final current =
        _focused && row == _row && column == _column - _column % span;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          widget.focusNode.requestFocus();
          _moveTo(row, column);
          _press(row, column);
        },
        child: Container(
          height: tvPx(66),
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: tvPx(8)),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: current ? 0.16 : 0.08),
            borderRadius: BorderRadius.circular(tvPx(12)),
            border: AccentRing.all(
              color: current ? AppColorScheme.accent : Colors.transparent,
              width: tvPx(4),
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColorScheme.onSurface,
              fontSize: tvPx(row == _actionRow ? 25 : 30),
              fontWeight: FontWeight.w500,
              height: 1.1,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final actions = [l10n.keyboardSpace, l10n.delete, l10n.clear];
    final gap = tvPx(10);
    return Focus(
      focusNode: widget.focusNode,
      onFocusChange: (focused) => setState(() => _focused = focused),
      onKeyEvent: _onKey,
      child: RepaintBoundary(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: gap,
          children: [
            for (var row = 0; row < _actionRow; row++)
              Row(
                spacing: gap,
                children: [
                  for (var column = 0; column < _columns; column++)
                    _key(row, column, _characters[row * _columns + column]),
                ],
              ),
            Row(
              spacing: gap,
              children: [
                for (var i = 0; i < actions.length; i++)
                  _key(_actionRow, i * _actionSpan, actions[i].toLowerCase()),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
