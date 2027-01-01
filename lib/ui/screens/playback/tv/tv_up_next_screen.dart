import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:embx_design/embx_design.dart';

import '../../../../data/models/aggregated_item.dart';
import '../../../../data/models/upcoming_episode_info.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../preference/user_preferences.dart';
import '../../../../util/calendar_days.dart';
import '../../../../util/date_format_util.dart';
import '../../../../util/focus/dpad_keys.dart';
import '../../../widgets/offline_aware_image.dart';
import '../../../widgets/pc_pointed.dart';
import '../../../widgets/pc_row_arrows.dart';
import '../../../widgets/watch_progress_line.dart';
import 'tv_player_chrome.dart';

// BK's full-screen Up Next on TV (TvNextUpOverlay in TvPlayerScreen.kt).
// Sizes are BK's dp scaled to the screen's width (960 dp across), so the
// layout matches BK on any canvas.

const _bkWidth = 960.0;

/// How long before an episode ends Up Next opens, and the most its countdown
/// runs, as in BK.
const tvUpNextLead = Duration(seconds: 30);

/// What is left of the episode under Up Next, and whether it's running.
typedef UpNextClock = ({Duration left, bool playing});

/// Room above BK's On Deck row, as a share of the height.
const _topShare = 375 / 540;

/// BK's On Deck row holds at most this many titles.
const tvOnDeckLimit = 12;

/// Where the video box sits, in a screen [size].
({double pad, double gap, Size pane}) _paneGeometry(Size size) {
  final u = size.width / _bkWidth;
  final pad = 80 * u;
  final gap = 20 * u;
  final card = (size.width - 2 * pad - 4 * gap) / 5;
  final paneWidth = card * 2 + gap;
  return (pad: pad, gap: gap, pane: Size(paneWidth, paneWidth * 9 / 16));
}

/// The art behind the Up Next screen: decoded tiny and stretched, so it reads
/// as soft colour and costs almost no memory, then darkened. It sits under
/// the video, which shows through in its [box], framed.
class TvUpNextBackdrop extends StatelessWidget {
  const TvUpNextBackdrop({super.key, required this.imageUrl, this.box});

