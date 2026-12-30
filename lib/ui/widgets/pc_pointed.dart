import 'package:flutter/material.dart';

import '../../util/focus/input_mode_tracker.dart';
import '../../util/platform_detection.dart';

/// A control whose highlight follows the mouse while one is in use on Windows,
/// and goes back to the focused one as soon as a key is pressed.
class PcPointed extends StatefulWidget {
  const PcPointed._({
    required this.focused,
    required this.enabled,
    required this.onPointed,
    required this.builder,
  });

  /// [builder] with whether to draw the highlight. Everywhere but in a window
  /// on Windows that's [focused], with nothing added around it.
  static Widget wrap(
    bool focused,
    Widget Function(bool lit) builder, {
    bool enabled = true,
    ValueChanged<bool>? onPointed,
  }) => PlatformDetection.isPc
      ? PcPointed._(
          focused: focused,
          enabled: enabled,
          onPointed: onPointed,
          builder: builder,
        )
      : builder(focused);

  final bool focused;

  /// Off for something a click does nothing on.
  final bool enabled;
  final ValueChanged<bool>? onPointed;
  final Widget Function(bool lit) builder;

  @override
  State<PcPointed> createState() => _PcPointedState();
}

class _PcPointedState extends State<PcPointed> {
  bool _hovered = false;

  void _set(bool hovered) {
    setState(() => _hovered = hovered);
    widget.onPointed?.call(hovered);
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: widget.enabled ? SystemMouseCursors.click : MouseCursor.defer,
    onEnter: (_) => _set(true),
    onExit: (_) => _set(false),
    child: widget.builder(
      InputModeTracker.pointerIsLive(context)
          ? _hovered && widget.enabled
          : widget.focused,
    ),
  );
}
