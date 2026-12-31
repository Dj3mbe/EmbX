import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:embx_design/embx_design.dart';

import '../../../l10n/app_localizations.dart';
import '../../../util/platform_detection.dart';
import '../../screens/playback/tv/tv_player_chrome.dart';
import '../../screens/playback/tv/tv_player_menu.dart';
import '../adaptive/sf_symbol.dart';

class DelayFooter extends StatefulWidget {
  const DelayFooter({
    super.key,
    required this.initialDelay,
    required this.label,
    this.minDelay,
    this.maxDelay,
    required this.onDelayChanged,
    required this.formatDelay,
    this.resetDelay = 0.0,
  });

  final double initialDelay;
  final String label;
  final double? minDelay;
  final double? maxDelay;
  final void Function(double delay) onDelayChanged;
  final String Function(double seconds) formatDelay;

  /// The saved default when there is one, so Reset undoes only this
  /// playback's adjustment.
  final double resetDelay;

  @override
  State<DelayFooter> createState() => _DelayFooterState();
}

class _DelayFooterState extends State<DelayFooter> {
  // Lip sync is noticeable well below 100 ms, so there's a 10 ms step too.
  static const _fineStep = 0.01;
  static const _coarseStep = 0.1;

  late double _delay;

  @override
  void initState() {
    super.initState();
    _delay = widget.initialDelay;
  }

  void _adjust(double delta) {
    // Snapped to whole milliseconds, so repeated steps don't drift on
    // floating point error.
    var next = ((_delay + delta) * 1000).roundToDouble() / 1000;
    final min = widget.minDelay;
    final max = widget.maxDelay;
    if (min != null && next < min) next = min;
    if (max != null && next > max) next = max;
    if (next == _delay) return;
    setState(() => _delay = next);
    widget.onDelayChanged(next);
  }

  void _reset() {
    setState(() => _delay = widget.resetDelay);
    widget.onDelayChanged(widget.resetDelay);
  }

  /// On TV, the player's rows: Left and Right change the delay on the focused
  /// row, and the box stays open so the change can be judged.
  Widget _buildTv(AppLocalizations l10n) => Padding(
    padding: const EdgeInsets.fromLTRB(17, 0, 17, 0),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(widget.label, style: TvPlayerType.dialogTitle),
              ),
              Text(
                widget.formatDelay(_delay),
                style: TvPlayerType.dialogTitle.copyWith(
                  color: AppColorScheme.accent,
                ),
              ),
            ],
          ),
        ),
        for (final (name, step) in const [
          ('Adjust', _coarseStep),
          ('Fine adjust', _fineStep),
        ])
          _DelayRow(
            label: name,
            value: PlatformDetection.isPc
                ? '${(step * 1000).round()} ms'
                : '◂  ${(step * 1000).round()} ms  ▸',
            autofocus: step == _coarseStep,
            onStep: (direction) => _adjust(step * direction),
          ),
        _DelayRow(label: l10n.reset, onSelect: _reset),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (PlatformDetection.isTV) return _buildTv(l10n);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.label,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: AppTypography.fontSizeSm,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                widget.formatDelay(_delay),
                style: TextStyle(
                  color: AppColorScheme.accent,
                  fontSize: AppTypography.fontSizeSm,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _stepButton(
                l10n,
                -_coarseStep,
                Icons.remove_circle_outline,
              ),
              _stepButton(l10n, -_fineStep, Icons.remove),
              const Spacer(),
              OutlinedButton(
                autofocus: true,
                onPressed: _reset,
                style: OutlinedButton.styleFrom(
                  side: ThemeRegistry.active.borders.chipBorder,
                ),
                child: Text(
                  l10n.reset,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              const Spacer(),
              _stepButton(l10n, _fineStep, Icons.add),
              _stepButton(
                l10n,
                _coarseStep,
                Icons.add_circle_outline,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stepButton(AppLocalizations l10n, double delta, IconData icon) {
    final ms = (delta.abs() * 1000).round();
    final label = delta < 0 ? l10n.delayMinusMs(ms) : l10n.delayPlusMs(ms);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: () => _adjust(delta),
          icon: AdaptiveIcon(icon, color: Colors.white, size: 28),
          tooltip: label,
        ),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: AppTypography.fontSizeXs,
          ),
        ),
      ],
    );
  }
}

/// A row of the TV delay box, in the player's row look.
class _DelayRow extends StatefulWidget {
  const _DelayRow({
    required this.label,
    this.value,
    this.autofocus = false,
    this.onStep,
    this.onSelect,
  });

  final String label;
  final String? value;
  final bool autofocus;

  /// Left is -1 and Right is 1; holding the key repeats.
  final ValueChanged<int>? onStep;
  final VoidCallback? onSelect;

  @override
  State<_DelayRow> createState() => _DelayRowState();
}

class _DelayRowState extends State<_DelayRow> {
  final _focusNode = FocusNode(debugLabel: 'DelayRow');

  @override
  void initState() {
    super.initState();
    // On TV a navigator observer focuses a new route's first focusable after
    // autofocus resolves, so the row takes it back here.
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TvMenuRow(
    focusNode: _focusNode,
    autofocus: widget.autofocus,
    label: widget.label,
    value: widget.value,
    onSelect: widget.onSelect ?? () {},
    onStep: widget.onStep,
    onKey: (event) {
      final direction = event.logicalKey == LogicalKeyboardKey.arrowLeft
          ? -1
          : event.logicalKey == LogicalKeyboardKey.arrowRight
          ? 1
          : 0;
      if (direction == 0) return KeyEventResult.ignored;
      if (event is! KeyUpEvent) widget.onStep?.call(direction);
      return KeyEventResult.handled;
    },
  );
}
