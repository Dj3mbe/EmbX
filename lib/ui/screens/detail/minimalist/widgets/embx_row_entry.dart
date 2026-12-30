import 'package:flutter/widgets.dart';

import '../../../../../util/focus/dpad_keys.dart';

/// Makes a row take focus the way BK's rows do: coming in from another row
/// lands on the card you last had in this row, or its first card, instead of
/// whichever card sits nearest on screen. Left and Right stop at the row's
/// ends.
class EmbxRowEntry extends StatefulWidget {
  const EmbxRowEntry({super.key, required this.child, this.entry});

  final Widget child;
  final FocusNode? entry;

  @override
  State<EmbxRowEntry> createState() => _EmbxRowEntryState();
}

class _EmbxRowEntryState extends State<EmbxRowEntry> {
  final _node = FocusNode(
    debugLabel: 'embx row',
    canRequestFocus: false,
    skipTraversal: true,
  );
  FocusNode? _last;
  bool _inside = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocusChange);
    _node.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    final focused = FocusManager.instance.primaryFocus;
    final inside = focused != null && focused.ancestors.contains(_node);
    if (inside && !_inside) {
      final last = _last;
      final entry = widget.entry;
      final target = last != null && last.ancestors.contains(_node)
          ? last
          : entry != null && entry.ancestors.contains(_node)
          ? entry
          : _node.traversalDescendants.firstOrNull;
      if (target != null && target != focused) {
        _inside = true;
        target.requestFocus();
        return;
      }
    }
    if (inside) _last = focused;
    _inside = inside;
  }

  /// Off a row's last card, Flutter takes any card further along on the page,
  /// so a press with nothing left in that direction ends here.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (!event.isActionable || !(key.isLeftKey || key.isRightKey)) {
      return KeyEventResult.ignored;
    }
    final focused = FocusManager.instance.primaryFocus;
    if (focused == null || focused.context == null) {
      return KeyEventResult.ignored;
    }
    final from = focused.rect;
    final list = _listOf(focused);
    final hasNext = node.traversalDescendants.any(
      (card) =>
          _listOf(card) == list &&
          (key.isRightKey
              ? card.rect.center.dx >= from.right
              : card.rect.center.dx <= from.left),
    );
    return hasNext ? KeyEventResult.ignored : KeyEventResult.handled;
  }

  static ScrollableState? _listOf(FocusNode card) =>
      Scrollable.maybeOf(card.context!, axis: Axis.horizontal);

  @override
  Widget build(BuildContext context) =>
      Focus(focusNode: _node, onKeyEvent: _onKey, child: widget.child);
}
