import 'dart:math' as math;

import 'package:custom_tv_text_field/custom_tv_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:embx_design/embx_design.dart';

import '../../l10n/app_localizations.dart';
import '../../util/platform_detection.dart';
import '../screens/playback/tv/tv_player_chrome.dart';
import 'overlay_sheet.dart';

Future<T?> showStyledPlayerDialog<T>(
  BuildContext context, {
  required String title,
  String? subtitle,
  required Widget Function(BuildContext ctx) builder,
  bool showCancel = false,
  double maxWidth = 440,
  bool useRootNavigator = true,
  bool barrierDismissible = true,
  ImageProvider? titleImage,
  bool sidePanel = false,
  Set<LogicalKeyboardKey> closeKeys = const {},
  Widget Function(BuildContext ctx)? titleBuilder,
  bool bkPanel = false,
  double bkWidth = TvPlayerChrome.pickerWidth,
  Color? fill,
}) {
  return showFocusRestoringDialog<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    barrierDismissible: barrierDismissible,
    closeKeys: closeKeys,
    builder: (dialogContext) {
      final mediaQuery = MediaQuery.of(dialogContext);

      return ValueListenableBuilder<bool>(
        valueListenable: CustomTVTextField.isKeyboardVisibleNotifier,
        builder: (context, isKeyboardVisible, _) {
          final isTv = PlatformDetection.isTV;
          final shiftUp = isKeyboardVisible && isTv;
          final keyboardSpace = shiftUp ? 360.0 : 0.0;
          final effectiveBottomInset = math.max(
            mediaQuery.viewInsets.bottom,
            keyboardSpace,
          );
          final maxDialogHeight = mediaQuery.size.height -
              mediaQuery.padding.vertical -
              effectiveBottomInset -
              24;

          final titleText =
              titleBuilder?.call(dialogContext) ??
              Text(title, style: playerDialogTitleStyle);

          final panelConstraints = sidePanel
              ? BoxConstraints.tightFor(
                  width: math.min(
                    math.max(mediaQuery.size.width * 0.55, 340.0),
                    maxWidth,
                  ),
                  height: maxDialogHeight,
                )
              : BoxConstraints(
                  minWidth: 340,
                  maxWidth: maxWidth,
                  maxHeight: maxDialogHeight,
                );

          final inner = bkPanel
              ? _bkPanel(
                  constraints: panelConstraints,
                  width: bkWidth,
                  title: title,
                  child: builder(dialogContext),
                )
              : playerDialogPanel(
            constraints: panelConstraints,
            fill: fill,
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(24, 0, 24, subtitle != null ? 4 : 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: titleImage == null
                        ? titleText
                        : Image(
                            image: titleImage,
                            height: 44,
                            fit: BoxFit.contain,
                            alignment: Alignment.centerLeft,
                            errorBuilder: (_, _, _) => titleText,
                          ),
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withValues(alpha: 0.54),
                        ),
                      ),
                    ),
                  ),
                Container(height: 1, color: Colors.white.withValues(alpha: 0.08)),
                const SizedBox(height: 8),
                Flexible(child: builder(dialogContext)),
                if (showCancel) ...[
                  const SizedBox(height: 4),
                  Container(height: 1, color: Colors.white.withValues(alpha: 0.08)),
                  const SizedBox(height: 4),
                  _TrackRow(
                    option: TrackOption(label: AppLocalizations.of(dialogContext).cancel),
                    isSelected: false,
                    onTap: () => Navigator.pop(dialogContext),
                    dimmed: true,
                  ),
                ],
              ],
            ),
          );

          return Dialog(
            alignment: sidePanel
                ? Alignment.centerRight
                : shiftUp
                ? const Alignment(0, -0.85)
                : Alignment.center,
            insetAnimationDuration: const Duration(milliseconds: 200),
            insetAnimationCurve: Curves.easeOutCubic,
            insetPadding: sidePanel
                ? const EdgeInsets.all(12)
                : shiftUp
                ? const EdgeInsets.fromLTRB(40, 20, 40, 360)
                : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
            backgroundColor: Colors.transparent,
            child: inner,
          );
        },
      );
    },
  );
}

/// The player's picker, for every track, version and subtitle search list.
Widget _bkPanel({
  required BoxConstraints constraints,
  required double width,
  required String title,
  required Widget child,
}) {
  return Container(
    constraints: constraints.copyWith(minWidth: 320, maxWidth: width),
    padding: const EdgeInsets.fromLTRB(17, 24, 17, 17),
    decoration: TvPlayerChrome.panel(color: TvPlayerChrome.card),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TvPlayerType.dialogTitle,
          ),
        ),
        Flexible(child: child),
      ],
    ),
  );
}

const playerDialogTitleStyle = TextStyle(
  fontSize: 20,
  fontWeight: FontWeight.w600,
  color: Colors.white,
);

/// The panel the player's dialogs sit in, on glass when the theme uses it.
Widget playerDialogPanel({
  required BoxConstraints constraints,
  required EdgeInsets padding,
  required Widget child,
  Color? fill,
}) {
  // A solid fill takes the place of glass too.
  final glass = fill == null && AppColorScheme.isGlass;
  final panel = Container(
    constraints: constraints,
    decoration: glass
        ? null
        : BoxDecoration(
            color: fill ?? AppColorScheme.surface.withValues(alpha: 0.9),
            borderRadius: AppRadius.circular(20),
            border: Border.fromBorderSide(
              ThemeRegistry.active.borders.chipBorder,
            ),
          ),
    padding: padding,
    child: child,
  );
  return glass
      ? GlassSurface(
          cornerRadius: 20,
          reinforced: true,
          fallbackColor: Colors.transparent,
          child: panel,
        )
      : panel;
}

