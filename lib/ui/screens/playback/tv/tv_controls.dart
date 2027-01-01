import 'dart:async';

import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;

import '../../../widgets/offline_aware_image.dart';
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

  /// How much of the rows shows under the buttons, and with one open.
  static const shelfPeek = 70.8;
  static const shelfOpen = 225.6;
  static const shelfRise = shelfOpen - shelfPeek;
  static const shelfSpacing = 12.0;
  static const rowHeight = 210.0;
  static const buttonsBottom = shelfPeek + shelfSpacing;

  /// The top of the timeline.
  static const dock = buttonsBottom + buttonHeight + buttonSpacing + timeline;
  static const menuBottom = 195.6;
  static const menuMaxHeight = 348.0;

  /// The timeline by itself, after a skip over the picture.
  static const peekBottom = 60.0;
  static const peekHeight = 120.0;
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
/// timeline and the buttons at the bottom, and rows of chapters, episodes and
/// details that rise from under them.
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

  /// A menu stands over the title, the timeline and the end of the buttons.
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
  );
  late final _risen = CurvedAnimation(
    parent: _rise,
    curve: TvControlsMetrics.curve,
    reverseCurve: TvControlsMetrics.curve.flipped,
  );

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
                  Text(widget.pickHint, style: TvControlsType.button)
                else if (!widget.menuOpen)
                  if (widget.corner case final corner?)
                    Align(alignment: Alignment.centerRight, child: corner),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: TvControlsMetrics.shelfSpacing),
      RepaintBoundary(
        child: TvSelect<bool>(
          listenable: widget.model,
          select: () => widget.model.picking,
          builder: (context, picking) =>
              _gone(picking || widget.menuOpen, widget.shelf),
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
    this.open = false,
    this.prominent = false,
    this.fill,
  });

  final IconData icon;
  final String label;
  final bool focused;
  final VoidCallback onPressed;

  /// Its menu is open.
  final bool open;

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
            border: Border.all(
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
                  : open
                  ? TvPlayerChrome.openMenuFill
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

/// The rows under the buttons, one in view at a time. It always has the
/// height of an open row, so nothing is laid out again while it opens.
class TvControlsShelf extends StatefulWidget {
  const TvControlsShelf({
    super.key,
    required this.model,
    required this.titleOf,
    required this.countOf,
    required this.cardWidthOf,
    required this.cardBuilder,
  });

  final TvControlsModel model;
  final String Function(TvControlsRow row) titleOf;
  final int Function(TvControlsRow row) countOf;

  /// Null for a single card as wide as the screen.
  final double? Function(TvControlsRow row) cardWidthOf;

  /// A card. [pictures] stays false until its row has been opened, so the
  /// rows that only show their top never load any.
  final Widget Function(
    TvControlsRow row,
    int index, {
    required bool pictures,
  })
  cardBuilder;

  @override
  State<TvControlsShelf> createState() => _TvControlsShelfState();
}

class _TvControlsShelfState extends State<TvControlsShelf>
    with SingleTickerProviderStateMixin {
  late final _scroll = AnimationController.unbounded(
    vsync: this,
    value: _at.toDouble(),
  );
  final _opened = <TvControlsRow>{};
  late TvControlsRow? _shown = widget.model.rowInView;
  TvControlsRow? _leaving;

  int get _at {
    final row = widget.model.rowInView;
    return row == null ? 0 : widget.model.rows.indexOf(row);
  }

  @override
  void initState() {
    super.initState();
    widget.model.addListener(_onModel);
    _noteOpened();
  }

  @override
  void didUpdateWidget(TvControlsShelf oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A row can come or go above the one in view.
    if (!_scroll.isAnimating) _scroll.value = _at.toDouble();
    _shown = widget.model.rowInView;
    _noteOpened();
  }

  @override
  void dispose() {
    widget.model.removeListener(_onModel);
    _scroll.dispose();
    super.dispose();
  }

  bool _noteOpened() {
    final row = widget.model.rowInView;
    return widget.model.rowsOpen && row != null && _opened.add(row);
  }

  void _onModel() {
    final row = widget.model.rowInView;
    final opened = _noteOpened();
    if (row == _shown) {
      if (opened) setState(() {});
      return;
    }
    setState(() {
      _leaving = _shown;
      _shown = row;
    });
    _scroll
        .animateTo(
          _at.toDouble(),
          duration: TvControlsMetrics.open,
          curve: TvControlsMetrics.curve,
        )
        .whenComplete(() {
          if (mounted && _leaving != null) setState(() => _leaving = null);
        });
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.model.rows;
    final at = _shown == null ? 0 : rows.indexOf(_shown!);
    return SizedBox(
      height: TvControlsMetrics.shelfOpen,
      child: ClipRect(
        child: Stack(
          children: [
            for (final (i, row) in rows.indexed)
              if ((i - at).abs() <= 1 || row == _leaving)
                AnimatedBuilder(
                  key: ValueKey(row),
                  animation: _scroll,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(
                      0,
                      (i - _scroll.value) * TvControlsMetrics.rowHeight,
                    ),
                    child: child,
                  ),
                  child: RepaintBoundary(
                    child: SizedBox(
                      height: TvControlsMetrics.rowHeight,
                      child: _row(row, built: i == at || row == _leaving),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  /// Under an open row only the next one's title shows, so its cards wait.
  Widget _row(TvControlsRow row, {required bool built}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: TvControlsMetrics.side,
        ),
        child: Semantics(
          header: true,
          child: Text(
            widget.titleOf(row),
            maxLines: 1,
            style: TvControlsType.shelf,
          ),
        ),
      ),
      const SizedBox(height: 4.8),
      if (built)
        if (widget.cardWidthOf(row) case final cardWidth?)
          Expanded(
            child: _ShelfCards(
              model: widget.model,
              row: row,
              count: widget.countOf(row),
              cardWidth: cardWidth,
              builder: (index) => widget.cardBuilder(
                row,
                index,
                pictures: _opened.contains(row),
              ),
            ),
          )
        else
          // Its words line up with the title, and its edge goes past it.
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: TvControlsMetrics.side - TvInfoCard.reach,
            ),
            child: widget.cardBuilder(row, 0, pictures: false),
          ),
    ],
  );
}

class _ShelfCards extends StatefulWidget {
  const _ShelfCards({
    required this.model,
    required this.row,
    required this.count,
    required this.cardWidth,
    required this.builder,
  });

  final TvControlsModel model;
  final TvControlsRow row;
  final int count;
  final double cardWidth;
  final Widget Function(int index) builder;

  @override
  State<_ShelfCards> createState() => _ShelfCardsState();
}

class _ShelfCardsState extends State<_ShelfCards> {
  static const _gap = 14.4;
  ScrollController? _scroll;
  double _width = 0;
  bool _wasOpen = false;
  int? _card;

  bool get _open =>
      widget.model.rowsOpen && widget.model.rowInView == widget.row;
  double get _extent => widget.cardWidth + _gap;

  @override
  void initState() {
    super.initState();
    widget.model.addListener(_onModel);
    _wasOpen = _open;
  }

  @override
  void didUpdateWidget(_ShelfCards oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.model == widget.model) return;
    oldWidget.model.removeListener(_onModel);
    widget.model.addListener(_onModel);
  }

  @override
  void dispose() {
    widget.model.removeListener(_onModel);
    _scroll?.dispose();
    super.dispose();
  }

  double _clamped(double offset) {
    final content =
        TvControlsMetrics.side * 2 + widget.count * _extent - _gap;
    final last = content - _width;
    return last <= 0 ? 0 : offset.clamp(0.0, last);
  }

  double _start(int card) => TvControlsMetrics.side + card * _extent;

  double _centred(int card) =>
      _clamped(_start(card) - (_width - widget.cardWidth) / 2);

  /// Moves on only when the card nears an edge, so the row stands still for
  /// most presses.
  double _brought(int card, double from) {
    final start = _start(card) - from;
    final end = start + widget.cardWidth;
    final least = _width * 0.12;
    final most = _width * 0.78;
    if (start < least) return _clamped(from + start - least);
    if (end > most) return _clamped(from + end - most);
    return from;
  }

  void _onModel() {
    final entered = _open && !_wasOpen;
    _wasOpen = _open;
    final scroll = _scroll;
    if (!_open || scroll == null || !scroll.hasClients) return;
    final card = widget.model.cardOf(widget.row);
    if (entered) {
      _card = card;
      scroll.jumpTo(_centred(card));
      return;
    }
    if (card == _card) return;
    _card = card;
    final to = _brought(card, scroll.offset);
    if (to == scroll.offset) return;
    scroll.animateTo(
      to,
      duration: TvControlsMetrics.open,
      curve: TvControlsMetrics.curve,
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _width = constraints.maxWidth;
      _scroll ??= ScrollController(
        initialScrollOffset: _centred(
          _card = widget.model.cardOf(widget.row),
        ),
      );
      return ListView.builder(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        // Cards past the edge would load their pictures for nothing.
        scrollCacheExtent: const ScrollCacheExtent.pixels(0),
        padding: const EdgeInsets.fromLTRB(
          TvControlsMetrics.side,
          7.2,
          TvControlsMetrics.side - _gap,
          0,
        ),
        itemExtent: _extent,
        itemCount: widget.count,
        itemBuilder: (context, index) => Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: widget.cardWidth,
            child: widget.builder(index),
          ),
        ),
      );
    },
  );
}

