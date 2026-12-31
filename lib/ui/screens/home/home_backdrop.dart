import 'package:flutter/material.dart';
import 'package:embx_design/embx_design.dart';

import '../../../data/services/background_service.dart';
import '../../../preference/user_preferences.dart';
import '../../widgets/baked_gradient.dart';
import '../../widgets/bounded_network_image.dart';
import '../../widgets/fullscreen_backdrop_switcher.dart';

/// Darkens the backdrop under the page. The corner picture fades out before it
/// reaches the text and rows, so it keeps its own light and only the top menu
/// gets some shade.
class HomeGradientScrim extends StatelessWidget {
  final String style;

  const HomeGradientScrim({super.key, required this.style});

  @override
  Widget build(BuildContext context) {
    final scrim = AppColorScheme.scrim;
    final corner = style == UserPreferences.homeBackdropCorner;
    return RepaintBoundary(
      child: BakedGradient(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: corner
              ? [scrim.withValues(alpha: 0.45), scrim.withValues(alpha: 0)]
              : [
                  scrim.withValues(alpha: 0.8),
                  scrim.withValues(alpha: 0.4),
                  scrim.withValues(alpha: 0.8),
                ],
          stops: corner ? const [0, 0.2] : const [0, 0.3, 1],
        ),
      ),
    );
  }
}

class HomeBackdrop extends StatelessWidget {
  final String? url;
  final double blurAmount;

  /// Where it goes: behind the whole screen, in the top right corner fading
  /// into the background toward the left and the bottom, or only its top half
  /// fading out toward the middle.
  final String style;

  const HomeBackdrop({
    super.key,
    this.url,
    required this.blurAmount,
    this.style = UserPreferences.homeBackdropFullScreen,
  });

  @visibleForTesting
  static Widget topLayout(Widget backdrop) =>
      const HomeBackdrop(blurAmount: 0)._top(backdrop);

  @visibleForTesting
  static Widget cornerLayout(Widget backdrop) =>
      const HomeBackdrop(blurAmount: 0)._corner(backdrop);

  @override
  Widget build(BuildContext context) {
    final switcher = FullscreenBackdropSwitcher(
      imageUrl: url,
      duration: BackgroundService.transitionDuration,
      imageBuilder: (imageUrl) => _blurredImage(context, imageUrl, blurAmount),
    );
    return RepaintBoundary(
      child: switch (style) {
        UserPreferences.homeBackdropCorner => _corner(switcher),
        UserPreferences.homeBackdropTop => _top(switcher),
        _ => switcher,
      },
    );
  }

  // Eased stops, so the image melts into the background rather than ending
  // on a visible line.
  Widget _fade(Alignment start, Alignment end) {
    final fade = AppColorScheme.background;
    return BakedGradient(
      gradient: LinearGradient(
        begin: start,
        end: end,
        colors: [
          fade,
          fade.withValues(alpha: 0.85),
          fade.withValues(alpha: 0.5),
          fade.withValues(alpha: 0.15),
          fade.withValues(alpha: 0),
        ],
        stops: const [0, 0.12, 0.3, 0.48, 0.6],
      ),
    );
  }

  /// BK's corner picture: its size, and how far its left and bottom edges
  /// fade in.
  Widget _corner(Widget backdrop) {
    Widget edge(Alignment start, Alignment end, double clearFrom) {
      // The Glass theme's background is see-through, and the picture would show
      // through it as a line along its edge.
      final fade = Color.alphaBlend(
        AppColorScheme.background,
        GlassBackdrop.middle,
      );
      return BakedGradient(
        gradient: LinearGradient(
          begin: start,
          end: end,
          colors: [fade, fade.withValues(alpha: 0)],
          stops: [0, clearFrom],
        ),
      );
    }

    return Align(
      alignment: Alignment.topRight,
      child: FractionallySizedBox(
        widthFactor: 0.64,
        heightFactor: 0.7,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Kept inside the fades: where the box ends partway through a
            // pixel, both would cover only part of it and the picture would
            // show through as a line.
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 2),
              child: backdrop,
            ),
            edge(Alignment.centerLeft, Alignment.centerRight, 0.68),
            edge(Alignment.bottomCenter, Alignment.topCenter, 0.42),
          ],
        ),
      ),
    );
  }

  /// Leaves the picture where the full screen one sits, fades it out toward
  /// the middle and hides the bottom half.
  Widget _top(Widget backdrop) {
    return Stack(
      fit: StackFit.expand,
      children: [
        backdrop,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _fade(Alignment.bottomCenter, Alignment.topCenter)),
            Expanded(child: ColoredBox(color: AppColorScheme.background)),
          ],
        ),
      ],
    );
  }

  Widget _blurredImage(BuildContext context, String imageUrl, double blur) {
    final sigma = blur > 0 ? GlassSettings.decorativeSigma(blur) : 0.0;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.0);
    final targetPxWidth =
        (sigma > 0
                ? viewportWidth * pixelRatio * 0.6
                : viewportWidth * pixelRatio)
            .round();
    final maxWidth = targetPxWidth < 480
        ? 480
        : (targetPxWidth > 1920 ? 1920 : targetPxWidth);
    return BoundedNetworkImage(
      imageUrl: imageUrl,
      scale: sigma > 0 ? 0.3 : 1.0,
      minWidth: 320,
      maxWidth: maxWidth,
      blurSigma: sigma,
      priority: ImageFetchPriority.high,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
  }
}
