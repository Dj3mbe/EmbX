import 'dart:async';
import 'dart:math' as math;

import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../../data/models/calendar_episode.dart';
import '../../../data/services/episode_calendar.dart';
import '../../../l10n/app_localizations.dart';
import '../../../preference/preference_constants.dart' show CalendarList;
import '../../../preference/user_preferences.dart';
import '../../../util/artwork_request_size.dart';
import '../../../util/clock_format.dart';
import '../../../util/date_format_util.dart';
import '../../navigation/destinations.dart';
import '../../navigation/route_lifecycle_observer.dart';
import '../../theme/focus_foreground.dart';
import '../../widgets/bottom_nav/bottom_navbar.dart';
import '../../widgets/bounded_network_image.dart';
import '../../widgets/embx_spinner.dart';
import '../../widgets/login_scaffold.dart' show PhoneGlow;
import '../../widgets/navigation_layout.dart';
import '../browse/phone/phone_library_header.dart';
import '../detail/phone/phone_detail_parts.dart';
import 'calendar_common.dart' show calendarChromeInsets;
import 'episode_calendar_common.dart';

/// The TV's Calendar on a phone: Following and Trending, the whole week on one
/// line, and from the picked day on a line for each show.
class PhoneCalendarScreen extends StatefulWidget {
  const PhoneCalendarScreen({super.key});

  @override
  State<PhoneCalendarScreen> createState() => _PhoneCalendarScreenState();
}

