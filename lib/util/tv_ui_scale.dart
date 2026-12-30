/// The one design canvas every television lays out on.
///
/// A TV hands Flutter whatever logical size its density claims, and the two
/// common answers are a long way apart: tvOS reports 1920 points across, a
/// 1080p Android TV at density two reports 960. Every constant in a ten foot
/// layout is written for one of them, so on the other the whole app draws at
/// the wrong size.
///
/// So the app doesn't lay out on the panel's canvas at all. It lays out on
/// this one and scales the result to fill the screen, which makes every TV
/// agree whatever density it reports.
///
/// Platform views can't follow a Dart side canvas, so each one undoes this for
/// itself through UnscaledPlatformView rather than being sized from here.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'platform_detection.dart';

/// The canvas width every TV normalizes to. A 1080p panel lands on 1150x647
/// at an effective density of about 1.67, which is what the ten foot layouts
/// are sized against.
const double kTvDesignWidth = 1150;

/// The scale a 1920 wide panel is driven at on [kTvDesignWidth].
const double kTvTargetScale = 1920 / kTvDesignWidth;

/// A length measured in px on a 1920 wide panel, as a length on the design
/// canvas.
double tvPx(double px) => px / kTvTargetScale;

/// How much to magnify the design canvas to fill a panel [realWidth] points
/// across. One means the panel is already the design canvas.
double tvUiScaleFor(double realWidth) =>
    realWidth <= 0 ? 1.0 : realWidth / kTvDesignWidth;

/// The canvas a panel of [realSize] lays out on. Always [kTvDesignWidth]
/// across, whatever density the platform reported.
Size tvUiLogicalSize(Size realSize) {
  final scale = tvUiScaleFor(realSize.width);
  return Size(realSize.width / scale, realSize.height / scale);
}

/// Whether a panel of [realWidth] is near enough the design canvas that
/// scaling it would buy nothing but a transform layer.
bool tvUiScaleIsNegligible(double realWidth) =>
    (tvUiScaleFor(realWidth) - 1.0).abs() < 0.005;

/// How much to magnify a window of [size] on Windows. Between a small window
/// and a very wide one everything keeps its size, so a wider window shows more
/// titles. The layouts don't fit under 1000 by 640, and past 1920 across they
/// get too small to read.
double pcUiScaleFor(Size size) {
  if (size.isEmpty) return 1;
  final fits = math.min(size.width / 1000, size.height / 640);
  final wide = size.width / 1920;
  return math.max(math.min(1.0, fits), math.min(wide, fits));
}

/// A page's room at its left and right edges: [tv], which keeps clear of the
/// edges some TVs cut off, or the one narrower margin every page has in a
/// window on Windows.
double pageSide(double tv) => PlatformDetection.isPc ? pcPageSide : tv;

const pcPageSide = 28.0;

/// The back arrow of a page with no top bar in a window on Windows: how far
/// down it sits, and how much of the page's top is kept for it.
const pcBackTop = 16.0;
const pcBackRoom = 66.0;

/// Lays [child] out on the design canvas and scales it to fill the screen.
class TvUiScale extends StatelessWidget {
  const TvUiScale({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final realSize = mq.size;
    // A window changes size as it's dragged, so it never drops the box around
    // [child]: that would start the whole app over.
    final pc = PlatformDetection.isPc;
    if (!pc && tvUiScaleIsNegligible(realSize.width)) return child;
    final scale = pc ? pcUiScaleFor(realSize) : tvUiScaleFor(realSize.width);
    final logicalSize = pc ? realSize / scale : tvUiLogicalSize(realSize);
    EdgeInsets scaleInsets(EdgeInsets insets, {bool zeroTop = false}) =>
        EdgeInsets.fromLTRB(
          insets.left / scale,
          zeroTop ? 0 : insets.top / scale,
          insets.right / scale,
          insets.bottom / scale,
        );
    return FittedBox(
      fit: BoxFit.fill,
      child: SizedBox(
        width: logicalSize.width,
        height: logicalSize.height,
        child: MediaQuery(
          data: mq.copyWith(
            size: logicalSize,
            devicePixelRatio: mq.devicePixelRatio * scale,
            padding: scaleInsets(mq.padding, zeroTop: true),
            viewPadding: scaleInsets(mq.viewPadding, zeroTop: true),
            viewInsets: scaleInsets(mq.viewInsets),
          ),
          child: child,
        ),
      ),
    );
  }
}
