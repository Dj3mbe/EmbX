import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:embx_design/embx_design.dart';

import '../../../data/services/background_service.dart';
import '../../../preference/user_preferences.dart';
import '../../../util/platform_detection.dart';
import '../../widgets/baked_gradient.dart';
import '../../widgets/bounded_network_image.dart';
import '../../widgets/fullscreen_backdrop_switcher.dart';

/// Darkens the backdrop under the page. Not the corner picture, which fades
/// out before it reaches the text and rows.
class HomeGradientScrim extends StatelessWidget {
  final String style;

  const HomeGradientScrim({super.key, required this.style});

  @override
  Widget build(BuildContext context) {
    if (style == UserPreferences.homeBackdropCorner) {
      return const SizedBox.shrink();
    }
    return RepaintBoundary(
      child: BakedGradient(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColorScheme.scrim.withValues(alpha: 0.8),
            AppColorScheme.scrim.withValues(alpha: 0.4),
            AppColorScheme.scrim.withValues(alpha: 0.8),
          ],
          stops: const [0.0, 0.3, 1.0],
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

  /// BK's corner picture, fading out into the page on its left and bottom.
  Widget _corner(Widget backdrop) {
    return Align(
      alignment: Alignment.topRight,
      child: FractionallySizedBox(
        widthFactor: _CornerFade.width,
        heightFactor: _CornerFade.height,
        child: _fadeCorner(
          // Kept inside the fade: where the box ends partway through a pixel,
          // both would cover only part of it and the picture would show
          // through as a line.
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 2),
            child: backdrop,
          ),
        ),
      ),
    );
  }

  Widget _fadeCorner(Widget picture) => PlatformDetection.isPc
      ? _dissolve(picture)
      : CustomPaint(
          foregroundPainter: _CornerFade(AppColorScheme.background),
          child: picture,
        );

  /// [_CornerFade] taken out of the picture itself. With Glass Quality at full,
  /// as a PC can run it, the page behind isn't the gradient that one paints.
  Widget _dissolve(Widget picture) {
    Widget fade(Alignment start, Alignment end, double share, Widget child) =>
        ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: LinearGradient(
            begin: start,
            end: end,
            colors: const [Color(0x00000000), Color(0xFF000000)],
            stops: [0, share],
          ).createShader,
          child: child,
        );
    return fade(
      Alignment.centerLeft,
      Alignment.centerRight,
      _CornerFade._fullFrom,
      fade(
        Alignment.bottomCenter,
        Alignment.topCenter,
        1 - _CornerFade._fullUntil,
        picture,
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

/// The page itself, painted over the corner picture where that has faded.
/// A single colour would show as a step along the picture's edges, since the
/// Glass theme's [background] lets a gradient through.
class _CornerFade extends CustomPainter {
  const _CornerFade(this.background);

  final Color background;

  /// The picture's share of the screen, how far across it is fully there and
  /// how far down it starts to go. All BK's.
  static const width = 0.64;
  static const height = 0.7;
  static const _fullFrom = 0.68;
  static const _fullUntil = 0.58;

  /// How finely the mesh follows the fades, across and down.
  static const _across = 16;
  static const _down = 12;

  static (Color, Size, ui.Vertices)? _made;

  /// The page as a mesh, see-through where the picture shows: drawn in one go,
  /// with no image to make first, and not at all where the picture is whole.
  ui.Vertices _mesh(Size size) {
    final made = _made;
    if (made != null && made.$1 == background && made.$2 == size) {
      return made.$3;
    }
    final xs = [
      for (var i = 0; i <= _across; i++) _fullFrom * i / _across,
      for (var i = 1; i <= 4; i++) _fullFrom + (1 - _fullFrom) * i / 4,
    ];
    final ys = [
      for (var i = 0; i <= 4; i++) _fullUntil * i / 4,
      for (var i = 1; i <= _down; i++)
        _fullUntil + (1 - _fullUntil) * i / _down,
    ];
    final positions = Float32List(xs.length * ys.length * 2);
    final colors = Int32List(xs.length * ys.length);
    final indices = <int>[];
    var at = 0;
    for (final (row, y) in ys.indexed) {
      final down = ((1 - y) / (1 - _fullUntil)).clamp(0.0, 1.0);
      for (final (column, x) in xs.indexed) {
        final shown = (x / _fullFrom).clamp(0.0, 1.0) * down;
        positions[at * 2] = x * size.width;
        positions[at * 2 + 1] = y * size.height;
        colors[at] = _page(x, y, size).withValues(alpha: 1 - shown).toARGB32();
        if (column > 0 && row > 0 && (column <= _across || row > 4)) {
          final above = at - xs.length;
          indices.addAll([above - 1, above, at - 1, above, at, at - 1]);
        }
        at++;
      }
    }
    final mesh = ui.Vertices.raw(
      ui.VertexMode.triangles,
      positions,
      colors: colors,
      indices: Uint16List.fromList(indices),
    );
    made?.$3.dispose();
    _made = (background, size, mesh);
    return mesh;
  }

  /// The page's colour [x] across and [y] down the box, in shares of it.
  Color _page(double x, double y, Size size) {
    const sheen = GlassBackdrop.sheen;
    // The gradient runs from the screen's top right, which is also the box's,
    // to its bottom left.
    final run = Offset(-size.width / width, size.height / height);
    final from = Offset((x - 1) * size.width, y * size.height);
    final t = (from.dx * run.dx + from.dy * run.dy) / run.distanceSquared;
    final stops = sheen.stops!;
    var i = 0;
    while (i < stops.length - 2 && t > stops[i + 1]) {
      i++;
    }
    final behind = Color.lerp(
      sheen.colors[i],
      sheen.colors[i + 1],
      ((t - stops[i]) / (stops[i + 1] - stops[i])).clamp(0.0, 1.0),
    )!;
    return Color.alphaBlend(background, behind);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // BlendMode.dst: the mesh's own colours, not the paint's.
    canvas.drawVertices(_mesh(size), BlendMode.dst, Paint());
  }

  @override
  bool shouldRepaint(_CornerFade oldDelegate) =>
      oldDelegate.background != background;
}
