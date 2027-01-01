import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;

import '../../../widgets/offline_aware_image.dart';
import 'tv_controls.dart';
import 'tv_controls_model.dart';
import 'tv_player_chrome.dart';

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
              // Opens where the film is by then, not where it was when the
              // row was first laid out, or both places load their pictures.
              key: ValueKey(_opened.contains(row)),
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
    super.key,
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
