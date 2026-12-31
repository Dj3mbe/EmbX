import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:embx_design/embx_design.dart';

import '../../l10n/app_localizations.dart';
import '../../preference/user_preferences.dart';
import '../../util/platform_detection.dart';
import 'horizontal_scroll_section.dart';
import 'media_card.dart';
import 'pc_row_arrows.dart';
import 'skeleton/skeleton_home_row.dart';

class LibraryRow extends StatefulWidget {
  final String title;
  final List<Widget> children;
  final VoidCallback? onSeeAll;
  final double? rowHeight;
  final ScrollController? scrollController;
  final bool isLoading;

  /// Draws the loading cards as wide stills rather than posters.
  final bool wideCards;

  /// Where the title and the first card start, in place of the row's own room
  /// at its sides.
  final double? side;

  const LibraryRow({
    super.key,
    required this.title,
    required this.children,
    this.onSeeAll,
    this.rowHeight,
    this.scrollController,
    this.isLoading = false,
    this.wideCards = false,
    this.side,
  });

  @override
  State<LibraryRow> createState() => _LibraryRowState();
}

class _LibraryRowState extends State<LibraryRow> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hasItems = widget.children.isNotEmpty;
    final showControls = hasItems && PlatformDetection.useDesktopUi;
    final desktopScale = GetIt.instance<UserPreferences>()
        .get(UserPreferences.desktopUiScale)
        .scaleFactor;
    final cardFocusExpansion = GetIt.instance<UserPreferences>()
        .get(UserPreferences.cardFocusExpansion);
    final isMobile = PlatformDetection.useMobileUi;
    final baseHeight = widget.rowHeight ?? 220.0;
    final estArtworkHeight = (baseHeight - 45.0).clamp(60.0, 400.0);
    final growth = cardFocusExpansion && !isMobile
        ? estArtworkHeight * (MediaCard.focusScale - 1.0)
        : 0.0;
    // A page that sets its own sides lets a card grow into the room under the
    // title too.
    final upwardGrowth = widget.side == null
        ? growth
        : math.max(0.0, growth - 7.0 * desktopScale);
    final rowHeight = (baseHeight * desktopScale) + upwardGrowth;
    final itemSpacing = cardFocusExpansion && !isMobile
        ? MediaCard.focusGap(130.0 * desktopScale, minimum: 12.0 * desktopScale)
        : (12.0 * desktopScale);
    // Leaves room for the line under each card.
    final loadingCardHeight =
        (rowHeight - 24) * (widget.wideCards ? 0.75 : 1);
    final topPadding = (5.0 * desktopScale) + upwardGrowth;
    return HorizontalScrollSection(
      title: widget.title,
      scrollController: widget.scrollController,
      titleStyle: Theme.of(context).textTheme.titleLarge?.copyWith(
        color: AppColorScheme.onSurface,
        fontWeight: FontWeight.w700,
      ),
      headerPadding: EdgeInsets.fromLTRB(
        widget.side ?? 16 * desktopScale,
        16 * desktopScale,
        8 * desktopScale,
        8 * desktopScale,
      ),
      contentSpacing: 0,
      trailing: widget.onSeeAll == null
          ? null
          : TextButton(
              onPressed: widget.onSeeAll,
              child: Text(l10n.seeAll),
            ),
      showControls: showControls,
      builder: (_, scrollController) => SizedBox(
        height: rowHeight + (10 * desktopScale),
        child: widget.isLoading
            ? SkeletonHomeRow(
                cardWidth: loadingCardHeight * (widget.wideCards ? 16 / 9 : 2 / 3),
                imageHeight: loadingCardHeight,
                itemSpacing: itemSpacing,
                leadingPadding: widget.side ?? 20 * desktopScale,
              )
            : hasItems
                ? PcRowArrows.wrap(edge: widget.side == null ? 0 : 14, below: 56, ListView.separated(
                    controller: scrollController,
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    padding: EdgeInsets.fromLTRB(
                      widget.side ?? (isMobile ? 16 : 20 * desktopScale),
                      topPadding,
                      20 * desktopScale,
                      5 * desktopScale,
                    ),
                    itemCount: widget.children.length,
                    separatorBuilder: (_, _) =>
                        SizedBox(width: itemSpacing),
                    itemBuilder: (_, i) => widget.children[i],
                  ))
                : Center(
                    child: Text(
                      l10n.noItems,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withAlpha(128),
                          ),
                    ),
                  ),
      ),
    );
  }
}
