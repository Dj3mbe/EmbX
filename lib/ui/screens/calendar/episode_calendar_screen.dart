import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:embx_design/embx_design.dart';

import '../../../data/models/calendar_episode.dart';
import '../../../data/services/episode_calendar.dart';
import '../../../l10n/app_localizations.dart';
import '../../../preference/preference_constants.dart' show CalendarList;
import '../../../preference/user_preferences.dart';
import '../../../util/artwork_request_size.dart';
import '../../../util/clock_format.dart';
import '../../../util/date_format_util.dart';
import '../../../util/focus/dpad_keys.dart';
import '../../../util/focus/input_mode_tracker.dart';
import '../../../util/platform_detection.dart';
import '../../../util/tv_ui_scale.dart';
import '../../../util/wheel_scroll_controller.dart';
import '../../mixins/focus_state_mixin.dart';
import '../../navigation/destinations.dart';
import '../../navigation/route_lifecycle_observer.dart';
import '../../theme/focus_foreground.dart';
import '../../widgets/baked_gradient.dart';
import '../../widgets/bounded_network_image.dart';
import '../../widgets/embx_spinner.dart';
import '../../widgets/focus/hub_focus_memory.dart';
import '../../widgets/focus/locked_focus_row.dart';
import '../../widgets/focus/request_initial_focus.dart';
import '../../widgets/navigation_layout.dart';
import '../../widgets/pc_pointed.dart';
import '../../widgets/pc_row_arrows.dart';
import '../../widgets/pc_scrollbar.dart';
import '../../widgets/settings/embx_settings_style.dart'
    show EmbxSettingsMetrics;
import '../browse/library_bk_panels.dart';
import 'calendar_common.dart' show calendarChromeInsets;
import 'episode_calendar_common.dart';

/// BK's Calendar (TvCalendarScreen.kt): Following and Trending and a week strip
/// that stay put over a heading and a row of posters for each day.
class EpisodeCalendarScreen extends StatefulWidget {
  const EpisodeCalendarScreen({super.key});

  @override
  State<EpisodeCalendarScreen> createState() => _EpisodeCalendarScreenState();
}

