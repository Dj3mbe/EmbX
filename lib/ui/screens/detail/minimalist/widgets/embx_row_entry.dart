import 'package:flutter/widgets.dart';

import '../../../../../util/focus/dpad_keys.dart';

/// Holds a page's rows, each an [EmbxRowEntry], so that Up and Down go from
/// one to the next.
class EmbxRows extends StatefulWidget {
  const EmbxRows({super.key, required this.child});

  final Widget child;

  @override
  State<EmbxRows> createState() => _EmbxRowsState();
}

class _EmbxRowsState extends State<EmbxRows> {
  final _rows = <_EmbxRowEntryState>{};

  /// The card to land on in the row right above or below [row], passing rows
  /// that have none.
  FocusNode? _nextTo(_EmbxRowEntryState row, {required bool up}) {
    final from = row._node.rect.top;
    double? nearest;
    FocusNode? card;
    for (final other in _rows) {
      final away = up
          ? from - other._node.rect.top
          : other._node.rect.top - from;
      if (away <= 0 || (nearest != null && away >= nearest)) continue;
      final landing = other._landing;
      if (landing == null) continue;
      nearest = away;
      card = landing;
    }
    return card;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Makes a row take focus the way BK's rows do: coming in from another row
/// lands on the card you last had in this row, or its first card, instead of
/// whichever card sits nearest on screen. Left and Right stop at the row's
/// ends, and inside [EmbxRows] Up and Down take the next row, however short.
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
  late final _EmbxRowsState? _rows = context
      .findAncestorStateOfType<_EmbxRowsState>();
  FocusNode? _last;
  bool _inside = false;

  /// The card focus comes in on, or null while the row has none.
  FocusNode? get _landing {
    final last = _last;
    if (last != null && last.ancestors.contains(_node)) return last;
    final entry = widget.entry;
    if (entry != null && entry.ancestors.contains(_node)) return entry;
    return _node.traversalDescendants.firstOrNull;
  }

  @override
  void initState() {
    super.initState();
    _rows?._rows.add(this);
    FocusManager.instance.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _rows?._rows.remove(this);
    FocusManager.instance.removeListener(_onFocusChange);
    _node.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    final focused = FocusManager.instance.primaryFocus;
    final inside = focused != null && focused.ancestors.contains(_node);
    if (inside && !_inside) {
      final target = _landing;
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
    if (!event.isActionable || !key.isDirectional) {
      return KeyEventResult.ignored;
    }
    final focused = FocusManager.instance.primaryFocus;
    if (focused == null || focused.context == null) {
      return KeyEventResult.ignored;
    }
    if (key.isUpKey || key.isDownKey) {
      return _leave(focused, up: key.isUpKey);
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

  /// Flutter first looks for a card straight above or below, which passes over
  /// a row too short to reach there.
  KeyEventResult _leave(FocusNode focused, {required bool up}) {
    final rows = _rows;
    if (rows == null) return KeyEventResult.ignored;
    final target = _lineInRow(focused, up: up) ?? rows._nextTo(this, up: up);
    if (target == null) return KeyEventResult.ignored;
    FocusTraversalPolicy.defaultTraversalRequestFocusCallback(
      target,
      alignmentPolicy: up
          ? ScrollPositionAlignmentPolicy.keepVisibleAtStart
          : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    return KeyEventResult.handled;
  }

  /// The nearest card on the row's own next line, for a row of two lists.
  FocusNode? _lineInRow(FocusNode focused, {required bool up}) {
    final from = focused.rect;
    FocusNode? nearest;
    for (final card in _node.traversalDescendants) {
      final center = card.rect.center;
      if (up ? center.dy > from.top : center.dy < from.bottom) continue;
      if (nearest == null ||
          (center - from.center).distanceSquared <
              (nearest.rect.center - from.center).distanceSquared) {
        nearest = card;
      }
    }
    return nearest;
  }

  static ScrollableState? _listOf(FocusNode card) =>
      Scrollable.maybeOf(card.context!, axis: Axis.horizontal);

  @override
  Widget build(BuildContext context) =>
      Focus(focusNode: _node, onKeyEvent: _onKey, child: widget.child);
}
