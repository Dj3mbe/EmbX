import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:embx_design/embx_design.dart';

import '../../../preference/user_preferences.dart';
import '../../widgets/bounded_network_image.dart';
import '../../widgets/fullscreen_backdrop_switcher.dart';
import '../../widgets/offline_aware_image.dart';
import 'detail_layout_metrics.dart';

/// The details background slider, from 0 to 25. Each style turns it into its
/// own darkening or blur.
double detailBackdropAmount(UserPreferences prefs) => prefs
    .get(UserPreferences.detailsBackgroundBlurAmount)
    .toDouble()
    .clamp(0.0, 25.0);

/// A details page's backdrop picture, with nothing over it. It's empty when
/// there's no [url] or the viewer switched backdrops off. Each style lays its
/// own darkening and gradients over it.
///
/// It crossfades to a new [url] over [duration], or with [crossfade] off
/// swaps at once. [blur] blurs it by the details background slider where the
/// device can afford it, and [fit] follows the backdrop size setting.
class DetailBackdropImage extends StatelessWidget {
  const DetailBackdropImage({
    super.key,
    required this.url,
    required this.prefs,
    this.alignment = Alignment.topCenter,
    this.duration = const Duration(milliseconds: 350),
    this.crossfade = true,
    this.blur = false,
    this.fit = true,
  });

  final String? url;
  final UserPreferences prefs;
  final Alignment alignment;
  final Duration duration;
  final bool crossfade;
  final bool blur;
  final bool fit;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    final shown =
        prefs.get(UserPreferences.detailsBackdropEnabled) &&
        url != null &&
        url.isNotEmpty;
    final amount = detailBackdropAmount(prefs);
    final blurred = blur && GlassSettings.blursBackdrop && amount > 0;
    final Widget image;
    if (crossfade) {
      image = FullscreenBackdropSwitcher(
        imageUrl: shown ? url : null,
        duration: duration,
        alignment: alignment,
        imageBuilder: blurred
            ? (imageUrl) => BoundedNetworkImage(
                imageUrl: imageUrl,
                alignment: alignment,
                sourceAspectRatio: 16 / 9,
                maxWidth: ArtworkDecode.maxSourceWidth,
                blurSigma: GlassSettings.capSigma(amount),
                priority: ImageFetchPriority.high,
              )
            : null,
      );
    } else if (shown) {
      image = OfflineAwareImage(
        imageUrl: url,
        fit: BoxFit.cover,
        alignment: alignment,
        fadeInDuration: Duration.zero,
        sourceAspectRatio: 16 / 9,
        maxDecodeWidth: ArtworkDecode.maxSourceWidth,
        priority: ImageFetchPriority.high,
        errorWidget: (context, url, error) => const SizedBox.shrink(),
      );
    } else {
      return const SizedBox.shrink();
    }
    return fit ? DetailBackdropFit(prefs: prefs, child: image) : image;
  }
}

/// The shade between a phone page's artwork and its text. It is light over the
/// top of the picture and settles just under [textTop], where the text starts,
/// then travels with the page as it scrolls, so text stays readable on a
/// bright picture wherever it sits.
class DetailTextShade extends StatelessWidget {
  const DetailTextShade({super.key, required this.textTop, this.controller});

  final double textTop;
  final ScrollController? controller;

  static const topShade = 0.2;
  static const textShade = 0.86;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _TextShadePainter(
        textTop,
        AppColorScheme.background,
        controller,
      ),
    ),
  );
}

class _TextShadePainter extends CustomPainter {
  _TextShadePainter(this.textTop, this.color, this.controller)
    : super(repaint: controller);

  final double textTop;
  final Color color;
  final ScrollController? controller;

  static const _fadeAbove = 0.18;
  static const _fadeBelow = 48.0;

  @override
  void paint(Canvas canvas, Size size) {
    // Turning the phone attaches the new page before the old one lets go.
    final page = controller?.positions.lastOrNull;
    final offset = page != null && page.hasPixels ? page.pixels : 0.0;
    final top = textTop - offset;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, top - size.height * _fadeAbove),
          Offset(0, top + _fadeBelow),
          [
            color.withValues(alpha: DetailTextShade.topShade),
            color.withValues(alpha: DetailTextShade.textShade),
          ],
        ),
    );
  }

  @override
  bool shouldRepaint(_TextShadePainter oldDelegate) =>
      oldDelegate.textTop != textTop ||
      oldDelegate.color != color ||
      oldDelegate.controller != controller;
}