class _EpisodeCalendarScreenState extends State<EpisodeCalendarScreen>
    with RouteAware {
  static const _scrollTime = Duration(milliseconds: 220);

  final _prefs = GetIt.instance<UserPreferences>();
  late EpisodeCalendar _calendar = calendarOf(
    _prefs.get(UserPreferences.calendarList),
  );
  final _listNodes = {
    for (final list in CalendarList.values)
      list: FocusNode(debugLabel: 'Calendar ${list.name}'),
  };
  final _previousNode = FocusNode(debugLabel: 'CalendarPreviousWeek');
  final _nextNode = FocusNode(debugLabel: 'CalendarNextWeek');
  final _todayNode = FocusNode(debugLabel: 'CalendarToday');
  final _retryNode = FocusNode(debugLabel: 'CalendarRetry');
  final _upcomingNode = FocusNode(debugLabel: 'CalendarUpcoming');
  final _dayNodes = [
    for (var i = 0; i < 7; i++) FocusNode(debugLabel: 'CalendarDay$i'),
  ];

  /// The day lit in the strip: the one picked, then the one browsed.
  final _selected = ValueNotifier(0);
  final _hubKeys = <String>{};

  late final ScrollController _scroll;
  late final FocusNode _firstNode;
  late DateTime _week;
  List<GlobalKey<_DayShelfState>> _shelves = const [];
  ModalRoute<dynamic>? _route;
  _Metrics _metrics = const _Metrics(TextScaler.noScaling);

  /// The day at the top of the list.
  int _anchor = 0;

  /// How far a mouse has scrolled the list past the top of that day.
  double _past = 0;

  /// The list is on its way to a day that was picked.
  bool _bound = false;

  /// The day the viewer came down into. Up from it goes back to the strip.
  int _entry = 0;

  bool _started = false;

  @override
  void initState() {
    super.initState();
    _calendar.addListener(_onCalendar);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _metrics = _Metrics(MediaQuery.textScalerOf(context));
    if (!_started) {
      _started = true;
      _openWeek(_weekOf(EpisodeCalendar.today));
      _firstNode = _dayNodes[_anchor];
      _scroll = WheelScrollController(
        initialScrollOffset: _offsetOf(_anchor),
        keepScrollOffset: false,
      );
      if (PlatformDetection.isPc) _scroll.addListener(_followScroll);
      _load();
    }
    final route = ModalRoute.of(context);
    if (route == null || route == _route) return;
    if (_route != null) routeLifecycleObserver.unsubscribe(this);
    _route = route;
    routeLifecycleObserver.subscribe(this, route);
  }

  @override
  void didPopNext() => _load();

  void _load() => unawaited(_calendar.load(_prefs.effectiveTmdbApiKey));

  @override
  void dispose() {
    routeLifecycleObserver.unsubscribe(this);
    _calendar.removeListener(_onCalendar);
    _hubKeys.forEach(HubFocusMemory.clear);
    _scroll.dispose();
    _selected.dispose();
    for (final node in [
      _previousNode,
      _nextNode,
      _todayNode,
      _retryNode,
      _upcomingNode,
      ..._listNodes.values,
      ..._dayNodes,
    ]) {
      node.dispose();
    }
    super.dispose();
  }

  /// Days above the one on screen can gain or lose their posters, so the list
  /// moves with them and the viewer's day stays where it is.
  void _onCalendar() {
    if (!mounted) return;
    _settleOnAnchor();
    setState(() {});
  }

  /// Changes to [list], on the day that is lit.
  void _showList(CalendarList list) {
    if (list == _calendar.list) return;
    _calendar.removeListener(_onCalendar);
    _calendar = calendarOf(list)..addListener(_onCalendar);
    unawaited(_prefs.set(UserPreferences.calendarList, list));
    _openAt(_selected.value);
    _settleOnAnchor();
    _load();
    setState(() {});
  }

  // Weeks

  DateTime _weekOf(DateTime day) => calendarWeekOf(context, _prefs, day);

  DateTime _dayAt(int index) => _week.add(Duration(days: index));

  bool get _isCurrentWeek => _week == _weekOf(EpisodeCalendar.today);

  /// Shows the week from [week], on today when it holds it, else on its first
  /// day.
  void _openWeek(DateTime week) {
    _week = week;
    final today = EpisodeCalendar.today.difference(week).inDays;
    _openAt(today >= 0 && today < 7 ? today : 0);
  }

  /// Starts the list of days afresh, on [day] of the week.
  void _openAt(int day) {
    _anchor = _entry = _selected.value = day;
    _past = 0;
    _shelves = [for (var i = 0; i < 7; i++) GlobalKey<_DayShelfState>()];
  }

  /// Puts the list on its day at once, as part of the coming rebuild.
  void _settleOnAnchor() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final target = _offsetOf(_anchor) + _past;
    if ((position.pixels - target).abs() <= 0.5) return;
    // Ends any scroll under way.
    _scroll.jumpTo(position.pixels);
    position.correctPixels(target);
  }

  void _changeWeek(DateTime week) {
    _openWeek(week);
    _settleOnAnchor();
    setState(() {});
  }

  void _goToToday() {
    _changeWeek(_weekOf(EpisodeCalendar.today));
    _dayNodes[_selected.value].requestFocus();
  }

  // Days

  bool _hasCards(int index) => _calendar.on(_dayAt(index)).isNotEmpty;

  double _offsetOf(int index) {
    var offset = 0.0;
    for (var i = 0; i < index; i++) {
      offset += _metrics.dayExtent(hasCards: _hasCards(i));
    }
    return offset;
  }

  void _scrollToDay(int index) {
    _anchor = index;
    _past = 0;
    if (!_scroll.hasClients) return;
    _bound = true;
    unawaited(
      _scroll
          .animateTo(
            _offsetOf(index),
            duration: _scrollTime,
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() => _bound = false),
    );
  }

  /// Lights the day a mouse has scrolled to, and holds the list there when
  /// shows arrive.
  void _followScroll() {
    if (_bound || !InputModeTracker.pointerInUse) return;
    final pixels = _scroll.position.pixels;
    var day = 0;
    while (day < 6 && _offsetOf(day + 1) <= pixels + 1) {
      day++;
    }
    _anchor = day;
    _past = pixels - _offsetOf(day);
    if (_selected.value != day) _selected.value = day;
  }

  void _focusDay(int index) {
    final shelf = _shelves[index].currentState;
    if (shelf != null) {
      _scrollToDay(index);
      shelf.focus();
      return;
    }
    // Too far down to be built yet.
    _anchor = index;
    _past = 0;
    _scroll.jumpTo(_offsetOf(index));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _shelves[index].currentState?.focus();
    });
  }

  void _pickDay(int index) {
    _selected.value = index;
    _scrollToDay(index);
  }

  /// Down from the strip: the picked day's shows, or when it has none the next
  /// day's that does, or the last one's before it.
  void _enterDays() {
    final picked = _selected.value;
    final days = [
      for (var i = picked; i < 7; i++) i,
      for (var i = picked - 1; i >= 0; i--) i,
    ];
    final day = days.where(_hasCards).firstOrNull;
    if (day != null) {
      _entry = day;
      _focusDay(day);
    } else if (_retryNode.context != null) {
      _retryNode.requestFocus();
    } else if (_upcomingNode.context != null) {
      _upcomingNode.requestFocus();
    }
  }

  /// Opens the week of [day], on its shows.
  void _goToDay(DateTime day) {
    _changeWeek(_weekOf(day));
    final index = day.difference(_week).inDays;
    _entry = _selected.value = index;
    // The list takes the new week before a day in it can take focus.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusDay(index);
    });
  }

  void _focusStrip() => _dayNodes[_selected.value].requestFocus();

  bool _leaveDay(int index, bool isUp) {
    if (isUp) {
      final above = index <= _entry
          ? null
          : [for (var i = index - 1; i >= 0; i--) i].where(_hasCards).firstOrNull;
      if (above == null) {
        _focusStrip();
      } else {
        _focusDay(above);
      }
    } else {
      final below = [
        for (var i = index + 1; i < 7; i++) i,
      ].where(_hasCards).firstOrNull;
      if (below != null) _focusDay(below);
    }
    return true;
  }

  // Layout

  @override
  Widget build(BuildContext context) {
    final insets = calendarChromeInsets(context);
    return RequestInitialFocus(
      targetNode: _firstNode,
      child: Scaffold(
        backgroundColor: EmbxSettingsMetrics.background,
        body: NavigationLayout(
          activeRoute: Destinations.calendar,
          pinTopToolbar: true,
          child: Stack(
            children: [
              const Positioned.fill(child: _Backdrop()),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      insets.left,
                      insets.top,
                      insets.right,
                      tvPx(30),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildLists(context),
                        SizedBox(height: tvPx(22)),
                        _buildStrip(context),
                      ],
                    ),
                  ),
                  Expanded(child: _buildDays(context, insets)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Following and Trending in one capsule.
  Widget _buildLists(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void step(CalendarList from, int by) {
      final to = from.index + by;
      if (to >= 0 && to < CalendarList.values.length) {
        _listNodes[CalendarList.values[to]]!.requestFocus();
      }
    }

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        padding: EdgeInsets.all(tvPx(7)),
        decoration: BoxDecoration(
          color: AppColorScheme.onSurface.withValues(alpha: 0.08),
          borderRadius: AppRadius.circular(100),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: tvPx(7),
          children: [
            for (final list in CalendarList.values)
              _StripCell(
                focusNode: _listNodes[list]!,
                label: calendarListLabel(l10n, list),
                selected: list == _calendar.list,
                onPressed: () => _showList(list),
                onStep: (by) => step(list, by),
                onDown: _focusStrip,
                builder: (focused) => _PillFace(
                  label: calendarListLabel(l10n, list),
                  focused: focused,
                  selected: list == _calendar.list,
                  restFill: Colors.transparent,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStrip(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final nodes = [
      _previousNode,
      ..._dayNodes,
      _nextNode,
      if (!_isCurrentWeek) _todayNode,
    ];
    void step(FocusNode from, int by) {
      final to = nodes.indexOf(from) + by;
      if (to >= 0 && to < nodes.length) nodes[to].requestFocus();
    }

    Widget cell(
      FocusNode node, {
      required String label,
      required VoidCallback onPressed,
      required Widget Function(bool focused) builder,
    }) => _StripCell(
      focusNode: node,
      label: label,
      onPressed: onPressed,
      onStep: (by) => step(node, by),
      onUp: _listNodes[_calendar.list]!.requestFocus,
      onDown: _enterDays,
      builder: builder,
    );

    final gap = SizedBox(width: tvPx(16));
    return Row(
      children: [
        cell(
          _previousNode,
          label: l10n.calendarPreviousWeek,
          onPressed: () =>
              _changeWeek(_week.subtract(const Duration(days: 7))),
          builder: (focused) =>
              _ArrowFace(icon: Icons.chevron_left_rounded, focused: focused),
        ),
        SizedBox(width: tvPx(26)),
        ValueListenableBuilder(
          valueListenable: _selected,
          builder: (context, selected, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 7; i++) ...[
                if (i > 0) gap,
                cell(
                  _dayNodes[i],
                  label: formatDayHeading(_dayAt(i), locale: l10n.localeName),
                  onPressed: () => _pickDay(i),
                  builder: (focused) => _DayFace(
                    day: _dayAt(i),
                    focused: focused,
                    selected: i == selected,
                    isToday: _dayAt(i) == EpisodeCalendar.today,
                    hasShows: _hasCards(i),
                  ),
                ),
              ],
            ],
          ),
        ),
        SizedBox(width: tvPx(26)),
        cell(
          _nextNode,
          label: l10n.calendarNextWeek,
          onPressed: () => _changeWeek(_week.add(const Duration(days: 7))),
          builder: (focused) =>
              _ArrowFace(icon: Icons.chevron_right_rounded, focused: focused),
        ),
        if (!_isCurrentWeek) ...[
          SizedBox(width: tvPx(26)),
          cell(
            _todayNode,
            label: l10n.upcomingEpisodeToday,
            onPressed: _goToToday,
            builder: (focused) =>
                _PillFace(label: l10n.upcomingEpisodeToday, focused: focused),
          ),
        ],
        Expanded(
          child: Text(
            // The middle day names the month a week across two is mostly in.
            formatMonthYear(_dayAt(3), locale: l10n.localeName),
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: tvPx(31),
              fontWeight: FontWeight.w600,
              color: AppColorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDays(BuildContext context, EdgeInsets insets) {
    final l10n = AppLocalizations.of(context);
    final loading = _calendar.isLoading;
    final Widget? message;
    if ([for (var i = 0; i < 7; i++) i].any(_hasCards)) {
      message = null;
    } else if (loading) {
      message = const PageSpinner();
    } else if (_calendar.failed) {
      message = _buildFailed(l10n);
    } else {
      message = _buildEmptyWeek(l10n);
    }
    // The list stays laid out under a message, so it is on its day the moment
    // shows arrive.
    return Stack(
      fit: StackFit.expand,
      children: [
        Visibility.maintain(
          visible: message == null,
          child: _buildList(l10n, insets, loading: loading),
        ),
        ?message,
      ],
    );
  }

  Widget _buildList(
    AppLocalizations l10n,
    EdgeInsets insets, {
    required bool loading,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) => PcScrollbar.wrap(
        context,
        controller: _scroll,
        top: 4,
        page: ListView.builder(
          controller: _scroll,
          physics: const ClampingScrollPhysics(),
          // Any day can come to the top, the last included.
          padding: EdgeInsets.only(
            top: _Metrics.listTop,
            bottom: math.max(
              0,
              constraints.maxHeight -
                  _Metrics.listTop -
                  _metrics.dayExtent(hasCards: _hasCards(6)),
            ),
          ),
          itemCount: 7,
          itemExtentBuilder: (index, _) => index < 7
              ? _metrics.dayExtent(hasCards: _hasCards(index))
              : null,
          itemBuilder: (context, index) {
            final day = _dayAt(index);
            final hubKey =
                'calendar|${_calendar.list.name}|${day.toIso8601String()}';
            _hubKeys.add(hubKey);
            return _DayShelf(
              key: _shelves[index],
              heading: day == EpisodeCalendar.today
                  ? l10n.upcomingEpisodeToday
                  : formatDayHeading(day, locale: l10n.localeName),
              cards: _calendar.on(day),
              loading: loading,
              use24Hour: _prefs.get(UserPreferences.use24HourClock),
              metrics: _metrics,
              insets: insets,
              hubKey: hubKey,
              onFocused: () => _selected.value = index,
              onLeave: (isUp) => _leaveDay(index, isUp),
              onEmptied: _focusStrip,
              onOpen: (card) => openCalendarCard(context, _calendar, card),
            );
          },
        ),
      ),
    );
  }

  Widget _buildEmptyWeek(AppLocalizations l10n) {
    final next = _calendar.firstAfter(_dayAt(6));
    final (:title, :body) = calendarEmptyText(l10n, _calendar);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Message(title: title, body: body),
          if (next != null) ...[
            SizedBox(height: tvPx(28)),
            LibraryBkPill(
              focusNode: _upcomingNode,
              icon: Icons.event_rounded,
              label: l10n.calendarNextShow(
                next.show.name,
                formatDayHeading(next.episode.day, locale: l10n.localeName),
              ),
              onTap: () => _goToDay(next.episode.day),
              onUp: _focusStrip,
              onDown: () {},
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFailed(AppLocalizations l10n) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Message(title: l10n.calendarProblemFailed),
        SizedBox(height: tvPx(28)),
        LibraryBkPill(
          focusNode: _retryNode,
          icon: Icons.refresh_rounded,
          label: l10n.retry,
          onTap: () {
            _focusStrip();
            _load();
            setState(() {});
          },
          onUp: _focusStrip,
          onDown: () {},
        ),
      ],
    ),
  );
}

/// What stands in for the days when there are none to show.
class _Message extends StatelessWidget {
  const _Message({required this.title, this.body});

  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final ink = AppColorScheme.onSurface;
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: tvPx(31),
            fontWeight: FontWeight.w600,
            color: ink,
          ),
        ),
        if (body case final body?) ...[
          SizedBox(height: tvPx(14)),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: tvPx(27),
              color: ink.withValues(alpha: 0.62),
            ),
          ),
        ],
      ],
    );
  }
}

/// The list's measures. Every day is one of two heights, so the list knows
/// where each is without building it.
class _Metrics {
  const _Metrics(this._scaler);

  final TextScaler _scaler;

  static final listTop = tvPx(20);
  static final posterWidth = tvPx(249);
  static final posterHeight = tvPx(373);
  static final posterGap = tvPx(35);
  static final headingGap = tvPx(20);
  static final captionGap = tvPx(15);
  static final emptyGap = tvPx(17);

  static final headingSize = tvPx(40);
  static final titleSize = tvPx(29);
  static final subtitleSize = tvPx(23);
  static final emptySize = tvPx(31);

  double get headingHeight => _scaler.scale(headingSize) * 1.25;
  double get titleHeight => _scaler.scale(titleSize) * 1.24;
  double get subtitleHeight => _scaler.scale(subtitleSize) * 1.3;
  double get emptyHeight => _scaler.scale(emptySize) * 1.2;

  double get rowHeight =>
      posterHeight + captionGap + titleHeight + subtitleHeight;

  double dayExtent({required bool hasCards}) => hasCards
      ? headingHeight + headingGap + rowHeight + tvPx(54)
      : headingHeight + emptyGap + emptyHeight + tvPx(57);
}

/// The Settings canvas's glow of the accent, a little brighter, baked
/// so a weak stick doesn't shade it every frame.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    final accent = AppColorScheme.accent;
    return BakedGradient(
      gradient: RadialGradient(
        center: const Alignment(0, -1.16),
        // 0.72 of a 16:9 screen's width, in shortest sides.
        radius: 1.28,
        colors: [
          accent.withValues(alpha: 0.24),
          accent.withValues(alpha: 0.24 * 0.35),
          accent.withValues(alpha: 0),
        ],
        stops: const [0, 0.42, 1],
      ),
    );
  }
}

/// One stop of the week strip, or of the lists over it.
class _StripCell extends StatefulWidget {
  const _StripCell({
    required this.focusNode,
    required this.label,
    required this.onPressed,
    required this.onStep,
    required this.onDown,
    required this.builder,
    this.onUp,
    this.selected,
  });

  final FocusNode focusNode;
  final String label;

  /// Read aloud, where one of a group is.
  final bool? selected;
  final VoidCallback onPressed;

  /// Left and Right along the strip: -1 or 1.
  final ValueChanged<int> onStep;

  /// To the top bar when null.
  final VoidCallback? onUp;
  final VoidCallback onDown;
  final Widget Function(bool focused) builder;

  @override
  State<_StripCell> createState() => _StripCellState();
}

class _StripCellState extends State<_StripCell> {
  late bool _focused = widget.focusNode.hasFocus;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (isActivateKey(event)) {
      widget.onPressed();
      return KeyEventResult.handled;
    }
    if (!event.isActionable) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key.isLeftKey || key.isRightKey) {
      final ltr = Directionality.of(context) == TextDirection.ltr;
      widget.onStep(key.isRightKey == ltr ? 1 : -1);
      return KeyEventResult.handled;
    }
    if (key.isDownKey) {
      widget.onDown();
      return KeyEventResult.handled;
    }
    if (key.isUpKey) {
      if (widget.onUp case final onUp?) {
        onUp();
        return KeyEventResult.handled;
      }
      if (NavigationLayout.focusNavbar()) return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_focused, _build);

  Widget _build(bool lit) => Semantics(
    button: true,
    selected: widget.selected,
    label: widget.label,
    excludeSemantics: true,
    child: Focus(
      focusNode: widget.focusNode,
      onFocusChange: (focused) => setState(() => _focused = focused),
      onKeyEvent: _onKey,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: lit ? 1.06 : 1,
          duration: const Duration(milliseconds: 120),
          child: widget.builder(lit),
        ),
      ),
    ),
  );
}