const _pictureRest = Color(0xFF212121);
const _missingPicture = BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF333333), Color(0xFF1A1A1A)],
  ),
);

Widget _semanticCard(
  String label,
  VoidCallback onPressed, {
  required bool focused,
  required Widget child,
  bool selected = false,
}) => Semantics(
  button: true,
  focused: focused,
  selected: selected,
  label: label,
  onTap: onPressed,
  excludeSemantics: true,
  child: GestureDetector(onTap: onPressed, child: child),
);

/// A server picture at the size of its card.
class TvCardImage extends StatelessWidget {
  const TvCardImage({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context) => OfflineAwareImage(
    imageUrl: url,
    fit: BoxFit.cover,
    width: double.infinity,
    height: double.infinity,
    errorWidget: (_, _, _) => const DecoratedBox(decoration: _missingPicture),
  );
}

/// A chapter with its picture. Focus rings the picture; the name stands on
/// the shade under it.
class TvPictureCard extends StatelessWidget {
  const TvPictureCard({
    super.key,
    required this.name,
    required this.time,
    required this.focused,
    required this.onPressed,
    this.nowPlaying,
    this.picture,
  });

  static const width = 180.0;
  static const _pictureHeight = 101.4;
  static const _reach = 5.4;
  static const _ring = 3.6;