  final String? imageUrl;
  final Rect? box;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    final box = this.box;
    return Positioned.fill(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final u = constraints.maxWidth / _bkWidth;
            return Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: AppColorScheme.background),
                if (url != null)
                  Transform.scale(
                    scale: 1.12,
                    child: OfflineAwareImage(
                      imageUrl: url,
                      cacheKey: 'up-next-backdrop:$url',
                      memCacheWidth: 48,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                      fadeInDuration: const Duration(milliseconds: 200),
                      errorWidget: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ColoredBox(
                  color: AppColorScheme.background.withValues(alpha: 0.6),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.55, 1],
                      colors: [Colors.transparent, Color(0xD9000000)],
                    ),
                  ),
                ),
                if (box != null)
                  // Square, like the picture, with room for the video view to
                  // land a pixel or two off without covering a side.
                  Positioned.fromRect(
                    rect: box.inflate(5 * u),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black,
                        border: Border.all(
                          color: AppColorScheme.onSurface.withValues(alpha: 0.16),
                          width: 1.5 * u,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// BK's Up Next screen: the next episode beside the video box, or, with no
/// [next], the Finished screen.
class TvUpNextScreen extends StatefulWidget {
  const TvUpNextScreen({
    super.key,
    required this.next,
    required this.videoEnded,
    required this.videoInBox,
    required this.timeoutMs,
    required this.primaryFocus,
    required this.onKeepWatching,
    required this.onExit,
    required this.onTimeout,
    required this.onVideoBox,
    required this.clock,
    this.openedByViewer = false,
    this.stillWatching = false,
    this.endedEarly = false,
    this.onPlayNext,
    this.airDate,
    this.onDeck = const [],
    this.onDeckArt,
    this.onPickOnDeck,
  });

  /// The episode that plays next; null shows the Finished screen.
  final AggregatedItem? next;

  /// True once the video has ended, so there's nothing to keep watching.
  final bool videoEnded;

  /// Opened with the player's own button. As in BK, no countdown runs until
  /// the video ends or auto-play is turned on here.
  final bool openedByViewer;

  /// Enough episodes started on their own in a row: as in BK, the screen runs
  /// no countdown and waits for a choice.
  final bool stillWatching;

  /// The video ran out before the episode's end, which the screen says.
  final bool endedEarly;

  /// False keeps the video full screen and dark behind the screen.
  final bool videoInBox;

  /// The countdown with auto-play on once the video has ended; 0 shows none.
  final int timeoutMs;

  /// While the video still plays, the countdown follows this instead.
  final ValueListenable<UpNextClock> clock;

  /// Play Next Up, or Exit Playback on the Finished screen.
  final FocusNode primaryFocus;
  final VoidCallback? onPlayNext;
  final VoidCallback onKeepWatching;
  final VoidCallback onExit;
  final VoidCallback onTimeout;

  /// Where the video goes, in this screen's coordinates; null for full screen.
  final ValueChanged<Rect?> onVideoBox;

  /// When the series' next episode airs, for the Finished screen.
  final UpcomingEpisodeInfo? airDate;

  /// BK's On Deck: other titles in progress, this show left out.
  final List<AggregatedItem> onDeck;

  /// A card's picture, already known; null draws a blank card.
  final String? Function(AggregatedItem item)? onDeckArt;

  /// Leaves the player and plays the picked title.
  final ValueChanged<AggregatedItem>? onPickOnDeck;

  @override
  State<TvUpNextScreen> createState() => _TvUpNextScreenState();
}

class _TvUpNextScreenState extends State<TvUpNextScreen>
    with SingleTickerProviderStateMixin {
  final _paneKey = GlobalKey();
  final _keepFocus = FocusNode(debugLabel: 'up_next_keep');
  final _exitFocus = FocusNode(debugLabel: 'up_next_exit');
  final _autoPlayFocus = FocusNode(debugLabel: 'up_next_auto_play');
  final _prefs = GetIt.instance<UserPreferences>();
  // Runs with the TV's animations turned off too: it is a timer.
  late final _countdown = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_onCountdownStatus);
  Duration _total = Duration.zero;
  late bool _held =
      widget.stillWatching || (widget.openedByViewer && !widget.videoEnded);
  List<FocusNode> _deckFocus = const [];
  // Which way focus last moved along On Deck, so the row scrolls that way.
  bool _deckMovedLeft = false;

  bool get _finished => widget.next == null;

  /// With auto-play off the screen waits for a choice, as in BK.
  bool get _counting =>
      !_held &&
      widget.timeoutMs > 0 &&
      _prefs.get(UserPreferences.autoplayNextEpisode);

  @override
  void initState() {
    super.initState();
    widget.clock.addListener(_followVideo);
    _syncDeckFocus();
    _restartCountdown();
  }

  /// One focus node per On Deck card, kept as the list arrives or changes.
  void _syncDeckFocus() {
    final want = widget.onDeck.length;
    if (_deckFocus.length == want) return;
    final kept = _deckFocus.take(want).toList();
    for (final node in _deckFocus.skip(want)) {
      node.dispose();
    }
    _deckFocus = [
      ...kept,
      for (var i = kept.length; i < want; i++)
        FocusNode(debugLabel: 'up_next_on_deck_$i'),
    ];
  }

  @override
  void didUpdateWidget(TvUpNextScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncDeckFocus();
    // Keep Watching goes when the video ends, so its focus moves up.
    if (widget.videoEnded && !oldWidget.videoEnded && _keepFocus.hasFocus) {
      widget.primaryFocus.requestFocus();
    }
    if (widget.videoEnded && _held && !widget.stillWatching) {
      _held = false;
      _restartCountdown();
      return;
    }
    // Paused in the last moments: the end still finishes the countdown.
    if (widget.videoEnded &&
        !oldWidget.videoEnded &&
        _counting &&
        !_countdown.isAnimating &&
        !_countdown.isCompleted) {
      _run(_total * (1 - _countdown.value));
    }
  }

  void _restartCountdown() {
    _countdown
      ..stop()
      ..value = 0;
    if (!_counting) return;
    if (widget.videoEnded) {
      _total = Duration(milliseconds: widget.timeoutMs);
      _run(_total);
      return;
    }
    final left = widget.clock.value.left;
    // Opened early by the viewer, it runs to the episode's end, as BK's does.
    _total = widget.openedByViewer || left < tvUpNextLead ? left : tvUpNextLead;
    if (_total <= Duration.zero) {
      _countdown.value = 1;
      return;
    }
    _followVideo();
  }

  /// Keeps the countdown no longer than what is left of the video, and holds
  /// it while the video is paused.
  void _followVideo() {
    if (!_counting || widget.videoEnded || _countdown.isCompleted) return;
    final clock = widget.clock.value;
    var remaining = _total * (1 - _countdown.value);
    if (remaining - clock.left > const Duration(milliseconds: 500)) {
      remaining = clock.left;
      _countdown.value =
          1 - math.max(0, remaining.inMicroseconds) / _total.inMicroseconds;
    }
    // A video finishing stops playing too; that isn't a pause.
    if (!clock.playing && clock.left > const Duration(seconds: 2)) {
      _countdown.stop();
    } else if (!_countdown.isAnimating) {
      _run(remaining);
    }
  }

  void _run(Duration remaining) {
    if (remaining <= Duration.zero) {
      _countdown.value = 1;
      return;
    }
    _countdown.animateTo(1, duration: remaining);
  }

  void _onCountdownStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    // Setting the value can complete it during a build.
    scheduleMicrotask(() {
      if (mounted && _counting && _countdown.isCompleted) widget.onTimeout();
    });
  }

  @override
  void dispose() {
    widget.clock.removeListener(_followVideo);
    _countdown.dispose();
    _keepFocus.dispose();
    _exitFocus.dispose();
    _autoPlayFocus.dispose();
    for (final node in _deckFocus) {
      node.dispose();
    }
    super.dispose();
  }

  /// The focusable rows, top to bottom; Up and Down move between rows, Left
  /// and Right along one.
  List<List<FocusNode>> get _rows => [
    [widget.primaryFocus],
    if (!_finished) ...[
      [if (!widget.videoEnded) _keepFocus, _exitFocus],
      [_autoPlayFocus],
    ],
    if (_deckFocus.isNotEmpty) _deckFocus,
  ];

  KeyEventResult _move(FocusNode from, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final rows = _rows;
    final row = rows.indexWhere((r) => r.contains(from));
    if (row < 0) return KeyEventResult.ignored;
    final col = rows[row].indexOf(from);
    FocusNode? target;
    if (key == LogicalKeyboardKey.arrowUp && row > 0) {
      final above = rows[row - 1];
      target = above[col.clamp(0, above.length - 1)];
    } else if (key == LogicalKeyboardKey.arrowDown && row < rows.length - 1) {
      final below = rows[row + 1];
      target = below[col.clamp(0, below.length - 1)];
    } else if (key == LogicalKeyboardKey.arrowLeft && col > 0) {
      _deckMovedLeft = true;
      target = rows[row][col - 1];
    } else if (key == LogicalKeyboardKey.arrowRight &&
        col < rows[row].length - 1) {
      _deckMovedLeft = false;
      target = rows[row][col + 1];
    } else if (!key.isDirectional) {
      return KeyEventResult.ignored;
    }
    target?.requestFocus();
    return KeyEventResult.handled;
  }

  void _reportVideoBox() {
    if (!mounted) return;
    if (!widget.videoInBox) {
      widget.onVideoBox(null);
      return;
    }
    final pane = _paneKey.currentContext?.findRenderObject() as RenderBox?;
    final root = context.findRenderObject() as RenderBox?;
    if (pane == null || root == null || !pane.hasSize) return;
    widget.onVideoBox(
      pane.localToGlobal(Offset.zero, ancestor: root) & pane.size,
    );
  }

  void _toggleAutoPlay() {
    unawaited(
      _prefs.set(
        UserPreferences.autoplayNextEpisode,
        !_prefs.get(UserPreferences.autoplayNextEpisode),
      ),
    );
    setState(() {
      _held = widget.stillWatching;
      _restartCountdown();
    });
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _reportVideoBox());
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final u = size.width / _bkWidth;
        final geometry = _paneGeometry(size);
        return Stack(
          children: [
            // The video stays full screen: darker where the text sits.
            if (!widget.videoInBox)
              const Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0x8C000000), Color(0xE6000000)],
                        stops: [0.2, 0.55],
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: geometry.pad,
              right: geometry.pad,
              top: 0,
              height: size.height * _topShare,
              child: Row(
                children: [
                  SizedBox(
                    key: _paneKey,
                    width: geometry.pane.width,
                    height: geometry.pane.height,
                  ),
                  SizedBox(width: geometry.gap),
                  Expanded(child: _buildPanel(context, u)),
                ],
              ),
            ),
            if (widget.onDeck.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: 28 * u,
                child: _buildOnDeck(context, geometry, u),
              ),
          ],
        );
      },
    );
  }

  Widget _buildPanel(BuildContext context, double u) {
    final l10n = AppLocalizations.of(context);
    final next = widget.next;
    final eyebrow = next == null
        ? l10n.finished
        : widget.endedEarly
        ? 'This video ended early'
        : widget.videoEnded
        ? l10n.upNextPlayingNext
        : l10n.upNext;
    final eyebrowStyle = TextStyle(
      fontSize: 14 * u,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.6 * u,
      color: AppColorScheme.accent,
    );
    final headingStyle = TextStyle(
      fontSize: 24 * u,
      height: 1.25,
      fontWeight: FontWeight.w600,
      color: AppColorScheme.onSurface,
    );
    final bodyStyle = TextStyle(
      fontSize: 14 * u,
      height: 1.5,
      color: AppColorScheme.onSurface.withValues(alpha: 0.58),
    );

    final children = <Widget>[
      Text(eyebrow.toUpperCase(), style: eyebrowStyle),
      SizedBox(height: 12 * u),
    ];
    if (next == null) {
      final airs = _airsLine(context, l10n);
      children.addAll([
        Text(l10n.upNextEndOfPlayback, style: headingStyle),
        SizedBox(height: 10 * u),
        Text(
          l10n.upNextNoNext,
          style: bodyStyle.copyWith(color: AppColorScheme.onSurface.withValues(alpha: 0.62)),
        ),
        if (airs != null)
          Text(
            airs,
            style: bodyStyle.copyWith(
              color: AppColorScheme.onSurface.withValues(alpha: 0.62),
            ),
          ),
        SizedBox(height: 22 * u),
        _actionRow(
          u,
          _UpNextPill(
            label: l10n.upNextExitPlayback,
            focusNode: widget.primaryFocus,
            minWidth: 160 * u,
            u: u,
            onPressed: widget.onExit,
            onKey: _move,
          ),
        ),
      ]);
    } else {
      children.addAll(_nextEpisode(next, l10n, u, headingStyle, bodyStyle));
      children.addAll([
        SizedBox(height: 22 * u),
        _actionRow(
          u,
          _UpNextPill(
            label: l10n.upNextPlayNow,
            focusNode: widget.primaryFocus,
            minWidth: 220 * u,
            u: u,
            onPressed: widget.onPlayNext,
            onKey: _move,
          ),
        ),
        SizedBox(height: 16 * u),
        Row(
          children: [
            if (!widget.videoEnded) ...[
              _UpNextPill(
                label: l10n.upNextKeepWatching,
                focusNode: _keepFocus,
                minWidth: 220 * u,
                u: u,
                onPressed: widget.onKeepWatching,
                onKey: _move,
              ),
              SizedBox(width: 16 * u),
            ],
            _UpNextPill(
              label: l10n.upNextExitPlayback,
              focusNode: _exitFocus,
              minWidth: 140 * u,
              u: u,
              onPressed: widget.onExit,
              onKey: _move,
            ),
          ],
        ),
        SizedBox(height: 14 * u),
        _AutoPlayPill(
          on: _prefs.get(UserPreferences.autoplayNextEpisode),
          focusNode: _autoPlayFocus,
          u: u,
          onPressed: _toggleAutoPlay,
          onKey: _move,
        ),
      ]);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  Widget _buildOnDeck(
    BuildContext context,
    ({double pad, double gap, Size pane}) geometry,
    double u,
  ) {
    final cardWidth = (geometry.pane.width - geometry.gap) / 2;
    final l10n = AppLocalizations.of(context);
    final items = widget.onDeck;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: geometry.pad),
          child: Text(
            l10n.upNextOnDeck,
            style: TextStyle(
              fontSize: 16 * u,
              fontWeight: FontWeight.w500,
              color: AppColorScheme.onSurface.withValues(alpha: 0.86),
            ),
          ),
        ),
        SizedBox(height: 10 * u),
        PcRowArrows.wrap(below: 40 * u, SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: geometry.pad),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < items.length && i < _deckFocus.length; i++)
                Padding(
                  padding: EdgeInsets.only(
                    right: i == items.length - 1 ? 0 : geometry.gap,
                  ),
                  child: _OnDeckCard(
                    item: items[i],
                    imageUrl: widget.onDeckArt?.call(items[i]),
                    width: cardWidth,
                    u: u,
                    focusNode: _deckFocus[i],
                    onPressed: () => widget.onPickOnDeck?.call(items[i]),
                    onKey: _move,
                    onFocused: _revealDeckCard,
                  ),
                ),
            ],
          ),
        )),
      ],
    );
  }

  /// Scrolls the row only as far as the focused card needs.
  void _revealDeckCard(BuildContext card) {
    unawaited(
      Scrollable.ensureVisible(
        card,
        duration: const Duration(milliseconds: 150),
        alignmentPolicy: _deckMovedLeft
            ? ScrollPositionAlignmentPolicy.keepVisibleAtStart
            : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ),
    );
  }

  /// The first button with the countdown ring beside it.
  Widget _actionRow(double u, Widget button) => Row(
    children: [
      button,
      if (_counting) ...[
        SizedBox(width: 20 * u),
        _CountdownRing(
          animation: _countdown,
          totalMs: _total.inMilliseconds,
          u: u,
        ),
      ],
    ],
  );

  List<Widget> _nextEpisode(
    AggregatedItem next,
    AppLocalizations l10n,
    double u,
    TextStyle headingStyle,
    TextStyle bodyStyle,
  ) {
    final isEpisode = next.type == 'Episode';
    final heading = isEpisode ? next.seriesName : next.name;
    final season = next.parentIndexNumber;
    final number = next.episodeNumberText;
    final minutes = next.runtime?.inMinutes ?? 0;
    final lineStyle = TextStyle(fontSize: 16 * u, fontWeight: FontWeight.w500);
    final overview = next.overview?.trim();
    return [
      if (heading != null && heading.isNotEmpty)
        Text(
          heading,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: headingStyle,
        ),
      SizedBox(height: 10 * u),
      Row(
        children: [
          if (isEpisode && season != null && number != null) ...[
            Text(
              'S$season\u00B7E$number',
              style: lineStyle.copyWith(
                color: AppColorScheme.onSurface.withValues(alpha: 0.62),
              ),
            ),
            SizedBox(width: 10 * u),
          ],
          if (isEpisode)
            Flexible(
              child: Text(
                next.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: lineStyle.copyWith(color: AppColorScheme.onSurface),
              ),
            ),
          if (minutes > 0)
            Text(
              '${isEpisode ? '  \u00B7 ' : ''}${l10n.durationMinutes(minutes)}',
              style: lineStyle.copyWith(
                color: AppColorScheme.onSurface.withValues(alpha: 0.46),
              ),
            ),
        ],
      ),
      if (overview != null && overview.isNotEmpty) ...[
        SizedBox(height: 10 * u),
        Text(
          overview,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: bodyStyle,
        ),
      ],
    ];
  }

  String? _airsLine(BuildContext context, AppLocalizations l10n) {
    final airDate = widget.airDate;
    if (airDate == null) return null;
    final local = airDate.airDate.toLocal();
    return l10n.upNextNextAirs(
      l10n.calendarReleaseIn(
        calendarDaysBetween(DateTime.now(), local),
        formatShortDate(
          local,
          locale: Localizations.localeOf(context).toString(),
        ),
      ),
    );
  }
}

