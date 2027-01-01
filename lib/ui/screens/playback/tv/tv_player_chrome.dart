import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:embx_design/embx_design.dart';

import '../../../widgets/pc_pointed.dart';
import '../../../widgets/watch_progress_line.dart';

/// The TV player's look, after BK's (Silo's TvPlayerChrome): smoked panels
/// over the picture, Paper for whatever has focus with Ink content on it,
/// the theme accent as the focus outline, never a scale.
///
/// Sizes are BK's dp on its 960 wide canvas times 1.2, for EmbX's 1150.
abstract final class TvPlayerChrome {
  static const paper = Color(0xFFEDEDED);
  static const ink = Color(0xFF0B0B0C);
  static final graphite = paper.withValues(alpha: 0.60);
  static final faint = paper.withValues(alpha: 0.38);
  static final inkMuted = ink.withValues(alpha: 0.58);

  /// Panels and menus over the picture, opaque enough that nothing reads
  /// through.
  static const smoke = Color(0xF4131417);
  static const card = Color(0xFF17181B);
  static final panelStroke = Colors.white.withValues(alpha: 0.10);

  /// Transport buttons at rest: a dark disc and a ring, so they read on a
  /// letterbox bar as well as on the picture.
  static final buttonRest = Colors.black.withValues(alpha: 0.38);
  static final buttonRing = Colors.white.withValues(alpha: 0.24);

  /// The open menu's button: lighter than rest, darker than focus.
  // Opaque: see-through, a row the Shield draws twice shows as a line.
  static final openMenuFill = Color.alphaBlend(
    Colors.white.withValues(alpha: 0.22),
    Colors.black,
  );
  static final chip = Colors.white.withValues(alpha: 0.10);

  static const sideInset = 58.0;
  static const bottomInset = 31.0;
  static const buttonSize = 53.0;
  static const buttonGap = 12.0;
  static const focusBorder = 2.4;
  static const scrimHeight = 324.0;

  /// Room the scrubber and its clock row take.
  static const timelineHeight = 34.0;
  static const timelineClockGap = 10.0;
  static const rowGap = 19.0;

  /// Where a menu's bottom edge sits: just above the transport, so a full
  /// Playback menu shows every row without scrolling. It covers the end of
  /// the timeline only while it's open.
  static const menuBottomInset = 104.0;
  static const menuTopInset = 29.0;
  static const menuWidth = 384.0;
  static const pickerWidth = 432.0;
  static const infoWidth = 672.0;
  static const infoTop = 36.0;
  static const panelCorner = 26.0;
  static const rowHeight = 37.0;
  static const rowCorner = 12.0;
  static const rowPadding = 12.0;
  static const sectionGap = 14.0;

  static BoxDecoration panel({Color? color}) => BoxDecoration(
    color: color ?? smoke,
    borderRadius: BorderRadius.circular(panelCorner),
    border: Border.all(color: panelStroke),
    boxShadow: const [
      BoxShadow(color: Color(0x99000000), blurRadius: 29, offset: Offset(0, 6)),
    ],
  );
}

/// BK's player type: anything that counts time uses tabular figures.
abstract final class TvPlayerType {
  static const _tabular = [FontFeature.tabularFigures()];

  static final eyebrow = TextStyle(
    fontSize: 13,
    height: 17 / 13,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.8,
    color: TvPlayerChrome.graphite,
  );
  static final titleEyebrow = eyebrow.copyWith(
    fontSize: 11.4,
    height: 14.4 / 11.4,
    letterSpacing: 1.6,
  );
  static const title = TextStyle(
    fontSize: 28,
    height: 34 / 28,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    color: TvPlayerChrome.paper,
  );
  static const time = TextStyle(
    fontSize: 14.4,
    height: 19 / 14.4,
    fontWeight: FontWeight.w600,
    color: TvPlayerChrome.paper,
    fontFeatures: _tabular,
  );
  static const buttonLabel = TextStyle(
    fontSize: 17,
    height: 22 / 17,
    fontWeight: FontWeight.w600,
  );
  static const row = TextStyle(
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w500,
  );
  static const rowDetail = TextStyle(
    fontSize: 16,
    height: 21 / 16,
    fontWeight: FontWeight.w500,
  );
  static const figures = TextStyle(
    fontSize: 16,
    height: 21 / 16,
    fontWeight: FontWeight.w500,
    fontFeatures: _tabular,
  );
  static const dialogTitle = TextStyle(
    fontSize: 25,
    height: 31 / 25,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.25,
    color: TvPlayerChrome.paper,
  );
  static final chip = TextStyle(
    fontSize: 11,
    height: 13 / 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.8,
    color: TvPlayerChrome.paper.withValues(alpha: 0.78),
  );
}

