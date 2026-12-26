import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:playback_core/playback_core.dart';

/// Shows the player's spinner by BK's rules (PlayerSpinnerVisibility.kt): once
/// a load or stall has run [showDelay], then for at least [minVisible], and
/// through a start until its first picture.
class PlayerSpinnerGate extends StatefulWidget {
  const PlayerSpinnerGate({
    super.key,
    required this.phase,
    required this.buffering,
    this.picture,
    required this.child,
  });

  static const showDelay = Duration(milliseconds: 500);
  static const minVisible = Duration(milliseconds: 500);

  final PlaybackBringupPhase phase;
  final bool buffering;

  /// Whether the video has drawn a picture, on players that say so.
  final ValueListenable<bool>? picture;
  final Widget child;

  @override
  State<PlayerSpinnerGate> createState() => _PlayerSpinnerGateState();
}

class _PlayerSpinnerGateState extends State<PlayerSpinnerGate> {
  bool _visible = false;

  /// Set by a start and cleared by its picture, so a player that stops later
  /// and drops its picture isn't taken for one still loading.
  bool _awaitsPicture = false;
  Timer? _delay;
  Timer? _hold;

  @override
  void initState() {
    super.initState();
    widget.picture?.addListener(_onPicture);
    _update();
  }

  @override
  void didUpdateWidget(PlayerSpinnerGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.picture != widget.picture) {
      oldWidget.picture?.removeListener(_onPicture);
      widget.picture?.addListener(_onPicture);
    }
    _update();
  }

  @override
  void dispose() {
    widget.picture?.removeListener(_onPicture);
    _delay?.cancel();
    _hold?.cancel();
    super.dispose();
  }

  void _onPicture() => setState(_update);

  void _update() {
    final starting = widget.phase.isInProgress;
    if (starting) {
      _awaitsPicture = true;
    } else if (widget.phase != PlaybackBringupPhase.ready ||
        (widget.picture?.value ?? true)) {
      _awaitsPicture = false;
    }

    if (starting || _awaitsPicture || widget.buffering) {
      if (!_visible) _delay ??= Timer(PlayerSpinnerGate.showDelay, _show);
      return;
    }
    _delay?.cancel();
    _delay = null;
    if (_hold == null) _visible = false;
  }

  void _show() {
    _delay = null;
    _hold = Timer(PlayerSpinnerGate.minVisible, () {
      _hold = null;
      setState(_update);
    });
    setState(() => _visible = true);
  }

  @override
  Widget build(BuildContext context) =>
      _visible ? widget.child : const SizedBox.shrink();
}
