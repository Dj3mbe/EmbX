import 'dart:math' as math;

import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';

import '../tv/tv_player_chrome.dart';

/// The phone player's look: the TV's title, timeline and named buttons, with
/// play and the skips in the middle of the picture for thumbs.
abstract final class PhonePlayer {
  /// The margin a slider keeps at either end of its bar.
  static const seekInset = 14.0;
  static const _thumbRadius = 8.0;

  static bool isUpright(BuildContext context) =>
      MediaQuery.orientationOf(context) == Orientation.portrait;

  /// The controls' margin, clear of a notch when the phone is on its side.
  static double sideOf(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return math.max(
      isUpright(context) ? 20.0 : 32.0,
      math.max(padding.left, padding.right),
    );
  }

  static final seekBar = SliderThemeData(
    trackHeight: 4,
    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: _thumbRadius),
    overlayShape: const RoundSliderOverlayShape(overlayRadius: seekInset),
    activeTrackColor: TvPlayerChrome.paper,
    secondaryActiveTrackColor: Colors.white.withValues(alpha: 0.42),
    inactiveTrackColor: Colors.white.withValues(alpha: 0.24),
    thumbColor: Colors.white,
    overlayColor: Colors.white.withValues(alpha: 0.16),
  );

  static final time = TvPlayerType.time.copyWith(fontSize: 13.5);

  static const shade = [Color(0xDE000000), Color(0x00000000)];
}

/// Back, the title and [trailing] along the top.
class PhonePlayerTop extends StatelessWidget {
  const PhonePlayerTop({
    super.key,
    required this.title,
    required this.onBack,
    required this.backLabel,
    this.eyebrow,
    this.trailing,
  });

  final String? eyebrow;
  final String title;
  final VoidCallback onBack;
  final String backLabel;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final eyebrow = this.eyebrow;
    final side = PhonePlayer.sideOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        side,
        MediaQuery.paddingOf(context).top + 14,
        side,
        24,
      ),
      child: Row(
        children: [
          PhonePlayerDisc(
            icon: Icons.arrow_back,
            label: backLabel,
            size: 42,
            iconSize: 21,
            onTap: onBack,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (eyebrow != null)
                  Text(
                    eyebrow.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TvPlayerType.titleEyebrow.copyWith(
                      color: TvPlayerChrome.paper.withValues(alpha: 0.78),
                    ),
                  ),
                if (title.isNotEmpty)
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TvPlayerType.title.copyWith(
                      fontSize: 20,
                      height: 1.25,
                      letterSpacing: -0.2,
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ],
      ),
    );
  }
}

/// Skip back, play and skip forward.
class PhonePlayerTransport extends StatelessWidget {
  const PhonePlayerTransport({
    super.key,
    required this.playing,
    required this.playLabel,
    required this.onPlayPause,
    required this.skipBackIcon,
    required this.skipBackLabel,
    required this.onSkipBack,
    required this.skipForwardIcon,
    required this.skipForwardLabel,
    required this.onSkipForward,
    this.playFocus,
    this.docked = false,
  });

  final bool playing;
  final String playLabel;
  final VoidCallback onPlayPause;
  final IconData skipBackIcon;
  final String skipBackLabel;
  final VoidCallback onSkipBack;
  final IconData skipForwardIcon;
  final String skipForwardLabel;
  final VoidCallback onSkipForward;
  final FocusNode? playFocus;

  /// In the bottom row beside the named buttons, for whoever moved it there.
  final bool docked;

  @override
  Widget build(BuildContext context) {
    final skip = docked ? 44.0 : 58.0;
    final play = docked ? 44.0 : 76.0;
    final gap = SizedBox(width: docked ? 10 : 46);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PhonePlayerDisc(
          icon: skipBackIcon,
          label: skipBackLabel,
          size: skip,
          iconSize: docked ? 29 : 40,
          onTap: onSkipBack,
        ),
        gap,
        PhonePlayerDisc(
          icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
          label: playLabel,
          size: play,
          iconSize: docked ? 36 : 58,
          primary: true,
          focusNode: playFocus,
          onTap: onPlayPause,
        ),
        gap,
        PhonePlayerDisc(
          icon: skipForwardIcon,
          label: skipForwardLabel,
          size: skip,
          iconSize: docked ? 29 : 40,
          onTap: onSkipForward,
        ),
      ],
    );
  }
}

/// A round button over the picture. [primary] is play's, in Paper.
class PhonePlayerDisc extends StatelessWidget {
  const PhonePlayerDisc({
    super.key,
    required this.icon,
    required this.label,
    required this.size,
    required this.iconSize,
    required this.onTap,
    this.primary = false,
    this.focusNode,
  });

  final IconData icon;
  final String label;
  final double size;
  final double iconSize;
  final VoidCallback onTap;
  final bool primary;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => _PlayerButton(
    label: label,
    onTap: onTap,
    focusNode: focusNode,
    color: primary ? TvPlayerChrome.paper : TvPlayerChrome.buttonRest,
    ring: !primary,
    child: SizedBox.square(
      dimension: size,
      child: Icon(
        icon,
        size: iconSize,
        color: primary ? TvPlayerChrome.ink : TvPlayerChrome.paper,
      ),
    ),
  );
}

/// A named button along the bottom.
class PhonePlayerPill extends StatelessWidget {
  const PhonePlayerPill({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.onLongPress,
    this.narrow = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Gives up its own margins in a full row, so the label keeps its size.
  final bool narrow;

  @override
  Widget build(BuildContext context) => _PlayerButton(
    label: label,
    onTap: onTap,
    onLongPress: onLongPress,
    color: TvPlayerChrome.buttonRest,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 42),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: narrow
              ? 9
              : icon == null
              ? 13
              : 16,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 19, color: TvPlayerChrome.paper),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              maxLines: 1,
              style: TvPlayerType.buttonLabel.copyWith(
                fontSize: 14.5,
                color: TvPlayerChrome.paper,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// [leading] at one end of the bottom row and [trailing] at the other. They
/// shrink together where a narrow phone or large text leaves too little room.
class PhonePlayerRow extends StatelessWidget {
  const PhonePlayerRow({
    super.key,
    required this.leading,
    required this.trailing,
    this.gap = 9,
  });

  final List<Widget> leading;
  final List<Widget> trailing;
  final double gap;

  List<Widget> _spaced(List<Widget> buttons) => [
    for (final (i, button) in buttons.indexed) ...[
      if (i > 0) SizedBox(width: gap),
      button,
    ],
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => FittedBox(
      fit: BoxFit.scaleDown,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: constraints.maxWidth),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(mainAxisSize: MainAxisSize.min, children: _spaced(leading)),
            if (leading.isNotEmpty) SizedBox(width: gap),
            Row(mainAxisSize: MainAxisSize.min, children: _spaced(trailing)),
          ],
        ),
      ),
    ),
  );
}

class _PlayerButton extends StatelessWidget {
  const _PlayerButton({
    required this.label,
    required this.onTap,
    required this.color,
    required this.child,
    this.onLongPress,
    this.focusNode,
    this.ring = true,
  });

  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Color color;
  final Widget child;
  final FocusNode? focusNode;
  final bool ring;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    onLongPress: onLongPress,
    child: Material(
      color: color,
      shape: StadiumBorder(
        side: ring
            ? BorderSide(color: TvPlayerChrome.buttonRing)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        focusNode: focusNode,
        focusColor: AppColorScheme.accent.withValues(alpha: 0.4),
        onTap: onTap,
        onLongPress: onLongPress,
        child: child,
      ),
    ),
  );
}
