import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:embx_design/embx_design.dart';

import '../../../../playback/dolby_vision_notice.dart';
import '../../../../util/focus/dpad_keys.dart';
import '../../../widgets/settings/embx_settings_style.dart';
import 'tv_player_chrome.dart';

/// The pill the player shows when a Dolby Vision title plays as HDR10: the
/// badge, what can't show Dolby Vision, and a Remember switch that stops it
/// coming back. Part of the player like [TvPlayerOffer], at the top centre.
/// Its switch takes focus; OK flips it and closes the pill, Back closes it.
class TvDolbyVisionNotice extends StatelessWidget {
  const TvDolbyVisionNotice({
    super.key,
    required this.cause,
    required this.remember,
    required this.focusNode,
    required this.onToggle,
  });

  final DolbyVisionNoticeCause cause;
  final bool remember;
  final FocusNode focusNode;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    top: 24,
    child: Center(
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 6, 6),
        decoration: TvPlayerChrome.panel(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              height: 34,
              child: FittedBox(child: DolbyVisionBadge()),
            ),
            const SizedBox(width: 14),
            Text(
              cause == DolbyVisionNoticeCause.device
                  ? "This device can't play it, showing HDR10"
                  : "Your TV can't show it, showing HDR10",
              style: TvPlayerType.rowDetail.copyWith(
                color: TvPlayerChrome.paper,
              ),
            ),
            const SizedBox(width: 16),
            _RememberSwitch(
              on: remember,
              focusNode: focusNode,
              onToggle: onToggle,
            ),
          ],
        ),
      ),
    ),
  );
}

/// EmbX's own Dolby Vision badge, not Dolby's mark: a dark plate with a
/// spectrum edge, a lens, and DOLBY over VISION.
class DolbyVisionBadge extends StatelessWidget {
  const DolbyVisionBadge({super.key});

  static const _spectrum = [
    Color(0xFF40C4FF),
    Color(0xFF7A5CFF),
    Color(0xFFE848BE),
    Color(0xFFFFAA3C),
  ];

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(1.5),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(13),
      gradient: const LinearGradient(colors: _spectrum),
    ),
    child: Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0E0F12),
        borderRadius: BorderRadius.circular(11.5),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Lens(),
          SizedBox(width: 11),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'DOLBY',
                style: TextStyle(
                  color: Color(0x99EDEDED),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 4,
                  height: 1.1,
                ),
              ),
              Text(
                'VISION',
                style: TextStyle(
                  color: TvPlayerChrome.paper,
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2.8,
                  height: 1.05,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _Lens extends StatelessWidget {
  const _Lens();

  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 32,
    padding: const EdgeInsets.all(4.5),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: TvPlayerChrome.paper, width: 2),
    ),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: DolbyVisionBadge._spectrum,
        ),
      ),
      child: Align(
        alignment: const Alignment(-0.45, -0.45),
        child: Container(
          width: 5,
          height: 5,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
          ),
        ),
      ),
    ),
  );
}

/// "Remember" drawn as a Settings switch row: a faint capsule at rest, the
/// white platter with the accent outline when focused, BK's green switch.
/// Arrow keys stay here, as on the player's offer card; anything else
/// reaches the player.
class _RememberSwitch extends StatefulWidget {
  const _RememberSwitch({
    required this.on,
    required this.focusNode,
    required this.onToggle,
  });

  final bool on;
  final FocusNode focusNode;
  final VoidCallback onToggle;

  @override
  State<_RememberSwitch> createState() => _RememberSwitchState();
}

class _RememberSwitchState extends State<_RememberSwitch> {
  bool _focused = false;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    final arrow =
        key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown;
    if (!arrow && !key.isSelectKey) return KeyEventResult.ignored;
    if (event is KeyDownEvent && key.isSelectKey) widget.onToggle();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: widget.focusNode,
      onFocusChange: (focused) => setState(() => _focused = focused),
      onKeyEvent: _onKey,
      child: GestureDetector(
        onTap: widget.onToggle,
        child: Container(
          height: TvPlayerChrome.rowHeight,
          padding: const EdgeInsets.fromLTRB(14, 0, 8, 0),
          decoration: BoxDecoration(
            color: _focused
                ? EmbxSettingsMetrics.focusedFill
                : EmbxSettingsMetrics.restingFill,
            borderRadius: BorderRadius.circular(EmbxSettingsMetrics.rowHeight),
            border: AccentRing.all(
              color: _focused
                  ? AppColorScheme.accent
                  : EmbxSettingsMetrics.hairline,
              width: _focused ? 2 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Remember',
                style: TextStyle(
                  fontSize: EmbxSettingsMetrics.textSize,
                  height: 1.25,
                  color: _focused
                      ? EmbxSettingsMetrics.focusedText
                      : EmbxSettingsMetrics.text,
                ),
              ),
              const SizedBox(width: 12),
              EmbxSwitch(value: widget.on, focused: _focused),
            ],
          ),
        ),
      ),
    );
  }
}
