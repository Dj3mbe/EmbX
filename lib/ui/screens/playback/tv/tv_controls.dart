import 'dart:async';

import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';

import 'tv_controls_model.dart';
import 'tv_player_chrome.dart';

/// Where things stand in the new TV controls: BK's dp times 1.2, from the
/// bottom of the screen unless it says otherwise.
abstract final class TvControlsMetrics {
  static const side = 48.0;
  static const top = 36.0;
  static const headerWidth = 648.0;

  /// Under a title of two lines.
  static const headerBottom = top + 90;
  static const buttonHeight = 39.6;
  static const buttonGap = 8.4;
  static const buttonSpacing = 10.8;
  static const timeline = TvPlayerChrome.timelineHeight + timesHeight;
  static const timesHeight = 19.0;

  static const buttonsBottom = 33.6;

  /// The space for a row, and how far the controls rise to make it. Their gap
  /// leaves nothing of a row on screen until they do.
  static const shelfOpen = 218.4;
  static const shelfSpacing = 28.8;
  static const shelfRise = shelfOpen + shelfSpacing - buttonsBottom;

  /// The top of the timeline.
  static const dock = buttonsBottom + buttonHeight + buttonSpacing + timeline;
  static const menuBottom = dock + 9.6;
  static const menuMaxHeight = 348.0;

  /// The timeline by itself, after a skip over the picture.
  static const peekBottom = 60.0;
  static const peekHeight = 120.0;
  static const cornerOverDock = dock + 14.4;
  static const cornerRest = 67.2;
  static const cornerOverPeek = peekBottom + 72;

  /// What the preview over the timeline needs while a place is picked.
  static const pickPreview = 156.0;

  static const open = Duration(milliseconds: 240);
  static const curve = Cubic(0, 0, 0.58, 1);
  static const hide = Duration(milliseconds: 200);

  /// How high the subtitles must clear the controls.
  static double covered({
    required bool shown,
    required bool rowsOpen,
    required bool previewing,
    required bool peeking,
  }) => shown
      ? dock + (rowsOpen ? shelfRise : 0) + (previewing ? pickPreview : 0)
      : (peeking ? peekHeight : 0);
}

abstract final class TvControlsType {
  static const _tabular = [FontFeature.tabularFigures()];
  static const title = TextStyle(
    fontSize: 26.4,
    height: 32 / 26.4,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: TvPlayerChrome.paper,
  );
  static final line = TextStyle(
    fontSize: 16.2,
    height: 21 / 16.2,
    fontWeight: FontWeight.w500,
    color: TvPlayerChrome.paper.withValues(alpha: 0.82),
    fontFeatures: _tabular,
  );
  static const clock = TextStyle(
    fontSize: 20.4,
    height: 26 / 20.4,
    fontWeight: FontWeight.w600,
    color: TvPlayerChrome.paper,
    fontFeatures: _tabular,
  );
  static const times = TextStyle(
    fontSize: 16.2,
    height: TvControlsMetrics.timesHeight / 16.2,
    fontWeight: FontWeight.w600,
    color: TvPlayerChrome.paper,
    fontFeatures: _tabular,
  );
  static const button = TextStyle(
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w600,
    color: TvPlayerChrome.paper,
  );
  static const shelf = TextStyle(
    fontSize: 18,
    height: 23 / 18,
    fontWeight: FontWeight.w600,
    color: TvPlayerChrome.paper,
  );
  static const card = TextStyle(
    fontSize: 14.4,
    height: 18 / 14.4,
    fontWeight: FontWeight.w600,
    color: TvPlayerChrome.paper,
  );
  static const cardName = TextStyle(
    fontSize: 15.6,
    height: 20 / 15.6,
    fontWeight: FontWeight.w600,
    color: TvPlayerChrome.paper,
  );
  static const detail = TextStyle(
    fontSize: 12.6,
    height: 16 / 12.6,
    fontWeight: FontWeight.w500,
    color: TvPlayerChrome.paper,
    fontFeatures: _tabular,
  );
}

/// Builds again only when what [select] takes from [listenable] changes, so
/// a move of the remote redraws the two buttons it concerns.
class TvSelect<T> extends StatefulWidget {
  const TvSelect({
    super.key,
    required this.listenable,
    required this.select,
    required this.builder,
  });

  final Listenable listenable;
  final T Function() select;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<TvSelect<T>> createState() => _TvSelectState<T>();
}

class _TvSelectState<T> extends State<TvSelect<T>> {
  late T _value;

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_onChange);
  }

  @override
  void didUpdateWidget(TvSelect<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listenable == widget.listenable) return;
    oldWidget.listenable.removeListener(_onChange);
    widget.listenable.addListener(_onChange);
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (mounted && widget.select() != _value) setState(() {});
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _value = widget.select());
}

