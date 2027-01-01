import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:embx_design/embx_design.dart';

import '../../../l10n/app_localizations.dart';
import '../../../util/focus/dpad_keys.dart';
import '../../../util/tv_ui_scale.dart';
import '../../theme/focus_foreground.dart';
import '../../widgets/pc_pointed.dart';

// BK's search extras (TvBkRecentSearches.kt, SearchFeedbackMessage in
// TvSearchScreen.kt). BK's dp are 1.2 EmbX px.

/// How many recent searches BK shows.
const recentSearchChipCount = 5;

/// BK's recent searches under the field while it is empty: Clear all, then the
/// searches newest first. [newestFocusNode] goes on the newest search, so Down
/// then OK never clears by accident. Up from any chip calls [onUp].
class SearchRecentRow extends StatelessWidget {
  const SearchRecentRow({
    super.key,
    required this.queries,
    required this.newestFocusNode,
    required this.onSelect,
    required this.onClearAll,
    required this.onUp,
  });

  final List<String> queries;
  final FocusNode newestFocusNode;
  final ValueChanged<String> onSelect;
  final VoidCallback onClearAll;
  final VoidCallback onUp;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.recentSearches,
          style: TextStyle(
            fontSize: 16.8,
            fontWeight: FontWeight.w500,
            color: Colors.white.withValues(alpha: 0.72),
          ),
        ),
        const SizedBox(height: 9.6),
        FocusTraversalGroup(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                SearchChip(
                  label: l10n.clearAll,
                  onTap: onClearAll,
                  onUp: onUp,
                ),
                for (var i = 0; i < queries.length; i++) ...[
                  const SizedBox(width: 14.4),
                  SearchChip(
                    focusNode: i == 0 ? newestFocusNode : null,
                    label: queries[i],
                    onTap: () => onSelect(queries[i]),
                    onUp: onUp,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The recent searches under a TV's search keys, newest first, on as many
/// lines as they need. Clear all stays up beside the title, where a long list
/// can't push it off screen.
class SearchRecentWrap extends StatefulWidget {
  const SearchRecentWrap({
    super.key,
    required this.queries,
    required this.newestFocusNode,
    required this.clearFocusNode,
    required this.onSelect,
    required this.onClearAll,
    required this.onUp,
    required this.onLeft,
    required this.onRight,
  });

  final List<String> queries;
  final FocusNode newestFocusNode;
  final FocusNode clearFocusNode;
  final ValueChanged<String> onSelect;
  final VoidCallback onClearAll;
  final VoidCallback onUp;
  final VoidCallback onLeft;
  final VoidCallback onRight;

  @override
  State<SearchRecentWrap> createState() => _SearchRecentWrapState();
}

class _SearchRecentWrapState extends State<SearchRecentWrap> {
  /// A node per chip after the newest.
  final _nodes = <FocusNode>[];

  List<FocusNode> get _chips => [
    widget.newestFocusNode,
    ..._nodes.take(widget.queries.length - 1),
  ];

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _onDirection(int index, TraversalDirection direction) {
    final chips = _chips;
    final from = chips[index].rect;
    bool onLine(int i) =>
        i >= 0 &&
        i < chips.length &&
        (chips[i].rect.top - from.top).abs() < 1;
    switch (direction) {
      case TraversalDirection.left:
        onLine(index - 1) ? _focus(chips[index - 1]) : widget.onLeft();
      case TraversalDirection.right:
        if (onLine(index + 1)) {
          _focus(chips[index + 1]);
        } else if ((from.top - chips.first.rect.top).abs() < 1) {
          // The end of the first line, with Clear all just above.
          widget.clearFocusNode.requestFocus();
        } else {
          widget.onRight();
        }
      case TraversalDirection.up || TraversalDirection.down:
        final up = direction == TraversalDirection.up;
        // How far off a chip is, by line first and then along the line.
        double distance(FocusNode chip) =>
            (chip.rect.top - from.top).abs() * 1000 +
            (chip.rect.center.dx - from.center.dx).abs();
        final beyond = [
          for (final chip in chips)
            if (up
                ? chip.rect.top < from.top - 1
                : chip.rect.top > from.top + 1)
              chip,
        ]..sort((a, b) => distance(a).compareTo(distance(b)));
        if (beyond.isNotEmpty) {
          _focus(beyond.first);
        } else if (up) {
          widget.onUp();
        }
    }
  }

  void _onClearDirection(TraversalDirection direction) => switch (direction) {
    TraversalDirection.up => widget.onUp(),
    TraversalDirection.right => widget.onRight(),
    TraversalDirection.down ||
    TraversalDirection.left => _focus(widget.newestFocusNode),
  };

  void _focus(FocusNode chip) {
    chip.requestFocus();
    final context = chip.context;
    if (context != null) {
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    while (_nodes.length < widget.queries.length - 1) {
      _nodes.add(FocusNode(debugLabel: 'search_recent_${_nodes.length + 1}'));
    }
    final chips = _chips;
    SearchChip chip(int index, String label, VoidCallback onTap) => SearchChip(
      focusNode: chips[index],
      label: label,
      onTap: onTap,
      compact: true,
      onDirection: (direction) => _onDirection(index, direction),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          spacing: tvPx(16),
          children: [
            Expanded(
              child: Text(
                l10n.recentSearches,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: tvPx(26),
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.72),
                ),
              ),
            ),
            SearchChip(
              focusNode: widget.clearFocusNode,
              label: l10n.clearAll,
              onTap: widget.onClearAll,
              compact: true,
              onDirection: _onClearDirection,
            ),
          ],
        ),
        SizedBox(height: tvPx(14)),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(bottom: tvPx(24)),
            child: Wrap(
              spacing: tvPx(12),
              runSpacing: tvPx(12),
              children: [
                for (final (i, query) in widget.queries.indexed)
                  chip(i, query, () => widget.onSelect(query)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The recent searches in one line under the field on a PC, newest first, with
/// Clear all after them. Long ones are cut short, so all of them fit.
class SearchRecentLine extends StatefulWidget {
  const SearchRecentLine({
    super.key,
    required this.queries,
    required this.newestFocusNode,
    required this.clearFocusNode,
    required this.onSelect,
    required this.onClearAll,
    required this.onUp,
    required this.onDown,
    required this.onLeft,
  });

  final List<String> queries;
  final FocusNode newestFocusNode;
  final FocusNode clearFocusNode;
  final ValueChanged<String> onSelect;
  final VoidCallback onClearAll;
  final VoidCallback onUp;
  final VoidCallback onDown;
  final VoidCallback onLeft;

  @override
  State<SearchRecentLine> createState() => _SearchRecentLineState();
}

class _SearchRecentLineState extends State<SearchRecentLine> {
  /// A node per chip after the newest.
  final _nodes = <FocusNode>[];

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    while (_nodes.length < widget.queries.length - 1) {
      _nodes.add(FocusNode(debugLabel: 'search_recent_${_nodes.length + 1}'));
    }
    final chips = [
      widget.newestFocusNode,
      ..._nodes.take(widget.queries.length - 1),
      widget.clearFocusNode,
    ];
    SearchChip chip(int index, String label, VoidCallback onTap) => SearchChip(
      focusNode: chips[index],
      label: label,
      onTap: onTap,
      compact: true,
      onDirection: (direction) => switch (direction) {
        TraversalDirection.up => widget.onUp(),
        TraversalDirection.down => widget.onDown(),
        TraversalDirection.left when index == 0 => widget.onLeft(),
        TraversalDirection.left => chips[index - 1].requestFocus(),
        TraversalDirection.right =>
          chips[(index + 1).clamp(0, chips.length - 1)].requestFocus(),
      },
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 10,
      children: [
        for (final (i, query) in widget.queries.indexed)
          Flexible(child: chip(i, query, () => widget.onSelect(query))),
        chip(
          widget.queries.length,
          AppLocalizations.of(context).clearAll,
          widget.onClearAll,
        ),
      ],
    );
  }
}

/// BK's message when a search fails, with Try again under it.
class SearchFailedMessage extends StatelessWidget {
  const SearchFailedMessage({
    super.key,
    required this.detail,
    required this.retryFocusNode,
    required this.onRetry,
    required this.onUp,
    this.onLeft,
  });

  final String detail;
  final FocusNode retryFocusNode;
  final VoidCallback onRetry;
  final VoidCallback onUp;
  final VoidCallback? onLeft;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2.4),
          child: Icon(
            Icons.search,
            size: 33.6,
            color: Colors.white.withValues(alpha: 0.34),
          ),
        ),
        const SizedBox(width: 16.8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.searchUnavailable,
                style: TextStyle(
                  fontSize: 26.4,
                  fontWeight: FontWeight.w500,
                  color: AppColorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4.8),
              Text(
                detail,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16.8,
                  color: Colors.white.withValues(alpha: 0.62),
                ),
              ),
              const SizedBox(height: 14.4),
              SearchChip(
                focusNode: retryFocusNode,
                label: l10n.tryAgain,
                onTap: onRetry,
                onUp: onUp,
                onLeft: onLeft,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A text-only BK pill. Up calls [onUp], Left [onLeft] when there is one, and
/// Down stays put. [onDirection] takes all four arrows instead.
class SearchChip extends StatefulWidget {
  const SearchChip({
    super.key,
    this.focusNode,
    required this.label,
    required this.onTap,
    this.onUp,
    this.onLeft,
    this.onDirection,
    this.compact = false,
  });

  final FocusNode? focusNode;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onUp;
  final VoidCallback? onLeft;
  final ValueChanged<TraversalDirection>? onDirection;

  /// The smaller size under a TV's search keys.
  final bool compact;

  @override
  State<SearchChip> createState() => _SearchChipState();
}

class _SearchChipState extends State<SearchChip> {
  bool _focused = false;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (isActivateKey(event)) {
      widget.onTap();
      return KeyEventResult.handled;
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (widget.onDirection case final onDirection?) {
      final direction = switch (event.logicalKey) {
        LogicalKeyboardKey.arrowUp => TraversalDirection.up,
        LogicalKeyboardKey.arrowDown => TraversalDirection.down,
        LogicalKeyboardKey.arrowLeft => TraversalDirection.left,
        LogicalKeyboardKey.arrowRight => TraversalDirection.right,
        _ => null,
      };
      if (direction == null) return KeyEventResult.ignored;
      onDirection(direction);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      widget.onUp?.call();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft &&
        widget.onLeft != null) {
      widget.onLeft!();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_focused, _build);

  Widget _build(bool lit) {
    final fill = lit
        ? AppColorScheme.buttonFocused
        : Colors.white.withValues(alpha: 0.08);
    final ink = lit ? readableOnFocusFill(fill) : Colors.white;
    return Focus(
      focusNode: widget.focusNode,
      onFocusChange: (focused) => setState(() => _focused = focused),
      onKeyEvent: _onKey,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: lit ? 1.04 : 1,
          duration: const Duration(milliseconds: 120),
          child: Container(
            padding: widget.compact
                ? EdgeInsets.symmetric(
                    horizontal: tvPx(24) + 1.2,
                    vertical: tvPx(12) + 1.2,
                  )
                : const EdgeInsets.symmetric(horizontal: 27.6, vertical: 10.8),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(999),
            ),
            // Over the chip, so its size stays the same as focus comes and goes.
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: AccentRing.all(
                color: lit
                    ? AppColorScheme.accent
                    : Colors.white.withValues(alpha: 0.06),
                width: lit ? 2.4 : 1.2,
              ),
            ),
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: widget.compact ? tvPx(24) : 16.8,
                height: 21.6 / 16.8,
                fontWeight: FontWeight.w500,
                color: ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