/// Gives the spinner and the controls one area over the video, whichever of
/// them is up. Goes under each of them, in a Stack.
///
/// Android draws what is over a video into a box fitted round it, and a change
/// of that box's top edge shows everything in it at the wrong height for a
/// frame. The spinner reaches above the controls' shade, so the bar jumped
/// when it left.
class TvOverlayArea extends StatelessWidget {
  const TvOverlayArea({
    super.key,
    required this.spinnerSize,
    this.whole = false,
  });

  final double spinnerSize;

  /// The whole screen, which the new controls reach over.
  final bool whole;

  static const _aboveSpinner = 8.0;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    bottom: 0,
    top: whole ? 0 : null,
    height: whole ? null : math.max(
      TvPlayerChrome.scrimHeight,
      (MediaQuery.sizeOf(context).height + spinnerSize) / 2 + _aboveSpinner,
    ),
    child: const IgnorePointer(
      child: DecoratedBox(
        // Too faint to see. Fully clear, it could be left out of the box.
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Color(0x01000000)],
          ),
        ),
      ),
    ),
  );
}

/// One control on the transport row: a disc, or a pill when it has a
/// [label]. At rest a dark disc with a faint ring; focused it turns Paper
/// with an Ink glyph and the theme accent around it. While a menu is open
/// the row stays on screen out of the focus order, and the open menu's
/// button keeps a light wash.
class TvTransportButton extends StatefulWidget {
  const TvTransportButton({
    super.key,
    required this.focusNode,
    required this.onPressed,
    this.icon,
    this.glyph,
    this.label,
    this.semanticLabel,
    this.primary = false,
    this.isOpen = false,
    this.enabled = true,
    this.restsLit = false,
    this.onPointed,
  });

  final FocusNode focusNode;
  final VoidCallback onPressed;
  final IconData? icon;

  /// A glyph drawn in place of [icon], such as the seek interval.
  final Widget Function(Color color, double size)? glyph;
  final String? label;
  final String? semanticLabel;
  final bool primary;
  final bool isOpen;
  final bool enabled;

  /// Drawn as focused while neither focus nor the mouse is on it, for the
  /// button that Space presses in a window on Windows.
  final bool restsLit;

  /// Told when the mouse comes over the button on Windows, and when it goes.
  final ValueChanged<bool>? onPointed;

  @override
  State<TvTransportButton> createState() => _TvTransportButtonState();
}