/// Follows the player's position, which comes several times a second, and
/// builds again only when a second has gone by, something it was told of in
/// [ticks] moved it, or the buffer grew by a few seconds.
class TvPositionBuilder extends StatefulWidget {
  const TvPositionBuilder({
    super.key,
    required this.positions,
    required this.ticks,
    required this.position,
    required this.duration,
    required this.buffer,
    required this.builder,
  });

  final Stream<Duration> positions;
  final Listenable ticks;
  final Duration Function() position;
  final Duration Function() duration;
  final Duration Function() buffer;
  final WidgetBuilder builder;

  @override
  State<TvPositionBuilder> createState() => _TvPositionBuilderState();
}

class _TvPositionBuilderState extends State<TvPositionBuilder> {
  static const _bufferStep = 5;
  late final StreamSubscription<Duration> _sub;
  Object? _shown;

  @override
  void initState() {
    super.initState();
    _sub = widget.positions.listen((_) => _onPosition());
    widget.ticks.addListener(_onTick);
  }

  @override
  void dispose() {
    widget.ticks.removeListener(_onTick);
    _sub.cancel();
    super.dispose();
  }

  Object get _now => (
    widget.position().inSeconds,
    widget.duration(),
    widget.buffer().inSeconds ~/ _bufferStep,
  );

  void _onPosition() {
    if (mounted && _now != _shown) setState(() {});
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    _shown = _now;
    return widget.builder(context);
  }
}

/// Shows its child at once and fades it out when it goes, after which it is
/// taken out of the tree and costs nothing.
class TvControlsFade extends StatefulWidget {
  const TvControlsFade({super.key, required this.child});

  final Widget? child;

  @override
  State<TvControlsFade> createState() => _TvControlsFadeState();
}

