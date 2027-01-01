import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';

import '../../../widgets/pc_pointed.dart';
import 'tv_player_chrome.dart';

/// What the TV's player controls gain in a window on Windows: a volume bar, a
/// way back at the top, and the time under the mouse on the timeline.

/// The speaker, which a click mutes, and a bar that takes a click or a drag.
class PcVolumeControl extends StatefulWidget {
  const PcVolumeControl({
    super.key,
    required this.volume,
    required this.onChanged,
    required this.onToggleMute,
    this.showBar = true,
  });

  /// From 0 to 1.
  final double volume;
  final ValueChanged<double> onChanged;
  final VoidCallback onToggleMute;

  /// Off where the window has no room for the bar beside the speaker.
  final bool showBar;

  static const barWidth = 105.0;

  @override
  State<PcVolumeControl> createState() => _PcVolumeControlState();
}

class _PcVolumeControlState extends State<PcVolumeControl> {
  static const _thumb = 15.0;

  bool _over = false;

  void _set(double x) =>
      widget.onChanged((x / PcVolumeControl.barWidth).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final volume = widget.volume.clamp(0.0, 1.0);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _over = true),
      onExit: (_) => setState(() => _over = false),
      child: SizedBox(
        height: TvPlayerChrome.buttonSize,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onToggleMute,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 14,
                ),
                child: Icon(
                  volume <= 0
                      ? Icons.volume_off_rounded
                      : volume < 0.5
                      ? Icons.volume_down_rounded
                      : Icons.volume_up_rounded,
                  size: 24,
                  color: TvPlayerChrome.paper,
                ),
              ),
            ),
            if (widget.showBar)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) => _set(details.localPosition.dx),
                onHorizontalDragUpdate: (details) =>
                    _set(details.localPosition.dx),
                child: SizedBox(
                  width: PcVolumeControl.barWidth,
                  height: TvPlayerChrome.buttonSize,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.centerLeft,
                    children: [
                      _line(
                        PcVolumeControl.barWidth,
                        Colors.white.withValues(alpha: 0.32),
                      ),
                      _line(
                        PcVolumeControl.barWidth * volume,
                        TvPlayerChrome.paper,
                      ),
                      Positioned(
                        left: PcVolumeControl.barWidth * volume - _thumb / 2,
                        child: Container(
                          width: _thumb,
                          height: _thumb,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            boxShadow: _over
                                ? const [
                                    BoxShadow(
                                      color: Color(0x66000000),
                                      blurRadius: 8,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static Widget _line(double width, Color color) => Container(
    width: width,
    height: 4.8,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(2.4),
    ),
  );
}

/// The round arrow at the top left, over a shade that keeps it readable.
class PcPlayerBack extends StatelessWidget {
  const PcPlayerBack({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  static const _size = 40.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 120,
    child: Stack(
      children: [
        const Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x8C000000), Colors.transparent],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 24,
          top: 18,
          child: PcPointed.wrap(
            false,
            (lit) => GestureDetector(
              onTap: onPressed,
              child: Semantics(
                button: true,
                label: label,
                child: Container(
                  width: _size,
                  height: _size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: lit
                        ? TvPlayerChrome.paper
                        : TvPlayerChrome.buttonRest,
                    border: AccentRing.all(
                      color: lit
                          ? AppColorScheme.accent
                          : TvPlayerChrome.buttonRing,
                      width: lit ? 2 : 1.2,
                    ),
                  ),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    size: 22,
                    color: lit ? TvPlayerChrome.ink : TvPlayerChrome.paper,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// The time under the mouse, for a video the server has no pictures of.
class PcTimelineTime extends StatelessWidget {
  const PcTimelineTime({super.key, required this.time, required this.at});

  final String time;

  /// Where along the timeline, from 0 to 1.
  final double at;

  static const _width = 84.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      return Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: EdgeInsets.only(
            left: (at * width - _width / 2).clamp(0.0, width - _width),
          ),
          child: Container(
            width: _width,
            padding: const EdgeInsets.symmetric(vertical: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: TvPlayerChrome.smoke,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(time, style: TvPlayerType.time),
          ),
        ),
      );
    },
  );
}
