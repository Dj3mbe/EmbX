import 'dart:async';

import 'package:flutter/material.dart';
import 'package:embx_design/embx_design.dart';

import '../embx_spinner.dart';
import '../settings/embx_settings_style.dart';

/// One short message over the player, such as the steps of finding a
/// subtitle. A newer message replaces the one showing in the same pill, so
/// a run of steps reads as one message changing.
@immutable
class PlayerNoticeMessage {
  const PlayerNoticeMessage(this.text, {this.busy = false});

  final String text;

  /// Shows the spinner: the step is still running.
  final bool busy;
}

abstract final class PlayerNotice {
  static final current = ValueNotifier<PlayerNoticeMessage?>(null);
  static Timer? _hide;

  /// A step still running. Stays until the next message or [clear].
  static PlayerNoticeMessage busy(String text) =>
      _show(PlayerNoticeMessage(text, busy: true));

  /// An outcome, shown for a few seconds and then faded out.
  static void done(String text) {
    _show(PlayerNoticeMessage(text));
    _hide = Timer(const Duration(seconds: 3), clear);
  }

  static PlayerNoticeMessage _show(PlayerNoticeMessage message) {
    _hide?.cancel();
    _hide = null;
    current.value = message;
    return message;
  }

  static void clear() {
    _hide?.cancel();
    _hide = null;
    current.value = null;
  }

  /// Clears [message] only if it is still the one showing, so a step that
  /// ends doesn't wipe a newer message from somewhere else.
  static void clearIf(PlayerNoticeMessage message) {
    if (identical(current.value, message)) clear();
  }
}

/// The pill [PlayerNotice] draws in: a small near-black capsule at the top
/// centre of the player, where its other panels open, with a spinner in the
/// theme's accent while a step runs. It fades in and out and keeps the last
/// text while fading.
class PlayerNoticePill extends StatefulWidget {
  const PlayerNoticePill({super.key, this.top = 24});

  final double top;

  @override
  State<PlayerNoticePill> createState() => _PlayerNoticePillState();
}

class _PlayerNoticePillState extends State<PlayerNoticePill> {
  PlayerNoticeMessage? _shown;

  @override
  void initState() {
    super.initState();
    _shown = PlayerNotice.current.value;
    PlayerNotice.current.addListener(_onMessage);
  }

  @override
  void dispose() {
    PlayerNotice.current.removeListener(_onMessage);
    super.dispose();
  }

  void _onMessage() {
    if (!mounted) return;
    final message = PlayerNotice.current.value;
    setState(() => _shown = message ?? _shown);
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    final visible = PlayerNotice.current.value != null;
    return Positioned(
      left: 0,
      right: 0,
      top: widget.top,
      child: IgnorePointer(
        child: Center(
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: const Duration(milliseconds: 220),
            onEnd: () {
              if (!visible && mounted) setState(() => _shown = null);
            },
            child: shown == null ? const SizedBox.shrink() : _pill(shown),
          ),
        ),
      ),
    );
  }

  Widget _pill(PlayerNoticeMessage message) => Container(
    constraints: const BoxConstraints(maxWidth: EmbxPanel.playerWidth),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
    decoration: EmbxPanel.decoration(
      radius: 999,
      color: EmbxPanel.playerFill,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (message.busy) ...[
          SizedBox.square(
            dimension: 18,
            child: EmbxSpinner(
              strokeWidth: 2.2,
            ),
          ),
          const SizedBox(width: 12),
        ],
        Flexible(
          child: Text(
            message.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: EmbxSettingsMetrics.text,
              fontSize: 17,
              height: 22 / 17,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}
