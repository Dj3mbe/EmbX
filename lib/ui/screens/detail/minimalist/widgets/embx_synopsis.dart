import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../l10n/app_localizations.dart';
import '../../../../../util/focus/dpad_keys.dart';
import '../../../../widgets/overlay_sheet.dart';
import '../../../../widgets/pc_pointed.dart';
import '../../../../widgets/settings/embx_settings_style.dart';

/// The header's description, as BK's TvExpandableSynopsis: only a clipped
/// one takes focus, and OK opens the whole text in a box.
class EmbxSynopsis extends StatefulWidget {
  const EmbxSynopsis({
    super.key,
    required this.preview,
    required this.fullText,
    required this.dialogTitle,
    required this.style,
    required this.maxLines,
    required this.focusNode,
    required this.onFocusableChanged,
    this.onArrowUp,
    this.onArrowDown,
  });

  /// What the header shows, which may lead with an episode's name.
  final String preview;

  /// What the box shows.
  final String fullText;
  final String dialogTitle;
  final TextStyle style;
  final int maxLines;
  final FocusNode focusNode;

  /// Tells the page whether Up from the buttons should land here.
  final ValueChanged<bool> onFocusableChanged;
  final VoidCallback? onArrowUp;
  final VoidCallback? onArrowDown;

  /// Room between the highlight's edge and the text. The page shifts the
  /// block left by it, so the text lines up with the title.
  static const inset = 12.0;

  @override
  State<EmbxSynopsis> createState() => _EmbxSynopsisState();
}

class _EmbxSynopsisState extends State<EmbxSynopsis> {
  bool _focused = false;
  bool? _reported;

  // The last measurement, so moving between episodes of the same length
  // doesn't lay the text out twice.
  String? _measuredText;
  double? _measuredWidth;
  bool _clipped = false;

  bool _isClipped(double width) {
    if (_measuredText == widget.preview && _measuredWidth == width) {
      return _clipped;
    }
    final painter = TextPainter(
      text: TextSpan(text: widget.preview, style: widget.style),
      maxLines: widget.maxLines,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: width);
    _clipped = painter.didExceedMaxLines;
    painter.dispose();
    _measuredText = widget.preview;
    _measuredWidth = width;
    return _clipped;
  }

  void _report(bool focusable) {
    if (_reported == focusable) return;
    _reported = focusable;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onFocusableChanged(focusable);
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key.isSelectKey) {
      if (event is KeyDownEvent) _openFullText();
      return KeyEventResult.handled;
    }
    if (key.isUpKey && widget.onArrowUp != null) {
      widget.onArrowUp!();
      return KeyEventResult.handled;
    }
    if (key.isDownKey && widget.onArrowDown != null) {
      widget.onArrowDown!();
      return KeyEventResult.handled;
    }
    // Nothing sits beside the description.
    if (key.isLeftKey || key.isRightKey) return KeyEventResult.handled;
    return KeyEventResult.ignored;
  }

  void _openFullText() => showFocusRestoringDialog<void>(
    context: context,
    useRootNavigator: false,
    builder: (_) =>
        _SynopsisBox(title: widget.dialogTitle, text: widget.fullText),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final clipped = _isClipped(
        (constraints.maxWidth - EmbxSynopsis.inset * 2).clamp(
          0.0,
          double.infinity,
        ),
      );
      _report(clipped);
      return PcPointed.wrap(_focused, enabled: clipped, (lit) {
      final highlighted = clipped && lit;
      return Focus(
        focusNode: widget.focusNode,
        canRequestFocus: clipped,
        skipTraversal: !clipped,
        onFocusChange: (focused) => setState(() => _focused = focused),
        onKeyEvent: _onKey,
        child: GestureDetector(
          onTap: clipped ? _openFullText : null,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: EmbxSynopsis.inset,
            ),
            decoration: highlighted
                ? BoxDecoration(
                    color: EmbxSettingsMetrics.focusedFill,
                    borderRadius: BorderRadius.circular(12),
                  )
                : null,
            child: Text(
              widget.preview,
              maxLines: widget.maxLines,
              overflow: TextOverflow.ellipsis,
              style: highlighted
                  ? widget.style.copyWith(
                      color: EmbxSettingsMetrics.focusedText,
                      shadows: const [],
                    )
                  : widget.style,
            ),
          ),
        ),
      );
      });
    },
  );
}

/// BK's synopsis box: the title with Close beside it, the text scrolling
/// under them. Up and Down scroll; OK on Close or Back closes it.
class _SynopsisBox extends StatefulWidget {
  const _SynopsisBox({required this.title, required this.text});

  final String title;
  final String text;

  @override
  State<_SynopsisBox> createState() => _SynopsisBoxState();
}

class _SynopsisBoxState extends State<_SynopsisBox> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (!key.isUpKey && !key.isDownKey) return KeyEventResult.ignored;
    if (event is KeyUpEvent || !_scroll.hasClients) {
      return KeyEventResult.handled;
    }
    final position = _scroll.position;
    final step = position.viewportDimension * 0.65 * (key.isDownKey ? 1 : -1);
    _scroll.animateTo(
      (position.pixels + step).clamp(0.0, position.maxScrollExtent),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final height = MediaQuery.sizeOf(context).height;
    return Center(
      child: Material(
        color: EmbxSettingsMetrics.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EmbxPanel.radius),
          side: const BorderSide(color: EmbxSettingsMetrics.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 648, maxHeight: height * 0.8),
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: _onKey,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(34, 29, 34, 29),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 25,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            color: EmbxSettingsMetrics.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 24),
                      _CloseButton(
                        label: l10n.close,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 19),
                  Flexible(
                    child: SingleChildScrollView(
                      controller: _scroll,
                      child: Text(
                        widget.text,
                        style: const TextStyle(
                          fontSize: 20.4,
                          height: 1.47,
                          color: EmbxSettingsMetrics.text,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CloseButton extends StatefulWidget {
  const _CloseButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  State<_CloseButton> createState() => _CloseButtonState();
}

class _CloseButtonState extends State<_CloseButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_focused, _build);

  Widget _build(bool lit) => Focus(
    autofocus: true,
    onFocusChange: (focused) => setState(() => _focused = focused),
    onKeyEvent: (_, event) {
      if (!event.logicalKey.isSelectKey) return KeyEventResult.ignored;
      if (event is KeyDownEvent) widget.onPressed();
      return KeyEventResult.handled;
    },
    child: GestureDetector(
      onTap: widget.onPressed,
      child: Semantics(
        button: true,
        label: widget.label,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: lit
                ? EmbxSettingsMetrics.focusedFill
                : EmbxSettingsMetrics.restingFill,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            Icons.close_rounded,
            size: 22,
            color: lit
                ? EmbxSettingsMetrics.focusedText
                : EmbxSettingsMetrics.text,
          ),
        ),
      ),
    ),
  );
}
