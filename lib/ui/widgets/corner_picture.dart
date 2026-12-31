import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:embx_design/embx_design.dart';
import 'package:flutter/widgets.dart';

import '../../util/platform_detection.dart';

/// How a [CornerPicture] fades into the page.
enum CornerFade {
  /// Home's, as BK's.
  home(across: 0.68, until: 0.58),

  /// A title page's, down as BK's TvDetailHero. Across it reaches as far but
  /// eases in and out: the eye sees the end of a straight fade as a bright band
  /// on a plain picture.
  title(across: 0.74, until: 0.38);

  const CornerFade({required this.across, required this.until});

  /// From here on the picture is whole, as a share of its width.
  final double across;

  /// Down to here it is whole, as a share of its height.
  final double until;

  static const _titleDown = [
    (0.38, 1.0),
    (0.52, 0.88),
    (0.68, 0.58),
    (0.81, 0.24),
    (0.9, 0.0),
    (1.0, 0.0),
  ];

  double _down(double y) {
    if (this == home) return ((1 - y) / (1 - until)).clamp(0.0, 1.0);
    if (y <= until) return 1;
    for (var i = 1; i < _titleDown.length; i++) {
      final (to, end) = _titleDown[i];
      final (from, start) = _titleDown[i - 1];
      if (y <= to) return start + (end - start) * (y - from) / (to - from);
    }
    return 0;
  }

  /// How much of the picture shows [x] across and [y] down it.
  double shown(double x, double y) {
    final t = (x / across).clamp(0.0, 1.0);
    return (this == home ? t : t * t * (3 - 2 * t)) * _down(y);
  }
}

/// BK's backdrop: in the screen's top right corner, fading out into the page on
/// its left and bottom.
class CornerPicture extends StatelessWidget {
  const CornerPicture({
    super.key,
    this.fade = CornerFade.home,
    this.page,
    required this.child,
  });

  final CornerFade fade;

  /// What the picture fades into, when that is one colour. The app's own
  /// backdrop otherwise.
  final Color? page;
  final Widget child;

  /// The picture's share of the screen, BK's.
  static const width = 0.64;
  static const height = 0.7;

  @override
  Widget build(BuildContext context) {
    // Kept inside the fade: where the box ends partway through a pixel, both
    // would cover only part of it and the picture would show through as a line.
    final picture = Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 2),
      child: child,
    );
    return Align(
      alignment: Alignment.topRight,
      child: FractionallySizedBox(
        widthFactor: width,
        heightFactor: height,
        child: page == null && PlatformDetection.isPc
            ? _dissolve(picture)
            : CustomPaint(
                foregroundPainter: _CornerFadePainter(
                  fade,
                  page ?? AppColorScheme.background,
                ),
                child: picture,
              ),
      ),
    );
  }

  /// The fade taken out of the picture itself. With Glass Quality at full, as a
  /// PC can run it, the page behind isn't the gradient that the painter paints.
  Widget _dissolve(Widget picture) {
    Widget dissolve(
      Alignment start,
      Alignment end,
      double share,
      Widget child,
    ) => ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: LinearGradient(
        begin: start,
        end: end,
        colors: const [Color(0x00000000), Color(0xFF000000)],
        stops: [0, share],
      ).createShader,
      child: child,
    );
    return dissolve(
      Alignment.centerLeft,
      Alignment.centerRight,
      fade.across,
      dissolve(
        Alignment.bottomCenter,
        Alignment.topCenter,
        1 - fade.until,
        picture,
      ),
    );
  }
}

/// The page itself, painted over the corner picture where that has faded.
/// A single colour would show as a step along the picture's edges under the
/// Glass theme, whose [background] lets a gradient through.
class _CornerFadePainter extends CustomPainter {
  const _CornerFadePainter(this.fade, this.background);

  final CornerFade fade;
  final Color background;

  /// How finely the mesh follows the fades, across and down.
  static const _across = 20;
  static const _down = 26;

  static final _made = <CornerFade, (Color, Size, ui.Vertices)>{};

  /// The page as a mesh, see-through where the picture shows: drawn in one go,
  /// with no image to make first, and not at all where the picture is whole.
  ui.Vertices _mesh(Size size) {
    final made = _made[fade];
    if (made != null && made.$1 == background && made.$2 == size) {
      return made.$3;
    }
    final xs = [
      for (var i = 0; i <= _across; i++) fade.across * i / _across,
      for (var i = 1; i <= 4; i++) fade.across + (1 - fade.across) * i / 4,
    ];
    final ys = [
      for (var i = 0; i <= 4; i++) fade.until * i / 4,
      for (var i = 1; i <= _down; i++)
        fade.until + (1 - fade.until) * i / _down,
    ];
    final positions = Float32List(xs.length * ys.length * 2);
    final colors = Int32List(xs.length * ys.length);
    final indices = <int>[];
    var at = 0;
    for (final (row, y) in ys.indexed) {
      for (final (column, x) in xs.indexed) {
        positions[at * 2] = x * size.width;
        positions[at * 2 + 1] = y * size.height;
        colors[at] = _page(
          x,
          y,
          size,
        ).withValues(alpha: 1 - fade.shown(x, y)).toARGB32();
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
    _made[fade] = (background, size, mesh);
    return mesh;
  }

  /// The page's colour [x] across and [y] down the box, in shares of it.
  Color _page(double x, double y, Size size) {
    if (background.a == 1) return background;
    const sheen = GlassBackdrop.sheen;
    // The gradient runs from the screen's top right, which is also the box's,
    // to its bottom left.
    final run = Offset(
      -size.width / CornerPicture.width,
      size.height / CornerPicture.height,
    );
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
  bool shouldRepaint(_CornerFadePainter oldDelegate) =>
      oldDelegate.fade != fade || oldDelegate.background != background;
}