final _ringWidth = tvPx(4);

class _ArrowFace extends StatelessWidget {
  const _ArrowFace({required this.icon, required this.focused});

  final IconData icon;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final fill = AppColorScheme.buttonFocused;
    final ink = AppColorScheme.onSurface;
    return Container(
      width: tvPx(47),
      height: tvPx(47),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: focused ? fill : ink.withValues(alpha: 0.08),
        border: focused
            ? AccentRing.all(color: userFocusColor(), width: _ringWidth)
            : null,
      ),
      child: Icon(
        icon,
        size: tvPx(34),
        color: focused ? readableOnFocusFill(fill) : ink.withValues(alpha: 0.7),
      ),
    );
  }
}

class _PillFace extends StatelessWidget {
  const _PillFace({
    required this.label,
    required this.focused,
    this.selected = false,
    this.restFill,
  });

  final String label;
  final bool focused;
  final bool selected;

  /// Behind it when it is neither focused nor selected.
  final Color? restFill;

  @override
  Widget build(BuildContext context) {
    final fill = AppColorScheme.buttonFocused;
    final ink = AppColorScheme.onSurface;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: tvPx(24), vertical: tvPx(12)),
      decoration: BoxDecoration(
        color: focused
            ? fill
            : selected
            ? AppColorScheme.selectedFill
            : restFill ?? ink.withValues(alpha: 0.08),
        borderRadius: AppRadius.circular(100),
        border: AccentRing.all(
          color: focused ? userFocusColor() : Colors.transparent,
          width: _ringWidth,
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          fontSize: tvPx(27),
          fontWeight: FontWeight.w600,
          color: focused
              ? readableOnFocusFill(fill)
              : selected
              ? AppColorScheme.selectedContent
              : ink.withValues(alpha: 0.82),
        ),
      ),
    );
  }
}