  final String name;
  final String time;
  final bool focused;
  final VoidCallback onPressed;

  /// "Now Playing", for the chapter under the playhead.
  final String? nowPlaying;
  final Widget? picture;

  @override
  Widget build(BuildContext context) {
    final current = nowPlaying != null;
    return _semanticCard(
      [name, time, ?nowPlaying].join(', '),
      onPressed,
      focused: focused,
      selected: current,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: width,
            height: _pictureHeight,
            child: Stack(
              clipBehavior: Clip.none,
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8.4),
                  child: picture ?? const ColoredBox(color: _pictureRest),
                ),
                if (focused)
                  Positioned(
                    left: -_reach,
                    top: -_reach,
                    right: -_reach,
                    bottom: -_reach,
                    child: _outline(AppColorScheme.accent, _ring, 13.8),
                  )
                else if (current)
                  _outline(Colors.white.withValues(alpha: 0.65), 1.8, 8.4),
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xC2000000),
                      borderRadius: BorderRadius.circular(4.2),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5.4,
                        vertical: 1,
                      ),
                      child: Text(time, style: TvControlsType.detail),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 7.2),
          Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TvControlsType.card,
          ),
          if (nowPlaying case final caption?)
            Text(
              caption,
              maxLines: 1,
              style: TvControlsType.detail.copyWith(
                color: TvPlayerChrome.paper.withValues(alpha: 0.7),
              ),
            ),
        ],
      ),
    );
  }

  static Widget _outline(Color color, double width, double radius) =>
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: color, width: width),
        ),
      );
}

BoxDecoration _cardFill({required bool focused, bool current = false}) =>
    BoxDecoration(
      color: focused
          ? TvPlayerChrome.paper
          : current
          ? const Color(0xFF4A4A4A)
          : const Color(0xFF262626),
      borderRadius: BorderRadius.circular(12),
    );

BoxDecoration _cardEdge({required bool focused, bool current = false}) =>
    BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: focused
            ? AppColorScheme.accent
            : Colors.white.withValues(alpha: current ? 0.4 : 0.14),
        width: focused ? 3 : 1,
      ),
    );

/// A chapter of a title that has no pictures: its time and its name.
class TvTextCard extends StatelessWidget {
  const TvTextCard({
    super.key,
    required this.name,
    required this.time,
    required this.focused,
    required this.onPressed,
    this.nowPlaying,
  });

