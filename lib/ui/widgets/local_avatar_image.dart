import 'package:flutter/material.dart';

import '../../data/services/local_avatar.dart';
import 'image_source.dart';

/// The picture picked in Settings for this device, drawn in a circle of
/// [size]; [fallback] shows while none is picked. Decoded at the size it is
/// painted.
class LocalAvatarImage extends StatelessWidget {
  const LocalAvatarImage({
    super.key,
    required this.size,
    required this.fallback,
  });

  final double size;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final width = ArtworkDecode.stepUp((size * dpr).ceil()).clamp(1, 512);
    return ValueListenableBuilder<String?>(
      valueListenable: LocalAvatar.current,
      builder: (context, id, _) {
        if (id == null) return fallback;
        return ColoredBox(
          color: const Color(0x1AFFFFFF),
          child: Image(
            image: ResizeImage(AssetImage(avatarAsset(id)), width: width),
            width: size,
            height: size,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
          ),
        );
      },
    );
  }
}

/// [defaultAvatar] in a circle of [size].
class DefaultAvatarImage extends StatelessWidget {
  const DefaultAvatarImage({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Image.asset(
      avatarAsset(defaultAvatar),
      width: size,
      height: size,
      cacheWidth: ArtworkDecode.stepUp((size * dpr).ceil()).clamp(1, 512),
    );
  }
}