class TrackOption {
  final String label;
  final String? subtitle;
  final int? labelMaxLines;

  /// Lines the detail line may run to before it is cut short. One is right for
  /// a track's own description; a remote subtitle result carries enough - the
  /// format, the rating, the framerate - that one line loses the end of it.
  final int subtitleMaxLines;

  /// Short labels shown as pills under the detail line. What goes here is what
  /// decides the choice rather than describes it, so it survives however narrow
  /// the row gets instead of being the first thing cut off the end.
  final List<String> badges;

  /// Shown in place of the selection mark, for a row that opens something
  /// rather than picks a track.
  final IconData? icon;

  const TrackOption({
    required this.label,
    this.subtitle,
    this.labelMaxLines = 1,
    this.subtitleMaxLines = 1,
    this.badges = const <String>[],
    this.icon,
  });
}

class TrackSelectorDialog {
  TrackSelectorDialog._();

  static Future<int?> show(
    BuildContext context, {
    required String title,
    required List<TrackOption> options,
    int? selectedIndex,
    int? dividerBefore,
    Widget? footer,
    bool useRootNavigator = true,
    Set<LogicalKeyboardKey> closeKeys = const {},
  }) {
    return showStyledPlayerDialog<int>(
      context,
      title: title,
      bkPanel: true,
      useRootNavigator: useRootNavigator,
      closeKeys: closeKeys,
      // The footer rides along as the last row rather than sitting under the
      // list, so a long track list keeps the full height and the footer is
      // something you scroll down to instead of something in the way.
      builder: (dialogCtx) => ListView.builder(
        shrinkWrap: true,
        itemCount: options.length + (footer == null ? 0 : 1),
        itemBuilder: (_, i) => i == options.length
            ? footer!
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (i == dividerBefore)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Divider(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                  _TrackRow(
                    option: options[i],
                    isSelected: selectedIndex == i,
                    autofocus:
                        selectedIndex == i || (selectedIndex == null && i == 0),
                    onTap: () => Navigator.pop(dialogCtx, i),
                  ),
                ],
              ),
      ),
    );
  }
}

class _TrackRow extends StatefulWidget {
  final TrackOption option;
  final bool isSelected;
  final VoidCallback onTap;
  final bool autofocus;
  final bool dimmed;

  const _TrackRow({
    required this.option,
    required this.isSelected,
    required this.onTap,
    this.autofocus = false,
    this.dimmed = false,
  });

  @override
  State<_TrackRow> createState() => _TrackRowState();
}

class _TrackRowState extends State<_TrackRow> {
  final _focusNode = FocusNode();
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() => setState(() => _isFocused = _focusNode.hasFocus));
    if (widget.autofocus) {
      // On TV a navigator observer focuses a new route's first focusable
      // after autofocus resolves, so the selected row takes it back here.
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
  Widget build(BuildContext context) {
    final Color fill;
    final Color content;
    if (_isFocused) {
      fill = TvPlayerChrome.paper;
      content = TvPlayerChrome.ink;
    } else if (widget.isSelected) {
      fill = AppColorScheme.selectedFill;
      content = AppColorScheme.selectedContent;
    } else {
      fill = Colors.transparent;
      content = TvPlayerChrome.paper.withValues(
        alpha: widget.dimmed ? 0.5 : 1,
      );
    }
    final detailColor = content.withValues(alpha: 0.6);
    final icon = widget.option.icon;

    return Focus(
      focusNode: _focusNode,
      autofocus: widget.autofocus,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            (event.logicalKey == LogicalKeyboardKey.select ||
                event.logicalKey == LogicalKeyboardKey.enter)) {
          widget.onTap();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 2),
          constraints: const BoxConstraints(
            minHeight: TvPlayerChrome.rowHeight,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: TvPlayerChrome.rowPadding,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(TvPlayerChrome.rowCorner),
            border: AccentRing.all(
              color: _isFocused ? AppColorScheme.accent : Colors.transparent,
              width: TvPlayerChrome.focusBorder,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Icon(icon, color: content, size: 23),
                const SizedBox(width: 11),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.option.label,
                      style: TvPlayerType.row.copyWith(color: content),
                      maxLines: widget.option.labelMaxLines,
                      overflow: widget.option.labelMaxLines == 1
                          ? TextOverflow.ellipsis
                          : null,
                    ),
                    if (widget.option.subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          widget.option.subtitle!,
                          style: TvPlayerType.rowDetail.copyWith(
                            color: detailColor,
                          ),
                          maxLines: widget.option.subtitleMaxLines,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    if (widget.option.badges.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: widget.option.badges
                              .map((badge) => _OptionBadge(
                                    label: badge,
                                    color: content,
                                  ))
                              .toList(growable: false),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A pill under a track row, in the row's own colour so it reads on the
/// focus, selected and resting fills alike.
class _OptionBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _OptionBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.10),
      borderRadius: AppRadius.circular(11),
      border: Border.all(color: color.withValues(alpha: 0.35)),
    ),
    child: Text(label, style: TvPlayerType.chip.copyWith(color: color)),
  );
}