class _PhoneCalendarScreenState extends State<PhoneCalendarScreen>
    with RouteAware {
  static const _aWeek = Duration(days: 7);

  final _prefs = GetIt.instance<UserPreferences>();
  late EpisodeCalendar _calendar = calendarOf(
    _prefs.get(UserPreferences.calendarList),
  );

  ModalRoute<dynamic>? _route;
  DateTime _picked = EpisodeCalendar.today;

  @override
  void initState() {
    super.initState();
    _calendar.addListener(_onCalendar);
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == null || route == _route) return;
    if (_route != null) routeLifecycleObserver.unsubscribe(this);
    _route = route;
    routeLifecycleObserver.subscribe(this, route);
  }

  @override
  void dispose() {
    routeLifecycleObserver.unsubscribe(this);
    _calendar.removeListener(_onCalendar);
    super.dispose();
  }

  @override
  void didPopNext() => _load();

  void _load() => unawaited(_calendar.load(_prefs.effectiveTmdbApiKey));

  void _onCalendar() {
    if (mounted) setState(() {});
  }

  void _showList(CalendarList list) {
    if (list == _calendar.list) return;
    _calendar.removeListener(_onCalendar);
    _calendar = calendarOf(list)..addListener(_onCalendar);
    unawaited(_prefs.set(UserPreferences.calendarList, list));
    _load();
    setState(() {});
  }

  DateTime _weekOf(DateTime day) => calendarWeekOf(context, _prefs, day);

  void _pick(DateTime day) => setState(() => _picked = day);

  /// The week [by] on, open on today when it holds it, else on its first day.
  void _openWeek(Duration by) {
    final week = _weekOf(_picked).add(by);
    final today = EpisodeCalendar.today;
    _pick(_weekOf(today) == week ? today : week);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final padding = MediaQuery.paddingOf(context);
    final side = 16 + math.max<double>(padding.left, padding.right);
    final week = _weekOf(_picked);
    final days = [for (var i = 0; i < 7; i++) week.add(Duration(days: i))];
    final month = _MonthLine(
      // The middle day names the month a week across two is mostly in.
      month: formatMonthYear(days[3], locale: l10n.localeName),
      onPrevious: () => _openWeek(-_aWeek),
      onNext: () => _openWeek(_aWeek),
      onToday: days.contains(EpisodeCalendar.today)
          ? null
          : () => _pick(EpisodeCalendar.today),
    );
    final lists = [
      for (final list in CalendarList.values)
        PhonePill(
          label: calendarListLabel(l10n, list),
          selected: list == _calendar.list,
          onTap: () => _showList(list),
        ),
    ];
    final tvMenu = NavigationLayout.showsPhoneTvMenu;
    final short = PhoneDetail.isShort(context);
    return Scaffold(
      backgroundColor: AppColorScheme.background,
      body: NavigationLayout(
        activeRoute: Destinations.calendar,
        pinTopToolbar: true,
        showsPhoneTopBar: tvMenu,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const PhoneGlow(),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (NavigationLayout.usesBottomNavbar)
                  PhoneLibraryHeader(
                    underTopBar: tvMenu,
                    title: tvMenu ? '' : l10n.calendar,
                    tabs: short ? const [] : lists,
                    pills: const [],
                    // On its side the phone has the one line for both.
                    field: short
                        ? Row(
                            spacing: 8,
                            children: [
                              ...lists,
                              Expanded(child: month),
                            ],
                          )
                        : month,
                  )
                else
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      side,
                      calendarChromeInsets(context).top,
                      side,
                      8,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [
                        PhonePillRow(padding: EdgeInsets.zero, children: lists),
                        month,
                      ],
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(side, 6, side, 12),
                  child: Row(
                    children: [
                      for (final (i, day) in days.indexed) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: _DayCell(
                            day: day,
                            picked: day == _picked,
                            hasShows: _calendar.on(day).isNotEmpty,
                            onTap: () => _pick(day),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(child: _buildDays(l10n, days, side)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDays(AppLocalizations l10n, List<DateTime> days, double side) {
    if (days.any((day) => _calendar.on(day).isNotEmpty)) {
      return _DayList(
        // Back at the top for another day or list.
        key: ValueKey((_calendar.list, _picked)),
        calendar: _calendar,
        days: [
          for (final day in days)
            if (day == _picked ||
                day.isAfter(_picked) && _calendar.on(day).isNotEmpty)
              day,
        ],
        side: side,
        use24Hour: _prefs.get(UserPreferences.use24HourClock),
      );
    }
    if (_calendar.isLoading) return const Center(child: EmbxSpinner());
    if (_calendar.failed) {
      return _Message(
        title: l10n.calendarProblemFailed,
        button: PhonePill(
          icon: Icons.refresh_rounded,
          label: l10n.retry,
          onTap: () {
            _load();
            setState(() {});
          },
        ),
      );
    }
    final (:title, :body) = calendarEmptyText(l10n, _calendar);
    final next = _calendar.firstAfter(days.last);
    return _Message(
      title: title,
      body: body,
      button: next == null
          ? null
          : PhonePill(
              icon: Icons.event_rounded,
              label: l10n.calendarNextShow(
                next.show.name,
                formatDayHeading(next.episode.day, locale: l10n.localeName),
              ),
              onTap: () => _pick(next.episode.day),
            ),
    );
  }
}

class _MonthLine extends StatelessWidget {
  const _MonthLine({
    required this.month,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
  });

  final String month;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  /// Null in the week that holds today.
  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            month,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: PhoneDetail.text,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (onToday case final onToday?) ...[
          PhonePill(label: l10n.upcomingEpisodeToday, onTap: onToday),
          const SizedBox(width: 8),
        ],
        PhoneRoundButton(
          icon: Icons.chevron_left_rounded,
          label: l10n.calendarPreviousWeek,
          onTap: onPrevious,
        ),
        const SizedBox(width: 8),
        PhoneRoundButton(
          icon: Icons.chevron_right_rounded,
          label: l10n.calendarNextWeek,
          onTap: onNext,
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.picked,
    required this.hasShows,
    required this.onTap,
  });

  final DateTime day;
  final bool picked;
  final bool hasShows;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context).localeName;
    final fill = AppColorScheme.buttonFocused;
    final ink = picked ? readableOnFocusFill(fill) : PhoneDetail.text;
    final isToday = day == EpisodeCalendar.today;
    return Semantics(
      button: true,
      selected: picked,
      label: formatDayHeading(day, locale: locale),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: picked ? fill : PhoneDetail.text.withValues(alpha: 0.075),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: picked
              ? BorderSide.none
              : BorderSide(
                  color: PhoneDetail.text.withValues(
                    alpha: isToday ? 0.45 : 0.12,
                  ),
                ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 64,
            // The cell is a fixed size, so large text shrinks to it.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Text(
                    formatWeekday(day, locale: locale),
                    style: TextStyle(
                      color: ink.withValues(alpha: 0.7),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${day.day}',
                    style: TextStyle(
                      color: ink,
                      fontSize: 18,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: hasShows ? ink : Colors.transparent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DayList extends StatelessWidget {
  const _DayList({
    super.key,
    required this.calendar,
    required this.days,
    required this.side,
    required this.use24Hour,
  });

  final EpisodeCalendar calendar;
  final List<DateTime> days;
  final double side;
  final bool use24Hour;

  static const _columnGap = 22.0;

  /// The narrowest a show's line gets before it takes one column fewer.
  static const _lineWidth = 300.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final width = MediaQuery.sizeOf(context).width - side * 2;
    final columns = width < 560
        ? 1
        : ((width + _columnGap) ~/ (_lineWidth + _columnGap)).clamp(2, 3);
    final lineWidth = (width - _columnGap * (columns - 1)) / columns;
    return BottomNavPadded(
      fallback: 24 + MediaQuery.paddingOf(context).bottom,
      builder: (context, bottom) => ListView.builder(
        padding: EdgeInsets.fromLTRB(side, 4, side, bottom),
        itemCount: days.length,
        itemBuilder: (context, index) {
          final day = days[index];
          final cards = calendar.on(day);
          return Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  day == EpisodeCalendar.today
                      ? l10n.upcomingEpisodeToday
                      : formatDayHeading(day, locale: l10n.localeName),
                  style: PhoneDetail.headingStyle,
                ),
                const SizedBox(height: 10),
                if (cards.isEmpty)
                  Text(
                    l10n.calendarNothingScheduled,
                    style: TextStyle(color: PhoneDetail.faint, fontSize: 15),
                  )
                else
                  Wrap(
                    spacing: _columnGap,
                    runSpacing: 11,
                    children: [
                      for (final card in cards)
                        SizedBox(
                          width: lineWidth,
                          child: _ShowLine(
                            card: card,
                            use24Hour: use24Hour,
                            onTap: () =>
                                openCalendarCard(context, calendar, card),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The poster, the show over "S2 E5 · Title", any premiere tag, and the time.
class _ShowLine extends StatelessWidget {
  const _ShowLine({
    required this.card,
    required this.use24Hour,
    required this.onTap,
  });

  final CalendarCard card;
  final bool use24Hour;
  final VoidCallback onTap;

  static const _posterWidth = 58.0;

  @override
  Widget build(BuildContext context) {
    final CalendarCard(:show, :episode) = card;
    final tag = calendarPremiereLabel(
      AppLocalizations.of(context),
      episode.premiere,
    );
    final subtitle = [
      'S${episode.season} E${episode.number}',
      if (episode.title case final title? when title.isNotEmpty) title,
    ].join(' · ');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: SizedBox(
              width: _posterWidth,
              height: _posterWidth * 1.5,
              child: BoundedNetworkImage(
                imageUrl: calendarPosterUrl(
                  show,
                  artworkPhysicalPixels(
                    _posterWidth,
                    MediaQuery.devicePixelRatioOf(context),
                  ),
                ),
                sourceAspectRatio: 2 / 3,
                errorBuilder: (_, _, _) => ColoredBox(
                  color: PhoneDetail.fill,
                  child: Icon(Icons.tv_rounded, color: PhoneDetail.faint),
                ),
              ),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  show.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: PhoneDetail.text,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: PhoneDetail.faint, fontSize: 13),
                ),
                if (tag != null) ...[
                  const SizedBox(height: 6),
                  _Tag(tag.toUpperCase()),
                ],
              ],
            ),
          ),
          if (show.airTime case final minutes?) ...[
            const SizedBox(width: 10),
            Text(
              formatClockTime(
                DateTime(2000, 1, 1, minutes ~/ 60, minutes % 60),
                use24Hour: use24Hour,
              ),
              style: TextStyle(
                color: PhoneDetail.soft,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final fill = AppColorScheme.buttonFocused;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: readableOnFocusFill(fill),
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

/// What stands in for the days when there are none to show.
class _Message extends StatelessWidget {
  const _Message({required this.title, this.body, this.button});

  final String title;
  final String? body;
  final Widget? button;

  @override
  Widget build(BuildContext context) => BottomNavPadded(
    fallback: 24,
    builder: (context, bottom) => Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(40, 0, 40, bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: PhoneDetail.text,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (body case final body?) ...[
              const SizedBox(height: 6),
              Text(
                body,
                textAlign: TextAlign.center,
                style: TextStyle(color: PhoneDetail.faint, fontSize: 14),
              ),
            ],
            if (button case final button?) ...[
              const SizedBox(height: 18),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: button,
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