  static const width = 198.0;
  static const _height = 115.2;

  final String name;
  final String time;
  final bool focused;
  final VoidCallback onPressed;
  final String? nowPlaying;

  @override
  Widget build(BuildContext context) {
    final ink = focused ? TvPlayerChrome.ink : TvPlayerChrome.paper;
    final detail = TvControlsType.detail.copyWith(
      color: ink.withValues(alpha: 0.74),
    );
    final current = nowPlaying != null;
    return _semanticCard(
      [name, time, ?nowPlaying].join(', '),
      onPressed,
      focused: focused,
      selected: current,
      child: Container(
        height: _height,
        padding: const EdgeInsets.symmetric(horizontal: 13.2, vertical: 10.8),
        decoration: _cardFill(focused: focused, current: current),
        foregroundDecoration: _cardEdge(focused: focused, current: current),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(time, style: detail)),
                if (nowPlaying case final caption?) Text(caption, style: detail),
              ],
            ),
            const SizedBox(height: 4.8),
            Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TvControlsType.cardName.copyWith(color: ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// An episode that plays instead of this one. Its picture stands on a solid
/// card with a play mark, so nobody takes it for a chapter.
class TvEpisodeCard extends StatelessWidget {
  const TvEpisodeCard({
    super.key,
    required this.title,
    required this.focused,
    required this.onPressed,
    this.mark,
    this.runtime,
    this.picture,
  });

  static const width = 180.0;
  static const _height = 164.4;

  final String title;

  /// "E3".
  final String? mark;
  final String? runtime;
  final bool focused;
  final VoidCallback onPressed;
  final Widget? picture;

  @override
  Widget build(BuildContext context) {
    final ink = focused ? TvPlayerChrome.ink : TvPlayerChrome.paper;
    return _semanticCard(
      [?mark, title, ?runtime].join(', '),
      onPressed,
      focused: focused,
      child: Container(
        height: _height,
        decoration: _cardFill(focused: focused),
        foregroundDecoration: _cardEdge(focused: focused),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 96,
              child: picture ?? const ColoredBox(color: _pictureRest),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6.6, 5.4, 9.6, 0),
              child: Row(
                children: [
                  Icon(Icons.play_arrow_rounded, size: 16.8, color: ink),
                  const SizedBox(width: 3.6),
                  Expanded(
                    child: Text(
                      mark ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TvControlsType.card.copyWith(
                        color: ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (runtime case final runtime?)
                    Text(
                      runtime,
                      style: TvControlsType.detail.copyWith(
                        color: ink.withValues(alpha: 0.74),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(9.6, 2.4, 9.6, 0),
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TvControlsType.card.copyWith(color: ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What plays in a few lines. OK opens all of it.
class TvInfoCard extends StatelessWidget {
  const TvInfoCard({
    super.key,
    required this.overview,
    required this.facts,
    required this.hint,
    required this.focused,
    required this.onPressed,
  });

  static const reach = 12.0;

  final String? overview;
  final List<(String, String)> facts;
  final String hint;
  final bool focused;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final fact = TvControlsType.button.copyWith(
      fontWeight: FontWeight.w500,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final faint = TvPlayerChrome.paper.withValues(alpha: 0.66);
    return Semantics(
      button: true,
      focused: focused,
      hint: hint,
      onTap: onPressed,
      child: GestureDetector(
        onTap: onPressed,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: reach,
            vertical: 8.4,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: focused ? const Color(0x21FFFFFF) : null,
          ),
          foregroundDecoration: focused
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColorScheme.accent,
                    width: TvPlayerChrome.focusBorder,
                  ),
                )
              : null,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (overview case final overview?
                        when overview.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8.4),
                        child: Text(
                          overview,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: TvControlsType.cardName.copyWith(
                            height: 21.6 / 15.6,
                            fontWeight: FontWeight.w400,
                            color: TvPlayerChrome.paper.withValues(
                              alpha: 0.86,
                            ),
                          ),
                        ),
                      ),
                    ExcludeSemantics(
                      child: Text(
                        hint,
                        style: TvControlsType.detail.copyWith(
                          color: focused ? faint : Colors.transparent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 42),
              SizedBox(
                width: 456,
                child: Column(
                  children: [
                    for (final (label, value) in facts)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4.8),
                        child: Row(
                          children: [
                            Text(
                              label,
                              style: fact.copyWith(
                                color: faint,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              child: Text(
                                value,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: fact,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
