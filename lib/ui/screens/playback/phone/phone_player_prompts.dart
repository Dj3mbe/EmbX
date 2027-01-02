import 'package:flutter/material.dart';

import '../../../widgets/offline_aware_image.dart';
import '../tv/tv_player_chrome.dart';
import 'phone_player_controls.dart';

/// A pill that fills as its time runs out, the TV's Skip Intro at a phone's
/// size.
class PhoneTimedPill extends StatelessWidget {
  const PhoneTimedPill({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.elapsed = 0,
    this.focusNode,
  });

  final String label;
  final IconData? icon;
  final VoidCallback onTap;

  /// How much of its time is over, from 0 to 1.
  final double elapsed;
  final FocusNode? focusNode;

  static const height = 46.0;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: Material(
      color: Colors.black.withValues(alpha: 0.65),
      shape: StadiumBorder(
        side: BorderSide(color: TvPlayerChrome.paper.withValues(alpha: 0.4)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        focusNode: focusNode,
        onTap: onTap,
        child: Stack(
          children: [
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: elapsed.clamp(0.0, 1.0),
                child: ColoredBox(
                  color: TvPlayerChrome.paper.withValues(alpha: 0.22),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: height),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 21, color: TvPlayerChrome.paper),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TvPlayerType.buttonLabel.copyWith(
                          fontSize: 15.5,
                          color: TvPlayerChrome.paper,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Skip Intro and its like, with a way to put it off.
class PhoneSkipPrompt extends StatelessWidget {
  const PhoneSkipPrompt({
    super.key,
    required this.label,
    required this.dismissLabel,
    required this.elapsed,
    required this.onSkip,
    required this.onDismiss,
    this.focusNode,
  });

  final String label;
  final String dismissLabel;
  final double elapsed;
  final VoidCallback onSkip;
  final VoidCallback onDismiss;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 10,
    children: [
      PhonePlayerDisc(
        icon: Icons.close_rounded,
        label: dismissLabel,
        size: 42,
        iconSize: 20,
        onTap: onDismiss,
      ),
      PhoneTimedPill(
        label: label,
        elapsed: elapsed,
        onTap: onSkip,
        focusNode: focusNode,
      ),
    ],
  );
}

/// What plays next, over the end of a title: its still beside its name, then
/// [primary] and Close.
class PhoneUpNextCard extends StatelessWidget {
  const PhoneUpNextCard({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.closeLabel,
    required this.onClose,
    this.details = const [],
    this.imageUrl,
    this.primary,
    this.closeFocus,
  });

  final String eyebrow;
  final String title;

  /// A line each under [title].
  final List<String> details;
  final String? imageUrl;

  /// Plays it, or null where there's nothing to play yet.
  final Widget? primary;
  final String closeLabel;
  final VoidCallback onClose;
  final FocusNode? closeFocus;

  @override
  Widget build(BuildContext context) {
    final imageUrl = this.imageUrl;
    final primary = this.primary;
    return Container(
      constraints: const BoxConstraints(maxWidth: 340),
      padding: const EdgeInsets.all(14),
      clipBehavior: Clip.antiAlias,
      decoration: TvPlayerChrome.panel(),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (imageUrl != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: OfflineAwareImage(
                      imageUrl: imageUrl,
                      width: 120,
                      height: 67.5,
                      fit: BoxFit.cover,
                      placeholder: (_, _) =>
                          const ColoredBox(color: TvPlayerChrome.card),
                      errorWidget: (_, _, _) =>
                          const ColoredBox(color: TvPlayerChrome.card),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        eyebrow.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TvPlayerType.eyebrow.copyWith(fontSize: 11.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TvPlayerType.row.copyWith(
                          fontSize: 15.5,
                          height: 1.25,
                          color: TvPlayerChrome.paper,
                        ),
                      ),
                      for (final detail in details)
                        Text(
                          detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.35,
                            color: TvPlayerChrome.graphite,
                          ),
                        ),
                    ],
                  ),
                ),
                if (primary == null) ...[const SizedBox(width: 12), _close()],
              ],
            ),
            if (primary != null) ...[
              const SizedBox(height: 12),
              Row(
                spacing: 10,
                children: [
                  Expanded(child: primary),
                  _close(),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _close() => PhonePlayerDisc(
    icon: Icons.close_rounded,
    label: closeLabel,
    size: 44,
    iconSize: 21,
    focusNode: closeFocus,
    onTap: onClose,
  );
}
