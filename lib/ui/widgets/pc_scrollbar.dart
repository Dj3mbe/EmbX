import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../util/platform_detection.dart';
import 'top_toolbar.dart';

/// The bar at the right edge of a page in a window on Windows, always shown
/// while the page runs past the window.
abstract final class PcScrollbar {
  /// [page] with its bar on Windows, and as it is everywhere else. The bar
  /// starts [top] down, which is under the top bar when left out. With [fades],
  /// what scrolls above there fades out rather than showing behind the top bar
  /// or the back arrow.
  static Widget wrap(
    BuildContext context, {
    required ScrollController controller,
    required Widget page,
    double? top,
    bool fades = false,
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
            child: fades
                ? _FadesUnderBar(
                    scroll: controller,
                    bar: top ?? TopToolbar.heightFor(context),
                    child: page,
                  )
                : page,
          ),
        )
      : page;

  /// Gives every list under it that runs past its room a bar of its own on
  /// Windows. Elsewhere [child] stays as it is.
  static Widget everywhere(Widget child) => PlatformDetection.isPc
      ? ScrollConfiguration(behavior: const _BarBehavior(), child: child)
      : child;
}

/// The top bar stays while a page scrolls. Nothing fades until it does, so art
/// that starts behind the bar stays whole.
class _FadesUnderBar extends StatelessWidget {
  const _FadesUnderBar({
    required this.scroll,
    required this.bar,
    required this.child,
  });

  final ScrollController scroll;
  final double bar;
  final Widget child;

  static const _edge = 16.0;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: scroll,
    builder: (context, child) {
      final position = scroll.positions.singleOrNull;
      final moved = position != null && position.hasPixels
          ? position.pixels
          : 0.0;
      final hidden = Colors.white.withValues(
        alpha: 1 - (moved / _edge).clamp(0.0, 1.0),
      );
      return ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (bounds) => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [hidden, hidden, Colors.white],
          stops: [
            0,
            (bar - _edge) / math.max(bounds.height, bar),
            bar / math.max(bounds.height, bar),
          ],
        ).createShader(bounds),
        child: child,
      );
    },
    child: child,
  );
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