class _TvControlsFadeState extends State<TvControlsFade>
    with SingleTickerProviderStateMixin {
  late final _fade = AnimationController(
    vsync: this,
    duration: TvControlsMetrics.hide,
    value: widget.child == null ? 0 : 1,
  )..addStatusListener(_onStatus);
  late Widget? _shown = widget.child;

  @override
  void didUpdateWidget(TvControlsFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    final child = widget.child;
    if (child != null) {
      _shown = child;
      _fade.value = 1;
    } else if (oldWidget.child != null) {
      _fade.reverse();
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && mounted) {
      setState(() => _shown = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    if (shown == null) return const SizedBox.shrink();
    final leaving = widget.child == null;
    return ExcludeSemantics(
      excluding: leaving,
      child: IgnorePointer(
        ignoring: leaving,
        child: FadeTransition(opacity: _fade, child: shown),
      ),
    );
  }
}

/// The controls of the TV player: the title and the clock at the top, the
/// timeline and the buttons at the bottom, and one row at a time of episodes,
/// chapters or details that lifts them.
class TvControlsFrame extends StatefulWidget {
  const TvControlsFrame({
    super.key,
    required this.model,
    required this.menuOpen,
    required this.header,
    required this.clock,
    required this.timeline,
    required this.buttons,
    required this.shelf,
    required this.pickHint,
    this.corner,
    this.preview,
  });

  final TvControlsModel model;

  /// A menu stands over the end of the timeline.
  final bool menuOpen;
  final Widget header;
  final Widget clock;
  final Widget timeline;
  final Widget buttons;
  final Widget shelf;

  /// Stands in for the buttons while a place is picked.
  final String pickHint;
  final Widget? corner;

  /// The picture of the place that is picked or scanned to.
  final Widget? preview;

  @override
  State<TvControlsFrame> createState() => _TvControlsFrameState();
}

class _TvControlsFrameState extends State<TvControlsFrame>
    with SingleTickerProviderStateMixin {
  late final _rise = AnimationController(
    vsync: this,
    duration: TvControlsMetrics.open,
    value: widget.model.rowsOpen ? 1 : 0,
    // With the TV's animations turned off too, as the rows do.
    animationBehavior: AnimationBehavior.preserve,
  );
  late final _risen = CurvedAnimation(
    parent: _rise,
    curve: TvControlsMetrics.curve,
    reverseCurve: TvControlsMetrics.curve.flipped,
  );
  late final Listenable _shelfMoves = Listenable.merge([widget.model, _rise]);

  @override
  void initState() {
    super.initState();
    widget.model.addListener(_onModel);
  }

  @override
  void didUpdateWidget(TvControlsFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.model != widget.model) {
      oldWidget.model.removeListener(_onModel);
      widget.model.addListener(_onModel);
    }
    _onModel();
  }

  @override
  void dispose() {
    widget.model.removeListener(_onModel);
    _risen.dispose();
    _rise.dispose();
    super.dispose();
  }

  void _onModel() {
    final open = widget.model.rowsOpen;
    if (open == (_rise.isForwardOrCompleted)) return;
    open ? _rise.forward() : _rise.reverse();
  }

  static Widget _gone(bool gone, Widget child) => Visibility(
    visible: !gone,
    maintainState: true,
    maintainAnimation: true,
    maintainSize: true,
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    const m = TvControlsMetrics.side;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Its own layer, so the shade doesn't paint with the clock.
        RepaintBoundary(
          child: IgnorePointer(
            child: CustomPaint(painter: _ShadePainter(_risen)),
          ),
        ),
        Positioned(
          left: m,
          right: m,
          top: TvControlsMetrics.top,
          child: RepaintBoundary(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _gone(widget.menuOpen, widget.header)),
                const SizedBox(width: 24),
                widget.clock,
              ],
            ),
          ),
        ),
        if (widget.preview case final preview?)
          Positioned(
            left: m,
            right: m,
            bottom: TvControlsMetrics.dock + 6,
            child: IgnorePointer(child: preview),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: -TvControlsMetrics.shelfRise,
          child: AnimatedBuilder(
            animation: _risen,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, -TvControlsMetrics.shelfRise * _risen.value),
              child: child,
            ),
            child: RepaintBoundary(child: _lower()),
          ),
        ),
        if (widget.corner case final corner? when !widget.menuOpen)
          Positioned(
            right: m,
            bottom: TvControlsMetrics.cornerOverDock,
            child: TvSelect<bool>(
              listenable: widget.model,
              select: () => widget.model.picking || widget.model.rowsOpen,
              builder: (context, away) => _gone(away, corner),
            ),
          ),
      ],
    );
  }

  Widget _lower() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: TvControlsMetrics.side,
        ),
        child: RepaintBoundary(child: widget.timeline),
      ),
      const SizedBox(height: TvControlsMetrics.buttonSpacing),
      SizedBox(
        height: TvControlsMetrics.buttonHeight,
        child: TvSelect<bool>(
          listenable: widget.model,
          select: () => widget.model.picking,
          builder: (context, picking) => Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: TvControlsMetrics.side,
            ),
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                _gone(picking, widget.buttons),
                if (picking)
                  Text(widget.pickHint, style: TvControlsType.button),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: TvControlsMetrics.shelfSpacing),
      // Nothing of it is built until a row opens.
      SizedBox(
        height: TvControlsMetrics.shelfOpen,
        child: TvSelect<bool>(
          listenable: _shelfMoves,
          select: () => widget.model.rowsOpen || _rise.value > 0,
          builder: (context, up) => up
              ? RepaintBoundary(child: widget.shelf)
              : const SizedBox.shrink(),
        ),
      ),
    ],
  );
}

/// The shade behind the title and under the controls, which rises with the
/// rows.
///
/// Its lower part is always as high as the screen. Android draws what is over
/// a video into a box fitted round it, and a change of that box shows
/// everything in it in the wrong place for a frame.
class _ShadePainter extends CustomPainter {
  _ShadePainter(this.rise) : super(repaint: rise);

  final Animation<double> rise;

  @override
  void paint(Canvas canvas, Size size) {
    double between(double rest, double open) => rest + (open - rest) * rise.value;
    final top = Rect.fromLTWH(0, 0, size.width, size.height * 0.26);
    canvas.drawRect(
      top,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xA8000000), Color(0x00000000)],
        ).createShader(top),
    );
    final whole = Offset.zero & size;
    canvas.drawRect(
      whole,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [between(0.45, 0.24), between(0.88, 0.62)],
          colors: [
            const Color(0x00000000),
            Color.fromRGBO(0, 0, 0, between(0.78, 0.86)),
          ],
        ).createShader(whole),
    );
  }

  @override
  bool shouldRepaint(_ShadePainter old) => old.rise != rise;
}

/// The timeline by itself for a moment, after a skip over the picture.
class TvTimelinePeek extends StatelessWidget {
  const TvTimelinePeek({super.key, required this.timeline});

  final Widget timeline;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.71, 0.84, 1],
              colors: [
                Color(0x00000000),
                Color(0x99000000),
                Color(0xBF000000),
              ],
            ),
          ),
        ),
      ),
      Positioned(
        left: TvControlsMetrics.side,
        right: TvControlsMetrics.side,
        bottom: TvControlsMetrics.peekBottom,
        child: timeline,
      ),
    ],
  );
}

