import 'package:flutter/material.dart';

import '../../util/platform_detection.dart';
import 'top_toolbar.dart';

/// The bar at the right edge of a page in a window on Windows, always shown
/// while the page runs past the window.
abstract final class PcScrollbar {
  /// [page] with its bar on Windows, and as it is everywhere else.
  static Widget wrap(
    BuildContext context, {
    required ScrollController controller,
    required Widget page,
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
            top: TopToolbar.heightFor(context),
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
}
