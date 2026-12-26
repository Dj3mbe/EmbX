import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../util/playback_time_label.dart';

/// One run of Left/Right taps: how far it moved in all and where it lands.
typedef TvSkipChipState = ({int deltaSeconds, Duration target, bool visible});

/// BK's skip chip (TvSkipSeekIndicator.kt): the taps so far added up, "+30s",
/// and the time they land on. It fades out while keeping its last values.
class TvSkipChip extends StatelessWidget {
  const TvSkipChip({super.key, required this.state});

  final TvSkipChipState state;

  static const _figures = [FontFeature.tabularFigures()];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final delta = state.deltaSeconds;
    final sign = delta < 0 ? '\u2212' : '+';
    return AnimatedOpacity(
      opacity: state.visible ? 1 : 0,
      duration: const Duration(milliseconds: 150),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.42),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.8, vertical: 9.6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$sign${l10n.secondsValue(delta.abs())}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26.4,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                  fontFeatures: _figures,
                ),
              ),
              const SizedBox(width: 10.8),
              Text(
                formatPlaybackDuration(state.target),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: 19.2,
                  fontWeight: FontWeight.w600,
                  fontFeatures: _figures,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
