import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';

import '../../../data/services/local_avatar.dart';
import '../../../util/focus/dpad_keys.dart';
import '../../../util/pc_words.dart';
import '../../../util/platform_detection.dart';
import '../../widgets/image_source.dart';
import '../../widgets/login_scaffold.dart' show LoginPhoneButton;
import '../../widgets/settings/embx_settings_style.dart';
import 'settings_app_bar.dart';

/// The avatars on a carousel that goes round without an end: one large in the
/// middle, its neighbours smaller, dimmed and turned, and a line of small ones
/// under it showing where it stands. The pick is stored on the device only,
/// never sent to Emby, so people sharing one login can each have their own.
///
/// Only the avatars on screen are built, each decoded at the size it's painted.
class AvatarPackPage extends StatefulWidget {
  const AvatarPackPage({super.key});

  @override
  State<AvatarPackPage> createState() => _AvatarPackPageState();
}

class _AvatarPackPageState extends State<AvatarPackPage>
    with SingleTickerProviderStateMixin {
  static const _settle = Duration(milliseconds: 220);

  /// The place in the middle, counted on past either end of the pack.
  late int _place = bkAvatars.indexOf(
    LocalAvatar.current.value ?? defaultAvatar,
  );

  /// The same while it moves, with the part of a step it is through.
  late final _position = AnimationController.unbounded(
    vsync: this,
    value: _place.toDouble(),
  );

  EmbxCaptionController? _caption;
  bool _focused = false;

  static String _idAt(int place) => bkAvatars[place % bkAvatars.length];

  /// The page has no captions, and the avatars can use their bar's room.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_caption != null) return;
    _caption = EmbxCaptionScope.maybeOf(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _caption?.cover(this);
    });
  }

  @override
  void dispose() {
    final caption = _caption;
    if (caption != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => caption.uncover(this));
    }
    _position.dispose();
    super.dispose();
  }

  void _goTo(int place) {
    if (place != _place) setState(() => _place = place);
    if (MediaQuery.disableAnimationsOf(context)) {
      _position.value = place.toDouble();
    } else {
      unawaited(
        _position.animateTo(
          place.toDouble(),
          duration: _settle,
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  void _drag(double places) {
    _position.value -= places;
    final place = _position.value.round();
    if (place != _place) setState(() => _place = place);
  }

  void _choose() => unawaited(LocalAvatar.save(_idAt(_place)));

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    final key = event.logicalKey;
    if (event.isActionable && (key.isLeftKey || key.isRightKey)) {
      _goTo(_place + (key.isLeftKey ? -1 : 1));
      return KeyEventResult.handled;
    }
    if (isActivateKey(event)) {
      _choose();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: buildSettingsAppBar(context, const Text('Avatar')),
    body: SafeArea(
      top: false,
      child: ValueListenableBuilder<String?>(
        valueListenable: LocalAvatar.current,
        builder: (context, saved, _) => LayoutBuilder(
          builder: (context, constraints) => _buildPage(constraints, saved),
        ),
      ),
    ),
  );

  Widget _buildPage(BoxConstraints constraints, String? saved) {
    final remote = PlatformDetection.isTV;
    final width = constraints.maxWidth;
    final height = constraints.maxHeight;
    // A phone on its side has room for the large ones alone.
    final hasStrip = height >= 330;
    final stripSize = remote ? 48.0 : 44.0;
    final below =
        (hasStrip ? stripSize + 34 : 0) +
        (remote ? 60 : LoginPhoneButton.height + 36);
    final size = math
        .min(math.min(height - below - _Carousel.margin, width * 0.6), 300.0)
        .clamp(96.0, 300.0);
    final isSaved = _idAt(_place) == saved;

    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height, minWidth: width),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Focus(
              autofocus: true,
              onFocusChange: (focused) => setState(() => _focused = focused),
              onKeyEvent: _onKey,
              child: Semantics(
                button: true,
                label: 'Avatar',
                value: _placeLabel(_place),
                increasedValue: _placeLabel(_place + 1),
                decreasedValue: _placeLabel(_place - 1),
                onIncrease: () => _goTo(_place + 1),
                onDecrease: () => _goTo(_place - 1),
                onTap: _choose,
                child: _Carousel(
                  position: _position,
                  size: size,
                  width: width,
                  lit: _focused || !remote,
                  onDrag: _drag,
                  onGoTo: _goTo,
                  onChoose: PlatformDetection.isPc ? _choose : null,
                ),
              ),
            ),
            if (remote)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  isSaved ? 'Saved' : pcWords('Press OK to choose'),
                  style: TextStyle(
                    fontSize: 19.2,
                    color: isSaved
                        ? EmbxSettingsMetrics.secondaryText
                        : AppColorScheme.onSurface,
                  ),
                ),
              ),
            if (hasStrip)
              Padding(
                padding: const EdgeInsets.only(top: 22),
                child: _Strip(
                  position: _position,
                  size: stripSize,
                  width: width,
                  saved: saved,
                  onGoTo: _goTo,
                ),
              ),
            if (!remote)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: LoginPhoneButton(
                    label: isSaved ? 'Saved' : 'Use This Avatar',
                    onPressed: isSaved ? null : _choose,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _placeLabel(int place) =>
      '${place % bkAvatars.length + 1} of ${bkAvatars.length}';
}

/// The large avatars. Drag to turn it, or tap one beside the middle.
class _Carousel extends StatelessWidget {
  const _Carousel({
    required this.position,
    required this.size,
    required this.width,
    required this.lit,
    required this.onDrag,
    required this.onGoTo,
    this.onChoose,
  });

  final AnimationController position;
  final double size;
  final double width;

  /// Whether the ring round the middle shows in the accent.
  final bool lit;
  final ValueChanged<double> onDrag;
  final ValueChanged<int> onGoTo;

  /// What a click on the middle one does in a window on Windows.
  final VoidCallback? onChoose;

  /// The ring's room, above and below together.
  static const margin = 24.0;
  static const _ringGap = 5.0;
  static const _ringWidth = 4.0;

  static const _maxTurn = 32 * math.pi / 180;
  static const _scales = [1.0, 0.74, 0.58, 0.46, 0.4];
  static const _dims = [0.0, 0.28, 0.5, 0.65, 0.7];

  double get _step => size * 0.77;

  /// [values] at [distance] places from the middle.
  static double _at(List<double> values, double distance) {
    final from = math.min(distance.floor(), values.length - 2);
    return lerpDouble(
      values[from],
      values[from + 1],
      math.min(distance - from, 1),
    )!;
  }

  /// How far from the middle an avatar [offset] places along stands.
  double _shift(double offset) {
    final distance = offset.abs();
    return offset.sign *
        _step *
        (distance <= 1 ? distance : 1 + 0.72 * (distance - 1));
  }

  void _onTapUp(TapUpDetails details) {
    final from = details.localPosition.dx - width / 2;
    if (from.abs() <= size / 2) {
      onChoose?.call();
      return;
    }
    final places = from.abs() <= size / 2 + size * _scales[1] * 0.8 ? 1 : 2;
    onGoTo(position.value.round() + (from < 0 ? -places : places));
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return GestureDetector(
      excludeFromSemantics: true,
      behavior: HitTestBehavior.opaque,
      onTapUp: _onTapUp,
      onHorizontalDragUpdate: (details) =>
          onDrag((details.primaryDelta ?? 0) / _step),
      onHorizontalDragEnd: (details) {
        // A flick runs on a few places, as far as it was hard.
        final run = -(details.primaryVelocity ?? 0) / _step * 0.18;
        onGoTo((position.value + run.clamp(-6.0, 6.0)).round());
      },
      child: ClipRect(
        child: SizedBox(
          width: width,
          height: size + margin,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: position,
                  builder: (context, _) => Stack(
                    alignment: Alignment.center,
                    children: _buildAvatars(_decodeWidth(size, dpr)),
                  ),
                ),
              ),
              IgnorePointer(
                child: Container(
                  width: size + 2 * (_ringGap + _ringWidth),
                  height: size + 2 * (_ringGap + _ringWidth),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: AccentRing.all(
                      width: _ringWidth,
                      color: lit
                          ? AppColorScheme.accent
                          : AppColorScheme.onSurface.withValues(alpha: 0.25),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The avatars in view, the nearest to the middle painted last.
  List<Widget> _buildAvatars(int decodeWidth) {
    final middle = position.value;
    final places = [
      for (var i = middle.round() - 3; i <= middle.round() + 3; i++)
        if (_shift(i - middle).abs() - size * 0.3 < width / 2) i,
    ]..sort((a, b) => (b - middle).abs().compareTo((a - middle).abs()));
    return [
      for (final place in places)
        Transform(
          key: ValueKey(place),
          alignment: Alignment.center,
          transform: _transform(place - middle),
          child: _Avatar(
            id: _AvatarPackPageState._idAt(place),
            size: size,
            decodeWidth: decodeWidth,
            dim: _at(_dims, (place - middle).abs()),
          ),
        ),
    ];
  }

  Matrix4 _transform(double offset) {
    final scale = _at(_scales, offset.abs());
    return Matrix4.translationValues(_shift(offset), 0, 0)
      ..setEntry(3, 2, 0.0011)
      ..rotateY(_maxTurn * offset.clamp(-1.0, 1.0))
      ..scaleByDouble(scale, scale, 1.0, 1.0);
  }
}

/// The small ones: the large avatar's place among the others.
class _Strip extends StatelessWidget {
  const _Strip({
    required this.position,
    required this.size,
    required this.width,
    required this.saved,
    required this.onGoTo,
  });

  final AnimationController position;
  final double size;
  final double width;
  final String? saved;
  final ValueChanged<int> onGoTo;

  static const _ringRoom = 4.0;
  double get _step => size + 14;

  @override
  Widget build(BuildContext context) {
    final decodeWidth = _decodeWidth(
      size,
      MediaQuery.devicePixelRatioOf(context),
    );
    return ExcludeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) => onGoTo(
          position.value.round() +
              ((details.localPosition.dx - width / 2) / _step).round(),
        ),
        child: ClipRect(
          child: SizedBox(
            width: width,
            height: size + 2 * _ringRoom,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: position,
                    builder: (context, _) => Stack(
                      alignment: Alignment.center,
                      children: _buildAvatars(decodeWidth),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: Container(
                    width: size + 2 * _ringRoom,
                    height: size + 2 * _ringRoom,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: AccentRing.all(
                        width: 2,
                        color: AppColorScheme.accent,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildAvatars(int decodeWidth) {
    final middle = position.value;
    final reach = (width / 2 / _step).ceil();
    return [
      for (
        var place = middle.round() - reach;
        place <= middle.round() + reach;
        place++
      )
        Transform.translate(
          key: ValueKey(place),
          offset: Offset((place - middle) * _step, 0),
          child: _small(place, middle, decodeWidth),
        ),
    ];
  }

  Widget _small(int place, double middle, int decodeWidth) {
    final id = _AvatarPackPageState._idAt(place);
    final avatar = _Avatar(
      id: id,
      size: size,
      decodeWidth: decodeWidth,
      dim: math.min((place - middle).abs(), 1) * 0.45,
    );
    if (id != saved) return avatar;
    return Stack(
      children: [
        avatar,
        Positioned(
          right: 0,
          bottom: 0,
          // A dark disc under the fill, which can be see-through: the avatar's
          // own colours would show behind the tick.
          child: DecoratedBox(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF0B0C10),
            ),
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColorScheme.selectedFill,
                gradient: AppColorScheme.selectedShine,
              ),
              child: Icon(
                Icons.check,
                size: 11,
                color: AppColorScheme.selectedContent,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The pack's files are 512 px; nothing is decoded larger.
int _decodeWidth(double size, double dpr) =>
    ArtworkDecode.stepUp((size * dpr).ceil()).clamp(1, 512);

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.id,
    required this.size,
    required this.decodeWidth,
    required this.dim,
  });

  final String id;
  final double size;
  final int decodeWidth;

  /// How far it is darkened, from 0 to 1.
  final double dim;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: Image(
      image: ResizeImage(AssetImage(avatarAsset(id)), width: decodeWidth),
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
      // Blended as the picture is painted, which needs no layer of its own.
      color: dim == 0 ? null : Colors.black.withValues(alpha: dim),
      colorBlendMode: BlendMode.srcATop,
      // Its place holds until it's decoded, so running past them stays even.
      frameBuilder: (context, child, frame, _) => frame == null
          ? ColoredBox(
              color: AppColorScheme.onSurface.withValues(alpha: 0.08),
              child: child,
            )
          : child,
    ),
  );
}