/// BK's Up Next button: a pill, filled with the theme's accent when focused.
class _UpNextPill extends StatefulWidget {
  const _UpNextPill({
    required this.label,
    required this.focusNode,
    required this.minWidth,
    required this.u,
    required this.onPressed,
    required this.onKey,
  });

  final String label;
  final FocusNode focusNode;
  final double minWidth;
  final double u;
  final VoidCallback? onPressed;
  final KeyEventResult Function(FocusNode, KeyEvent) onKey;

  @override
  State<_UpNextPill> createState() => _UpNextPillState();
}

class _UpNextPillState extends State<_UpNextPill> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_focused, _build);

  Widget _build(bool lit) {
    final u = widget.u;
    final height = 40 * u;
    return Focus(
      focusNode: widget.focusNode,
      onFocusChange: (focused) => setState(() => _focused = focused),
      onKeyEvent: (node, event) {
        if (isActivateKey(event)) {
          widget.onPressed?.call();
          return KeyEventResult.handled;
        }
        return widget.onKey(node, event);
      },
      child: GestureDetector(
        onTap: widget.onPressed,
        child: Container(
          height: height,
          constraints: BoxConstraints(minWidth: widget.minWidth),
          padding: EdgeInsets.symmetric(horizontal: 24 * u),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: lit
                ? AppColorScheme.accent
                : AppColorScheme.onSurface.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(height / 2),
            border: Border.all(
              color: lit
                  ? AppColorScheme.accent
                  : AppColorScheme.onSurface.withValues(alpha: 0.24),
              width: lit ? TvPlayerChrome.focusBorder : 1,
            ),
          ),
          child: Text(
            widget.label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 15 * u,
              fontWeight: FontWeight.w500,
              color: lit ? AppColorScheme.onAccent : AppColorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

/// An On Deck card: BK's wide picture with the progress line, the title and
/// what it is under it, ringed in the theme's accent when focused.
class _OnDeckCard extends StatefulWidget {
  const _OnDeckCard({
    required this.item,
    required this.imageUrl,
    required this.width,
    required this.u,
    required this.focusNode,
    required this.onPressed,
    required this.onKey,
    required this.onFocused,
  });

  final AggregatedItem item;
  final String? imageUrl;
  final double width;
  final double u;
  final FocusNode focusNode;
  final VoidCallback onPressed;
  final KeyEventResult Function(FocusNode, KeyEvent) onKey;
  final ValueChanged<BuildContext> onFocused;

  @override
  State<_OnDeckCard> createState() => _OnDeckCardState();
}

class _OnDeckCardState extends State<_OnDeckCard> {
  bool _focused = false;

  String get _title {
    final item = widget.item;
    final series = item.seriesName;
    return item.type == 'Episode' && series != null && series.isNotEmpty
        ? series
        : item.name;
  }

  String? get _subtitle {
    final item = widget.item;
    if (item.type == 'Episode') {
      final season = item.parentIndexNumber;
      final number = item.episodeNumberText;
      final code = season != null && number != null
          ? 'S$season\u00B7E$number'
          : null;
      return [?code, if (item.name.isNotEmpty) item.name].join('  ');
    }
    return item.productionYear?.toString();
  }

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_focused, _build);

  Widget _build(bool lit) {
    final u = widget.u;
    final width = widget.width;
    final height = width * 9 / 16;
    final radius = BorderRadius.circular(6 * u);
    final url = widget.imageUrl;
    final progress = (widget.item.playedPercentage ?? 0) / 100;
    final subtitle = _subtitle;
    return Focus(
      focusNode: widget.focusNode,
      onFocusChange: (focused) {
        setState(() => _focused = focused);
        if (focused) widget.onFocused(context);
      },
      onKeyEvent: (node, event) {
        if (isActivateKey(event)) {
          widget.onPressed();
          return KeyEventResult.handled;
        }
        return widget.onKey(node, event);
      },
      child: GestureDetector(
        onTap: widget.onPressed,
        child: SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: width,
                height: height,
                foregroundDecoration: BoxDecoration(
                  borderRadius: radius,
                  border: lit
                      ? Border.all(
                          color: AppColorScheme.accent,
                          width: TvPlayerChrome.focusBorder,
                        )
                      : null,
                ),
                child: ClipRRect(
                  borderRadius: radius,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: AppColorScheme.surfaceVariant),
                      if (url != null && url.isNotEmpty)
                        OfflineAwareImage(
                          imageUrl: url,
                          memCacheWidth:
                              (width * MediaQuery.devicePixelRatioOf(context))
                                  .round(),
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => const SizedBox.shrink(),
                        ),
                      if (progress > 0 && progress < 1)
                        Positioned(
                          left: 8 * u,
                          right: 8 * u,
                          bottom: 6 * u,
                          height: 3 * u,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(2 * u),
                            child: WatchProgressLine(
                              value: progress,
                              height: 3 * u,
                              background: AppColorScheme.onSurface.withValues(
                                alpha: 0.27,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 6 * u),
              Text(
                _title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13 * u,
                  fontWeight: FontWeight.w500,
                  color: AppColorScheme.onSurface,
                ),
              ),
              if (subtitle != null && subtitle.isNotEmpty)
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12 * u,
                    color: AppColorScheme.onSurface.withValues(alpha: 0.52),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Auto-play is On": OK flips it.
class _AutoPlayPill extends StatefulWidget {
  const _AutoPlayPill({
    required this.on,
    required this.focusNode,
    required this.u,
    required this.onPressed,
    required this.onKey,
  });

  final bool on;
  final FocusNode focusNode;
  final double u;
  final VoidCallback onPressed;
  final KeyEventResult Function(FocusNode, KeyEvent) onKey;

  @override
  State<_AutoPlayPill> createState() => _AutoPlayPillState();
}

class _AutoPlayPillState extends State<_AutoPlayPill> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_focused, _build);

  Widget _build(bool lit) {
    final l10n = AppLocalizations.of(context);
    final u = widget.u;
    return Focus(
      focusNode: widget.focusNode,
      onFocusChange: (focused) => setState(() => _focused = focused),
      onKeyEvent: (node, event) {
        if (isActivateKey(event)) {
          widget.onPressed();
          return KeyEventResult.handled;
        }
        return widget.onKey(node, event);
      },
      child: GestureDetector(
        onTap: widget.onPressed,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12 * u, vertical: 4 * u),
          decoration: BoxDecoration(
            color: lit ? AppColorScheme.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: lit ? AppColorScheme.accent : Colors.transparent,
              width: TvPlayerChrome.focusBorder,
            ),
          ),
          child: Text(
            widget.on ? l10n.upNextAutoPlayOn : l10n.upNextAutoPlayOff,
            style: TextStyle(
              fontSize: 12 * u,
              fontWeight: FontWeight.w500,
              color: lit
                  ? AppColorScheme.onAccent
                  : AppColorScheme.onSurface.withValues(alpha: 0.54),
            ),
          ),
        ),
      ),
    );
  }
}

/// BK's countdown ring: an accent arc that drains, the seconds left inside.
/// Only the ring repaints as it runs.
class _CountdownRing extends StatelessWidget {
  const _CountdownRing({
    required this.animation,
    required this.totalMs,
    required this.u,
  });

  final Animation<double> animation;
  final int totalMs;
  final double u;

  @override
  Widget build(BuildContext context) {
    final size = 58 * u;
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: size,
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final left = 1 - animation.value;
            final seconds = (left * totalMs / 1000).ceil();
            return CustomPaint(
              painter: _RingPainter(progress: left, stroke: 3 * u),
              child: Center(
                child: Text(
                  '$seconds',
                  style: TextStyle(
                    fontSize: 16 * u,
                    fontWeight: FontWeight.w600,
                    color: AppColorScheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.stroke});

  final double progress;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      0,
      6.283185307179586,
      false,
      paint..color = AppColorScheme.onSurface.withValues(alpha: 0.12),
    );
    canvas.drawArc(
      rect,
      -1.5707963267948966,
      6.283185307179586 * progress,
      false,
      paint..color = AppColorScheme.accent,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.stroke != stroke;
}
