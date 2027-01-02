import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:embx_design/embx_design.dart';

import '../pc_pointed.dart';

/// BK's skip pill on TV: a dark capsule whose fill creeps from the left as
/// its timer runs and lands full when it ends. It skips a segment, or after
/// an intro skipped by itself, carries "Intro skipped" over Watch Intro.
///
/// Dimmed until focused. Select runs [onSelect]; Back and the D-pad stay
/// with the player, as they do for the old capsule.
class TvSkipPill extends StatefulWidget {
  const TvSkipPill({
    super.key,
    required this.label,
    required this.onSelect,
    required this.bottomInset,
    this.caption,
    this.focusNode,
    this.fillDuration,
    this.fillElapsed = Duration.zero,
    this.rightInset = 38.4,
  });

  final String label;

  /// A line over the capsule, such as "Intro skipped".
  final String? caption;
  final VoidCallback onSelect;
  final FocusNode? focusNode;

  /// How long the fill takes from when the pill appears; none draws no fill,
  /// for a pill back with the controls after its timer ran out.
  final Duration? fillDuration;

  /// How much of that was over when the pill appeared.
  final Duration fillElapsed;

  /// Above the controls while they're up, else [restingInset]. The pill glides
  /// between the two.
  final double bottomInset;
  final double rightInset;

  /// BK's height over the bottom edge with the controls down.
  static const restingInset = 67.2;

  @override
  State<TvSkipPill> createState() => _TvSkipPillState();
}

class _TvSkipPillState extends State<TvSkipPill> {
  bool _focused = false;

  static const _move = Duration(milliseconds: 220);

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.select ||
            event.logicalKey == LogicalKeyboardKey.enter)) {
      widget.onSelect();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => AnimatedPositioned(
    duration: _move,
    curve: Curves.easeInOut,
    right: widget.rightInset,
    bottom: widget.bottomInset,
    child: PcPointed.wrap(
      _focused,
      (lit) => TvSkipCapsule(
        label: widget.label,
        caption: widget.caption,
        lit: lit,
        onTap: widget.onSelect,
        fillDuration: widget.fillDuration,
        fillElapsed: widget.fillElapsed,
        wrap: (capsule) => Focus(
          focusNode: widget.focusNode,
          onFocusChange: (focused) => setState(() => _focused = focused),
          onKeyEvent: _onKey,
          child: capsule,
        ),
      ),
    ),
  );
}

/// The pill itself, for a caller that places it and says when it's picked.
class TvSkipCapsule extends StatefulWidget {
  const TvSkipCapsule({
    super.key,
    required this.label,
    required this.lit,
    required this.onTap,
    this.caption,
    this.fillDuration,
    this.fillElapsed = Duration.zero,
    this.wrap,
  });

  final String label;
  final String? caption;
  final bool lit;
  final VoidCallback onTap;
  final Duration? fillDuration;
  final Duration fillElapsed;

  /// Goes around the capsule without its caption.
  final Widget Function(Widget capsule)? wrap;

  @override
  State<TvSkipCapsule> createState() => _TvSkipCapsuleState();
}

class _TvSkipCapsuleState extends State<TvSkipCapsule>
    with SingleTickerProviderStateMixin {
  // Runs with the TV's animations turned off too: it is a timer.
  late final AnimationController _fill = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );

  // BK's dp sizes on EmbX's canvas (× 1.2).
  static const _radius = 33.6;
  static const _border = 2.4;
  static const _fadeIn = Duration(milliseconds: 200);

  @override
  void initState() {
    super.initState();
    final duration = widget.fillDuration;
    if (duration != null && duration > Duration.zero) {
      _fill.duration = duration;
      _fill.forward(
        from: widget.fillElapsed.inMilliseconds / duration.inMilliseconds,
      );
    }
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onSurface = AppColorScheme.onSurface;
    final shape = BorderRadius.circular(_radius);
    final caption = widget.caption;
    final lit = widget.lit;
    final Widget capsule = GestureDetector(
      onTap: widget.onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.65),
          borderRadius: shape,
        ),
        // Drawn over the fill, so it adds nothing to the pill's size.
        foregroundDecoration: BoxDecoration(
          borderRadius: shape,
          border: AccentRing.all(
            color: lit
                ? AppColorScheme.accent
                : onSurface.withValues(alpha: 0.25),
            width: _border,
          ),
        ),
        child: ClipRRect(
          borderRadius: shape,
          child: Stack(
            children: [
              if (widget.fillDuration != null)
                Positioned.fill(
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _fill,
                      builder: (_, _) => FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: _fill.value,
                        child: ColoredBox(
                          color: onSurface.withValues(
                            alpha: lit ? 0.40 : 0.14,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 38.4,
                  vertical: 21.6,
                ),
                child: Text(
                  widget.label,
                  style: TextStyle(
                    color: lit
                        ? onSurface
                        : onSurface.withValues(alpha: 0.55),
                    fontSize: 21.6,
                    height: 33.6 / 21.6,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: _fadeIn,
      builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (caption != null)
              Padding(
                padding: const EdgeInsets.only(right: 14.4, bottom: 7.2),
                child: Text(
                  caption,
                  style: TextStyle(
                    color: onSurface.withValues(alpha: 0.7),
                    fontSize: 16.8,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            widget.wrap?.call(capsule) ?? capsule,
          ],
        ),
      ),
    );
  }
}