/// The series or the film, and what of it plays.
class TvControlsHeader extends StatelessWidget {
  const TvControlsHeader({super.key, required this.title, required this.line});

  final String title;
  final String line;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: TvControlsMetrics.headerWidth),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TvControlsType.title,
        ),
        if (line.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4.8),
            child: Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TvControlsType.line,
            ),
          ),
      ],
    ),
  );
}

/// The time of day over when the title ends.
class TvControlsClock extends StatelessWidget {
  const TvControlsClock({super.key, required this.time, required this.ends});

  final String time;
  final String ends;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Text(time, style: TvControlsType.clock),
      if (ends.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4.8),
          child: Text(ends, style: TvControlsType.line),
        ),
    ],
  );
}

/// A button of the row: a capsule with its icon and name.
class TvControlsButtonView extends StatelessWidget {
  const TvControlsButtonView({
    super.key,
    required this.icon,
    required this.label,
    required this.focused,
    required this.onPressed,
    this.prominent = false,
    this.fill,
  });

  final IconData icon;
  final String label;
  final bool focused;
  final VoidCallback onPressed;

  /// Stands out from the picture, for a button that comes by itself.
  final bool prominent;

  /// For a button that leaves by itself: how much of its time is over.
  final Animation<double>? fill;

  static final _prominentRing = Colors.white.withValues(alpha: 0.6);

  @override
  Widget build(BuildContext context) {
    final lit = focused && fill == null;
    final tint = lit ? TvPlayerChrome.ink : TvPlayerChrome.paper;
    final shape = BorderRadius.circular(TvControlsMetrics.buttonHeight);
    return Semantics(
      button: true,
      focused: focused,
      label: label,
      onTap: onPressed,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onPressed,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: shape,
            border: AccentRing.all(
              color: focused
                  ? AppColorScheme.accent
                  : prominent
                  ? _prominentRing
                  : TvPlayerChrome.buttonRing,
              width: focused ? TvPlayerChrome.focusBorder : 1,
            ),
          ),
          // A clipped rectangle, as on [TvTransportButton].
          child: ClipRRect(
            borderRadius: shape,
            child: ColoredBox(
              color: lit
                  ? TvPlayerChrome.paper
                  : prominent
                  ? const Color(0xCC000000)
                  : TvPlayerChrome.buttonRest,
              child: CustomPaint(
                painter: fill == null ? null : _FillPainter(fill!, focused),
                child: SizedBox(
                  height: TvControlsMetrics.buttonHeight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14.4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 19.2, color: tint),
                        const SizedBox(width: 7.2),
                        Text(
                          label,
                          maxLines: 1,
                          style: TvControlsType.button.copyWith(color: tint),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FillPainter extends CustomPainter {
  _FillPainter(this.value, this.focused) : super(repaint: value);

  final Animation<double> value;
  final bool focused;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    Rect.fromLTWH(0, 0, size.width * value.value, size.height),
    Paint()..color = Colors.white.withValues(alpha: focused ? 0.40 : 0.14),
  );

  @override
  bool shouldRepaint(_FillPainter old) =>
      old.value != value || old.focused != focused;
}

/// The button in the corner that comes by itself, and with [stands] shows how
/// much of its time has gone. [elapsed] of it was over when it came.
class TvCornerButton extends StatefulWidget {
  const TvCornerButton({
    super.key,
    required this.icon,
    required this.label,
    required this.focused,
    required this.onPressed,
    this.stands,
    this.elapsed = Duration.zero,
  });

  final IconData icon;
  final String label;
  final bool focused;
  final VoidCallback onPressed;
  final Duration? stands;
  final Duration elapsed;

  @override
  State<TvCornerButton> createState() => _TvCornerButtonState();
}

class _TvCornerButtonState extends State<TvCornerButton>
    with SingleTickerProviderStateMixin {
  // Runs with the TV's animations turned off too: it is a timer.
  AnimationController? _fill;

  @override
  void initState() {
    super.initState();
    final stands = widget.stands;
    if (stands == null || stands <= Duration.zero) return;
    _fill = AnimationController(
      vsync: this,
      duration: stands,
      value: widget.elapsed.inMilliseconds / stands.inMilliseconds,
      animationBehavior: AnimationBehavior.preserve,
    )..forward();
  }

  @override
  void dispose() {
    _fill?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: TvControlsButtonView(
      icon: widget.icon,
      label: widget.label,
      focused: widget.focused,
      onPressed: widget.onPressed,
      prominent: true,
      fill: _fill,
    ),
  );
}
