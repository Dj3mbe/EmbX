import 'package:flutter/material.dart';

import '../../util/platform_detection.dart';
import 'top_toolbar.dart';

/// The bar at the right edge of a page in a window on Windows, always shown
/// while the page runs past the window.
abstract final class PcScrollbar {
  /// [page] with its bar on Windows, and as it is everywhere else. The bar
  /// starts [top] down, which is under the top bar when left out.
  static Widget wrap(
    BuildContext context, {
    required ScrollController controller,
    required Widget page,
    double? top,
  }) => PlatformDetection.isPc
      ? RawScrollbar(
          controller: controller,
          thumbVisibility: true,
          thickness: 6,
          radius: const Radius.circular(3),
          thumbColor: Colors.white.withValues(alpha: 0.38),
          crossAxisMargin: 4,
          minThumbLength: 60,
          padding: EdgeInsets.only(
            top: top ?? TopToolbar.heightFor(context),
            bottom: 8,
          ),
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(scrollbars: false),
            child: page,
          ),
        )
      : page;

  /// Gives every list under it that runs past its room a bar of its own on
  /// Windows. Elsewhere [child] stays as it is.
  static Widget everywhere(Widget child) => PlatformDetection.isPc
      ? ScrollConfiguration(behavior: const _BarBehavior(), child: child)
      : child;
}

class _BarBehavior extends MaterialScrollBehavior {
  const _BarBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final controller = details.controller;
    if (controller == null ||
        axisDirectionToAxis(details.direction) == Axis.horizontal) {
      return child;
    }
    return RawScrollbar(
      controller: controller,
      thumbVisibility: true,
      thickness: 6,
      radius: const Radius.circular(3),
      thumbColor: Colors.white.withValues(alpha: 0.38),
      minThumbLength: 60,
      child: Padding(padding: const EdgeInsets.only(right: 14), child: child),
    );
  }
}