class _DayFace extends StatelessWidget {
  const _DayFace({
    required this.day,
    required this.focused,
    required this.selected,
    required this.isToday,
    required this.hasShows,
  });

  final DateTime day;
  final bool focused;
  final bool selected;
  final bool isToday;
  final bool hasShows;

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context).localeName;
    final focusFill = AppColorScheme.buttonFocused;
    final onSurface = AppColorScheme.onSurface;
    final ink = focused
        ? readableOnFocusFill(focusFill)
        : selected
        ? AppColorScheme.selectedContent
        : onSurface;
    return Container(
      width: tvPx(105),
      height: tvPx(120),
      decoration: BoxDecoration(
        color: focused
            ? focusFill
            : selected
            ? AppColorScheme.selectedFill
            : onSurface.withValues(alpha: 0.05),
        borderRadius: AppRadius.circular(tvPx(12)),
        border: AccentRing.all(
          color: focused
              ? userFocusColor()
              : selected
              ? AppColorScheme.selectedStroke.withValues(alpha: 0.55)
              : isToday
              ? onSurface.withValues(alpha: 0.35)
              : Colors.transparent,
          width: focused ? _ringWidth : tvPx(2),
        ),
      ),
      // The face is a fixed size, so large text shrinks to it.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              formatWeekday(day, locale: locale),
              style: TextStyle(
                fontSize: tvPx(23),
                height: 1.3,
                color: ink.withValues(alpha: 0.75),
              ),
            ),
            Text(
              '${day.day}',
              style: TextStyle(
                fontSize: tvPx(31),
                height: 1.25,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
            SizedBox(height: tvPx(7)),
            Container(
              width: tvPx(9),
              height: tvPx(9),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hasShows ? ink : Colors.transparent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A day's heading over its row of shows, or "Nothing scheduled".
class _DayShelf extends StatefulWidget {
  const _DayShelf({
    super.key,
    required this.heading,
    required this.cards,
    required this.loading,
    required this.use24Hour,
    required this.metrics,
    required this.insets,
    required this.hubKey,
    required this.onFocused,
    required this.onLeave,
    required this.onEmptied,
    required this.onOpen,
  });

  final String heading;
  final List<CalendarCard> cards;

  /// Shows may still arrive, so an empty day says nothing yet.
  final bool loading;
  final bool use24Hour;
  final _Metrics metrics;
  final EdgeInsets insets;
  final String hubKey;
  final VoidCallback onFocused;
  final bool Function(bool isUp) onLeave;

  /// The day lost its last show while it had focus.
  final VoidCallback onEmptied;
  final ValueChanged<CalendarCard> onOpen;

  @override
  State<_DayShelf> createState() => _DayShelfState();
}

class _DayShelfState extends State<_DayShelf> {
  final _row = GlobalKey<LockedFocusRowState<CalendarCard>>();

  void focus() => _row.currentState?.requestFocusFromMemory();

  @override
  void didUpdateWidget(_DayShelf oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.cards, widget.cards)) {
      _holdFocus(oldWidget.cards);
    }
  }

  /// Keeps focus on the same show when others land before it.
  void _holdFocus(List<CalendarCard> before) {
    final row = _row.currentState;
    if (row == null || !row.hasFocusedItem) return;
    if (widget.cards.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onEmptied();
      });
      return;
    }
    final at = row.focusedIndex;
    if (at >= before.length) return;
    final now = widget.cards.indexWhere((e) => e.key == before[at].key);
    if (now < 0 || now == at) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _row.currentState?.requestFocusAt(now);
    });
  }

  @override
  Widget build(BuildContext context) {
    final metrics = widget.metrics;
    final empty = widget.cards.isEmpty;
    final ink = AppColorScheme.onSurface;
    final muted = ink.withValues(alpha: 0.45);
    final inset = EdgeInsets.only(
      left: widget.insets.left,
      right: widget.insets.right,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: inset,
          child: SizedBox(
            height: metrics.headingHeight,
            child: Text(
              widget.heading,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: _Metrics.headingSize,
                height: 1.25,
                fontWeight: FontWeight.w700,
                color: empty ? muted : ink,
              ),
            ),
          ),
        ),
        if (empty) ...[
          SizedBox(height: _Metrics.emptyGap),
          if (!widget.loading)
            Padding(
              padding: inset,
              child: SizedBox(
                height: metrics.emptyHeight,
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: tvPx(31),
                      color: ink.withValues(alpha: 0.35),
                    ),
                    SizedBox(width: tvPx(16)),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context).calendarNothingScheduled,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: _Metrics.emptySize,
                          height: 1.2,
                          color: muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ] else ...[
          SizedBox(height: _Metrics.headingGap),
          PcRowArrows.wrap(
            edge: 14,
            below: metrics.rowHeight - _Metrics.posterHeight,
            LockedFocusRow<CalendarCard>(
              key: _row,
              items: widget.cards,
              itemKey: (card, _) => card.key,
              hubKey: widget.hubKey,
              itemExtent: _Metrics.posterWidth,
              itemSpacing: _Metrics.posterGap,
              height: metrics.rowHeight,
              padding: inset,
              clipBehavior: Clip.none,
              onFocusChange: (focused) {
                if (focused) widget.onFocused();
              },
              onTap: (_, card) => widget.onOpen(card),
              onVerticalNavigation: widget.onLeave,
              itemBuilder: (context, card, _, focused) => GestureDetector(
                onTap: () => widget.onOpen(card),
                child: PcPointed.wrap(
                  focused,
                  (lit) => _EpisodeCard(
                    show: card.show,
                    episode: card.episode,
                    use24Hour: widget.use24Hour,
                    metrics: metrics,
                    focused: lit,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The show's poster with its air time and premiere tag, over the show's name
/// and "S2 · E5 · Title".
class _EpisodeCard extends StatelessWidget {
  const _EpisodeCard({
    required this.show,
    required this.episode,
    required this.use24Hour,
    required this.metrics,
    required this.focused,
  });

  final CalendarShow show;
  final CalendarEpisode episode;
  final bool use24Hour;
  final _Metrics metrics;
  final bool focused;

  static final _ringInset = tvPx(7);

  @override
  Widget build(BuildContext context) {
    final ink = AppColorScheme.onSurface;
    final subtitle = [
      'S${episode.season}',
      'E${episode.number}',
      if (episode.title case final title? when title.isNotEmpty) title,
    ].join(' · ');
    return SizedBox(
      width: _Metrics.posterWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: _Metrics.posterWidth,
            height: _Metrics.posterHeight,
            child: _buildPoster(context),
          ),
          SizedBox(height: _Metrics.captionGap),
          SizedBox(
            height: metrics.titleHeight,
            child: Text(
              show.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: _Metrics.titleSize,
                height: 1.24,
                fontWeight: FontWeight.w600,
                color: focused ? ink : ink.withValues(alpha: 0.85),
              ),
            ),
          ),
          SizedBox(
            height: metrics.subtitleHeight,
            child: Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: _Metrics.subtitleSize,
                height: 1.3,
                color: ink.withValues(alpha: 0.75),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPoster(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final radius = ThemeRegistry.active.borders.cardRadius;
    final edge = tvPx(10);
    final tag = calendarPremiereLabel(l10n, episode.premiere);
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        ClipRRect(borderRadius: radius, child: _buildArt(context)),
        if (tag != null)
          PositionedDirectional(
            top: edge,
            start: edge,
            child: _Pill(
              text: tag.toUpperCase(),
              fill: Colors.white.withValues(alpha: 0.92),
              ink: Colors.black,
            ),
          ),
        if (show.airTime case final minutes?)
          PositionedDirectional(
            bottom: tvPx(12),
            end: edge,
            child: _Pill(
              text: formatClockTime(
                DateTime(2000, 1, 1, minutes ~/ 60, minutes % 60),
                use24Hour: use24Hour,
              ),
              fill: Colors.black.withValues(alpha: 0.8),
              ink: Colors.white,
            ),
          ),
        if (focused)
          Positioned(
            top: -_ringInset,
            bottom: -_ringInset,
            left: -_ringInset,
            right: -_ringInset,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius + AppRadius.circular(_ringInset),
                  border: AccentRing.all(
                    color: userFocusColor(),
                    width: math.max(
                      3,
                      ThemeRegistry.active.borders.focusBorder.width,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildArt(BuildContext context) {
    final blank = _NoPoster(title: show.name);
    final width = artworkPhysicalPixels(
      _Metrics.posterWidth,
      MediaQuery.devicePixelRatioOf(context),
    );
    return BoundedNetworkImage(
      imageUrl: calendarPosterUrl(show, width),
      sourceAspectRatio: 2 / 3,
      errorBuilder: (_, _, _) => blank,
    );
  }
}

/// The show's name where it has no poster.
class _NoPoster extends StatelessWidget {
  const _NoPoster({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColorScheme.onSurface.withValues(alpha: 0.08),
    child: Padding(
      padding: EdgeInsets.all(tvPx(20)),
      child: Center(
        child: Text(
          title,
          textAlign: TextAlign.center,
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: tvPx(31),
            fontWeight: FontWeight.w700,
            color: AppColorScheme.onSurface.withValues(alpha: 0.85),
          ),
        ),
      ),
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.fill, required this.ink});

  final String text;
  final Color fill;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: tvPx(14), vertical: tvPx(4)),
    decoration: BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(100),
    ),
    child: Text(
      text,
      maxLines: 1,
      style: TextStyle(
        fontSize: tvPx(21),
        height: 1.28,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
    ),
  );
}