class _TvTransportButtonState extends State<TvTransportButton> {
  static const _fade = Duration(milliseconds: 120);

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(TvTransportButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_onFocus);
      widget.focusNode.addListener(_onFocus);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent) widget.onPressed();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => PcPointed.wrap(
    widget.focusNode.hasFocus,
    (lit) => _build(lit || widget.restsLit),
    enabled: widget.enabled,
    onPointed: widget.onPointed,
  );

  Widget _build(bool focused) {
    final fill = focused
        ? TvPlayerChrome.paper
        : widget.isOpen
        ? TvPlayerChrome.openMenuFill
        : TvPlayerChrome.buttonRest;
    final tint = focused ? TvPlayerChrome.ink : TvPlayerChrome.paper;
    final symbol = widget.primary ? 26.0 : 24.0;
    final label = widget.label;
    final ringWidth = focused ? TvPlayerChrome.focusBorder : 1.2;
    final shape = BorderRadius.circular(TvPlayerChrome.buttonSize);
    return Semantics(
      button: true,
      label: widget.semanticLabel ?? label,
      child: Focus(
        focusNode: widget.focusNode,
        canRequestFocus: widget.enabled,
        skipTraversal: !widget.enabled,
        onKeyEvent: _onKey,
        child: GestureDetector(
          onTap: widget.enabled ? widget.onPressed : null,
          child: AnimatedContainer(
            duration: _fade,
            decoration: BoxDecoration(
              borderRadius: shape,
              boxShadow: focused
                  ? const [BoxShadow(color: Color(0x66000000), blurRadius: 12)]
                  : null,
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: shape,
              border: AccentRing.all(
                color: focused ? AppColorScheme.accent : TvPlayerChrome.buttonRing,
                width: ringWidth,
              ),
            ),
            // A clipped rectangle, not a rounded fill: Skia draws a rounded
            // fill in strips, and on the Shield two can overlap by a row,
            // which shows as a flickering line in a translucent tint.
            child: ClipRRect(
              borderRadius: shape,
              child: AnimatedContainer(
                duration: _fade,
                height: TvPlayerChrome.buttonSize,
                constraints: const BoxConstraints(
                  minWidth: TvPlayerChrome.buttonSize,
                ),
                padding: EdgeInsets.symmetric(
                  horizontal: (label != null ? 18 : 0) + ringWidth,
                ),
                color: fill,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (widget.glyph != null)
                      widget.glyph!(tint, symbol)
                    else if (widget.icon != null)
                      Icon(widget.icon, color: tint, size: symbol),
                    if (label != null) ...[
                      const SizedBox(width: 10),
                      Text(
                        label,
                        maxLines: 1,
                        // Ink on Paper thins out on a bright TV, so the focused
                        // label is a weight heavier to stay readable.
                        style: TvPlayerType.buttonLabel.copyWith(
                          color: tint,
                          fontWeight: focused ? FontWeight.w700 : null,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A coloured stretch of the timeline: an intro, recap, credits or preview.
typedef TvTimelineBand = ({double start, double end, Color color});

/// TheIntroDB's segment colours, as BK draws them.
abstract final class TvTimelineBandColors {
  static const intro = Color(0xFF51A2FF);
  static const recap = Color(0xFFFF8904);
  static const credits = Color(0xFFC27AFF);
  static const preview = Color(0xFF00D3F2);
}

/// BK's timeline bar: a capsule split at chapter starts, the played part in the
/// accent colour or a rainbow, segment marks under it, and a puck only while it
/// has focus.
/// Fractions run 0 to 1.
class TvTimelineBar extends StatelessWidget {
  const TvTimelineBar({
    super.key,
    required this.played,
    required this.buffered,
    required this.chapters,
    required this.bands,
    required this.focused,
    required this.scrubbing,
    this.seekRate = 0,
    this.rainbow = false,
    this.byMouse = false,
    this.pointedAt,
  });

  final double played;
  final double buffered;
  final List<double> chapters;
  final List<TvTimelineBand> bands;
  final bool focused;
  final bool scrubbing;

  /// The hold-seek speed, signed; zero hides the chip.
  final int seekRate;

  final bool rainbow;

  /// Whether a mouse works the bar, in a window on Windows: its puck always
  /// shows, since there is no focus to show it.
  final bool byMouse;

  /// Where the mouse is along the bar, marked with a thin line.
  final double? pointedAt;

  /// The shortest stretch between two chapter gaps that still reads as a bar.
  /// The same at every height, so gaps don't go when the bar takes focus.
  static const minSegment = 12.0;

  /// Where a bar [width] wide splits, its ends included. A chapter too close
  /// to the split before it or to the end is left out, not the others.
  @visibleForTesting
  static List<double> edgesFor(List<double> chapters, double width) {
    final edges = [0.0];
    for (final chapter in [...chapters]..sort()) {
      final x = chapter * width;
      if (x - edges.last >= minSegment && width - x >= minSegment) edges.add(x);
    }
    return edges..add(width);
  }

  @override
  Widget build(BuildContext context) {
    final trackHeight = scrubbing ? 8.4 : (focused || byMouse ? 6.0 : 4.8);
    final puck = focused || scrubbing ? 25.0 : 18.0;
    final trackAlpha = scrubbing ? 0.45 : (focused || byMouse ? 0.32 : 0.22);
    return SizedBox(
      height: TvPlayerChrome.timelineHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final x = width * played.clamp(0.0, 1.0);
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerLeft,
            children: [
              Positioned.fill(
                child: Center(
                  child: SizedBox(
                    height: trackHeight,
                    width: width,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _SegmentedTrackPainter(
                          played: played,
                          buffered: buffered,
                          chapters: chapters,
                          bands: bands,
                          playedColor: rainbow ? null : AppColorScheme.accent,
                          trackColor: Colors.white.withValues(
                            alpha: trackAlpha,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (pointedAt case final at?)
                Positioned(
                  left: width * at - 0.75,
                  child: Container(
                    width: 1.5,
                    height: 20,
                    color: TvPlayerChrome.paper,
                  ),
                ),
              if (focused || scrubbing || byMouse)
                Positioned(
                  left: (x - puck / 2).clamp(-puck / 2, width - puck / 2),
                  child: Container(
                    width: puck,
                    height: puck,
                    decoration: BoxDecoration(
                      color: rainbow ? Colors.white : AppColorScheme.accent,
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(color: Color(0x66000000), blurRadius: 10),
                      ],
                    ),
                  ),
                ),
              if (seekRate != 0)
                Positioned(
                  left: (x - 30).clamp(0.0, (width - 60).clamp(0.0, width)),
                  top: -32,
                  child: _SeekRateChip(rate: seekRate),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SeekRateChip extends StatelessWidget {
  const _SeekRateChip({required this.rate});

  final int rate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 8)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            rate < 0 ? Icons.fast_rewind_rounded : Icons.fast_forward_rounded,
            size: 14,
            color: Colors.black,
          ),
          const SizedBox(width: 6),
          Text(
            '${rate.abs()}x',
            style: const TextStyle(
              color: Colors.black,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentedTrackPainter extends CustomPainter {
  _SegmentedTrackPainter({
    required this.played,
    required this.buffered,
    required this.chapters,
    required this.bands,
    required this.trackColor,
    required this.playedColor,
  });

  final double played;
  final double buffered;
  final List<double> chapters;
  final List<TvTimelineBand> bands;
  final Color trackColor;

  /// Null for the rainbow.
  final Color? playedColor;

  static const _gap = 2.4;
  static final _bufferedColor = Colors.white.withValues(alpha: 0.20);
  static const _bandOffset = 2.4;
  static const _bandHeight = 3.0;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final radius = Radius.circular(height / 2);
    final edges = TvTimelineBar.edgesFor(chapters, width);
    final segments = [
      for (var i = 0; i < edges.length - 1; i++) (edges[i], edges[i + 1]),
    ];
    final paint = Paint();
    final playedPaint = switch (playedColor) {
      final color? => Paint()..color = color,
      null =>
        Paint()
          ..shader = rainbowBarGradient.createShader(
            Rect.fromLTWH(0, 0, played * width, height),
          ),
    };
    for (var i = 0; i < segments.length; i++) {
      final start = i == 0 ? segments[i].$1 : segments[i].$1 + _gap / 2;
      final end = i == segments.length - 1
          ? segments[i].$2
          : segments[i].$2 - _gap / 2;
      if (end <= start) continue;
      final rect = RRect.fromLTRBR(start, 0, end, height, radius);
      void fill(Paint fillPaint, double untilX) {
        final until = untilX.clamp(start, end);
        if (until <= start) return;
        canvas.save();
        canvas.clipRect(Rect.fromLTRB(start, 0, until, height));
        canvas.drawRRect(rect, fillPaint);
        canvas.restore();
      }

      canvas.drawRRect(rect, paint..color = trackColor);
      fill(paint..color = _bufferedColor, buffered.clamp(played, 1.0) * width);
      fill(playedPaint, played * width);
    }
    for (final band in bands) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          band.start * width,
          height + _bandOffset,
          band.end * width,
          height + _bandOffset + _bandHeight,
          const Radius.circular(_bandHeight / 2),
        ),
        paint..color = band.color,
      );
    }
  }

  @override
  bool shouldRepaint(_SegmentedTrackPainter old) =>
      old.played != played ||
      old.buffered != buffered ||
      old.trackColor != trackColor ||
      old.playedColor != playedColor ||
      !identical(old.chapters, chapters) ||
      !identical(old.bands, bands);
}
