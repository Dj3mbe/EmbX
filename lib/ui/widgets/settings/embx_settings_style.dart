import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:embx_design/embx_design.dart';

import '../../../util/focus/dpad_keys.dart';
import '../../../util/focus/input_mode_tracker.dart';
import '../../../util/pc_words.dart';
import '../../../util/platform_detection.dart';
import '../overlay_sheet.dart';
import '../pc_pointed.dart';
import 'embx_row_help.dart';
import 'preference_tiles.dart' show withBackClose;
import 'settings_preview_scope.dart';
import '../../screens/playback/tv/tv_player_chrome.dart';

/// BK's Settings look on EmbX's TV canvas: BK's dp sizes times 1.2. A phone
/// draws the same rows at a phone's sizes, for a finger.
///
/// Settings marks its subtree with [EmbxSettingsScope], and the shared rows,
/// group titles and pickers draw BK's way inside it. Everywhere else they
/// keep their own look.
class EmbxSettingsScope extends InheritedWidget {
  const EmbxSettingsScope({super.key, required super.child});

  @override
  bool updateShouldNotify(EmbxSettingsScope oldWidget) => false;
}

/// Whether [context] draws BK's Settings rows.
bool embxSettingsRows(BuildContext context) =>
    (PlatformDetection.isTV || PlatformDetection.useMobileUi) &&
    context.getInheritedWidgetOfExactType<EmbxSettingsScope>() != null;

/// BK's Theatre Glass settings (TheatreGlassTokens.kt), BK dp times 1.2.
abstract final class EmbxSettingsMetrics {
  static const rowHeight = 48.0;
  static const rowMaxWidth = 672.0;
  static const rowRadius = 10.8;
  static const rowPadding = 14.4;
  static const rowGap = 4.8;
  static const groupGap = 12.0;
  static const textSize = 19.2;

  /// BK's deep cinema canvas, under [EmbxSettingsCanvas]'s glow.
  static const background = Color(0xFF060608);

  /// Picker cards and the profile menu.
  static const elevated = Color(0xFF15171C);

  static const text = Color(0xFFF4F4F7);
  static const secondaryText = Color(0xC2F4F4F7);
  static const restingFill = Color(0x09FFFFFF);
  static const glass = Color(0x0BFFFFFF);
  static const hairline = Color(0x11FFFFFF);
  static const specular = Color(0x17FFFFFF);
  static const divider = Color(0x0FFFFFFF);
  static const railSelected = Color(0x1AFFFFFF);

  /// The platter a focused row turns into, and the text on it.
  static const focusedFill = Color(0xFFF4F4F7);
  static const focusedText = Color(0xFF060608);
  static const destructive = Color(0xFFFF453A);
  static const destructiveFocused = Color(0xFFB00020);

  static const switchOn = Color(0xFF30D158);
  static const switchOff = Color(0x29FFFFFF);
  static const switchOffFocused = Color(0x3D060608);
}

/// The same rows on a phone.
abstract final class EmbxPhoneMetrics {
  static const side = 16.0;
  static const rowHeight = 54.0;
  static const rowRadius = 14.0;
  static const rowGap = 6.0;
  static const textSize = 16.0;
  static const captionSize = 13.5;

  /// The widest a page's rows grow on a tablet.
  static const maxWidth = 720.0;
}

/// Whether a focused control draws its highlight. A finger leaves focus behind
/// on what it touched, which is nothing to point out.
bool _lit(bool focused) =>
    focused &&
    !(PlatformDetection.useMobileUi &&
        FocusManager.instance.highlightMode == FocusHighlightMode.touch);

/// The Theatre Glass surface of Settings' picker cards, for the dialogs,
/// cards and player panels outside Settings that match it. Solid rather than
/// blurred, so it costs nothing extra over playing video.
abstract final class EmbxPanel {
  static const radius = 18.0;
  static const border = Color(0x14FFFFFF);

  /// Near black over video: an HDR picture lifts greys, and the Settings
  /// card colour reads pale over one.
  static const playerFill = Color(0xFF060607);

  /// The panels over the player: the delays and the Dolby Vision card, one
  /// width for all, each as tall as what it holds.
  static const playerWidth = 560.0;

  /// The frame every panel over the player is drawn in. Its padding and the
  /// panels' own give each the same space above its title line.
  static Widget playerFrame({required Widget child}) => Container(
    width: playerWidth,
    padding: const EdgeInsets.symmetric(vertical: 16),
    clipBehavior: Clip.antiAlias,
    decoration: TvPlayerChrome.panel(),
    child: Material(type: MaterialType.transparency, child: child),
  );

  static BoxDecoration decoration({
    double radius = radius,
    Color color = EmbxSettingsMetrics.elevated,
  }) => BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: border),
    boxShadow: const [
      BoxShadow(color: Color(0x8C000000), blurRadius: 48, offset: Offset(0, 18)),
    ],
  );
}

/// BK's settings canvas: near-black with a soft glow of the theme accent from
/// above the top centre.
class EmbxSettingsCanvas extends StatelessWidget {
  const EmbxSettingsCanvas({super.key, required this.child, this.accent});

  final Widget child;

  /// The glow's colour, for previewing one that isn't in use yet.
  final Color? accent;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _CanvasPainter(accent ?? AppColorScheme.accent),
    child: RepaintBoundary(child: child),
  );
}

class _CanvasPainter extends CustomPainter {
  _CanvasPainter(this.accent);

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = EmbxSettingsMetrics.background);
    if (size.isEmpty) return;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -1.16),
          radius: size.longestSide * 0.72 / size.shortestSide,
          colors: [
            accent.withValues(alpha: 0.18),
            accent.withValues(alpha: 0.18 * 0.35),
            accent.withValues(alpha: 0),
          ],
          stops: const [0, 0.42, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_CanvasPainter old) => old.accent != accent;
}

/// What the focused settings row says about itself, shown in BK's caption bar
/// along the bottom of the page. A row clears it only while it still owns it,
/// so the next row's caption is never wiped by the last one losing focus.
class EmbxCaptionController extends ValueNotifier<String?> {
  EmbxCaptionController() : super(null);

  Object? _owner;

  void show(Object owner, String? text) {
    _owner = owner;
    value = text;
  }

  void hide(Object owner) {
    if (!identical(_owner, owner)) return;
    _owner = null;
    value = null;
  }

  /// Whether a page's help card stands in for the bar, which then takes no
  /// room.
  final covered = ValueNotifier(false);
  Object? _cover;
  bool _disposed = false;

  void cover(Object page) {
    if (_disposed) return;
    _cover = page;
    covered.value = true;
  }

  void uncover(Object page) {
    if (_disposed || !identical(_cover, page)) return;
    _cover = null;
    covered.value = false;
  }

  @override
  void dispose() {
    _disposed = true;
    covered.dispose();
    super.dispose();
  }
}

class EmbxCaptionScope extends InheritedWidget {
  const EmbxCaptionScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final EmbxCaptionController controller;

  static EmbxCaptionController? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<EmbxCaptionScope>()?.controller;

  @override
  bool updateShouldNotify(EmbxCaptionScope oldWidget) =>
      oldWidget.controller != controller;
}

/// BK's caption bar: a hairline, then two lines describing the focused row.
/// Empty when the row has nothing to say, as the page header already gives
/// the section's line.
class EmbxCaptionBar extends StatelessWidget {
  const EmbxCaptionBar({super.key, required this.controller});

  final EmbxCaptionController controller;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller.covered,
    builder: (context, covered, _) =>
        covered ? const SizedBox.shrink() : _bar(),
  );

  Widget _bar() {
    return Container(
      height: 67,
      padding: const EdgeInsets.fromLTRB(5, 10, 5, 0),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: EmbxSettingsMetrics.divider)),
      ),
      alignment: Alignment.topLeft,
      child: ValueListenableBuilder<String?>(
        valueListenable: controller,
        builder: (context, caption, _) => Text(
          caption ?? '',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 19.2,
            height: 1.25,
            color: EmbxSettingsMetrics.secondaryText,
          ),
        ),
      ),
    );
  }
}

/// BK's green switch, drawn at the end of a switch row.
class EmbxSwitch extends StatelessWidget {
  const EmbxSwitch({super.key, required this.value, required this.focused});

  final bool value;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final track = value
        ? EmbxSettingsMetrics.switchOn
        : focused
        ? EmbxSettingsMetrics.switchOffFocused
        : EmbxSettingsMetrics.switchOff;
    return Container(
      width: 48,
      height: 26.4,
      padding: const EdgeInsets.all(2.4),
      alignment: value ? Alignment.centerRight : Alignment.centerLeft,
      decoration: BoxDecoration(
        color: track,
        borderRadius: BorderRadius.circular(13.2),
      ),
      child: const SizedBox.square(
        dimension: 21.6,
        child: DecoratedBox(
          decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle),
        ),
      ),
    );
  }
}

/// One BK settings row: the name on the left, the value and a chevron on the
/// right. At rest a faint fill with a hairline, focused a white platter with
/// the accent outline.
class EmbxSettingsRow extends StatefulWidget {
  const EmbxSettingsRow({
    super.key,
    required this.title,
    this.value,
    this.valueEmphasis = false,
    this.chevron = false,
    this.onTap,
    this.onKeyEvent,
    this.onFocusChange,
    this.focusNode,
    this.autofocus = false,
    this.enabled = true,
    this.destructive = false,
    this.trailing,
    this.switchValue,
    this.caption,
  });

  final Widget title;
  final String? value;

  /// Draws BK's green switch in this state instead of a value.
  final bool? switchValue;

  /// The caption bar's text while the row has focus. Without one the row
  /// shows the description its preview reporter gives, if any.
  final String? caption;

  /// Drawn after [value], for rows that show options or colours inline.
  /// Given whether the row has focus.
  final Widget Function(bool focused)? trailing;

  /// Draws [value] bolder and brighter, as BK's switches show "On".
  final bool valueEmphasis;
  final bool chevron;
  final VoidCallback? onTap;

  /// Runs before the row's own keys, for rows that step a value with Left and
  /// Right.
  final FocusOnKeyEventCallback? onKeyEvent;
  final ValueChanged<bool>? onFocusChange;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool enabled;
  final bool destructive;

  @override
  State<EmbxSettingsRow> createState() => _EmbxSettingsRowState();
}

class _EmbxSettingsRowState extends State<EmbxSettingsRow> {
  bool _focused = false;
  EmbxCaptionController? _caption;
  EmbxHelpController? _helpCard;
  EmbxHelp? _help;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _helpCard = EmbxHelpHost.maybeOf(context);
    _caption = _helpCard == null ? EmbxCaptionScope.maybeOf(context) : null;
    _help = EmbxRowHelp.maybeOf(context);
  }

  @override
  void didUpdateWidget(EmbxSettingsRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_focused && widget.caption != oldWidget.caption) {
      // Not during build: the caption bar is elsewhere in the tree.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _focused) _reportCaption(true);
      });
    }
  }

  @override
  void dispose() {
    final caption = _caption;
    if (caption != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => caption.hide(this));
    }
    super.dispose();
  }

  void _reportCaption(bool focused) {
    final caption = _caption;
    if (caption == null) return;
    if (!focused) {
      caption.hide(this);
      return;
    }
    final text = widget.caption ?? SettingsPreviewDescription.of(context);
    caption.show(this, text == null ? null : pcWords(text));
  }

  void _reportHelp() {
    final title = widget.title;
    _helpCard?.value = (title is Text ? title.data ?? '' : '', _help);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!widget.enabled) return KeyEventResult.ignored;
    final custom = widget.onKeyEvent?.call(node, event);
    if (custom != null && custom != KeyEventResult.ignored) return custom;
    if (event is KeyDownEvent &&
        event.logicalKey.isSelectKey &&
        widget.onTap != null) {
      widget.onTap!();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => PcPointed.wrap(
    _lit(_focused),
    PlatformDetection.useMobileUi ? _buildPhone : _build,
    enabled: widget.enabled && widget.onTap != null,
    onPointed: (pointed) {
      _reportCaption(pointed);
      if (pointed) _reportHelp();
    },
  );

  Color _foreground(bool lit) => lit
      ? (widget.destructive
            ? EmbxSettingsMetrics.destructiveFocused
            : EmbxSettingsMetrics.focusedText)
      : (widget.destructive
            ? EmbxSettingsMetrics.destructive
            : EmbxSettingsMetrics.text);

  /// The row for a finger. A phone has no caption bar, so what the row says
  /// about itself sits under its name.
  Widget _buildPhone(bool lit) {
    final foreground = _foreground(lit);
    final about = switch (widget.caption ??
        _help?.does ??
        SettingsPreviewDescription.of(context)) {
      final text? when text.isNotEmpty => pcWords(text),
      _ => null,
    };
    final switchValue = widget.switchValue;
    final value = switchValue == null && widget.value != about
        ? widget.value
        : null;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(EmbxPhoneMetrics.rowRadius),
      side: BorderSide(
        color: lit ? AppColorScheme.accent : EmbxSettingsMetrics.hairline,
        width: lit ? 2 : 1,
      ),
    );
    return Opacity(
      opacity: widget.enabled ? 1 : 0.42,
      child: MergeSemantics(
        child: Semantics(
          toggled: switchValue,
          child: Material(
            color: lit
                ? EmbxSettingsMetrics.focusedFill
                : EmbxSettingsMetrics.glass,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              focusNode: widget.focusNode,
              autofocus: widget.autofocus,
              canRequestFocus: widget.enabled,
              onTap: widget.enabled ? widget.onTap : null,
              onFocusChange: (focused) {
                setState(() => _focused = focused);
                widget.onFocusChange?.call(focused);
              },
              child: Container(
                constraints: const BoxConstraints(
                  minHeight: EmbxPhoneMetrics.rowHeight,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DefaultTextStyle(
                            style: TextStyle(
                              fontSize: EmbxPhoneMetrics.textSize,
                              height: 1.3,
                              fontWeight: FontWeight.w500,
                              color: foreground,
                            ),
                            child: widget.title,
                          ),
                          if (about != null)
                            Text(
                              about,
                              style: TextStyle(
                                fontSize: EmbxPhoneMetrics.captionSize,
                                height: 1.35,
                                color: foreground.withValues(alpha: 0.62),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (value != null && value.isNotEmpty) ...[
                      const SizedBox(width: 14),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: math.min(
                            MediaQuery.sizeOf(context).width * 0.38,
                            260,
                          ),
                        ),
                        child: Text(
                          value,
                          maxLines: 2,
                          textAlign: TextAlign.end,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.25,
                            fontWeight: widget.valueEmphasis
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: foreground.withValues(
                              alpha: widget.valueEmphasis ? 0.9 : 0.72,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (widget.trailing case final trailing?) ...[
                      const SizedBox(width: 12),
                      trailing(lit),
                    ],
                    if (switchValue != null) ...[
                      const SizedBox(width: 14),
                      EmbxSwitch(value: switchValue, focused: lit),
                    ],
                    if (widget.chevron) ...[
                      const SizedBox(width: 8),
                      Icon(
                        Icons.chevron_right,
                        size: 20,
                        color: foreground.withValues(alpha: 0.55),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _build(bool lit) {
    final foreground = _foreground(lit);
    final value = widget.switchValue == null ? widget.value : null;
    final switchValue = widget.switchValue;
    final row = Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      canRequestFocus: widget.enabled,
      onKeyEvent: _onKey,
      onFocusChange: (focused) {
        if (focused && !(PlatformDetection.isPc && InputModeTracker.pointerInUse)) {
          Scrollable.ensureVisible(
            context,
            alignment: 0.5,
            duration: const Duration(milliseconds: 120),
          );
        }
        setState(() => _focused = focused);
        _reportCaption(focused);
        if (focused) _reportHelp();
        widget.onFocusChange?.call(focused);
      },
      child: GestureDetector(
        onTap: widget.enabled ? widget.onTap : null,
        child: Container(
          height: EmbxSettingsMetrics.rowHeight,
          padding: const EdgeInsets.symmetric(
            horizontal: EmbxSettingsMetrics.rowPadding,
          ),
          decoration: BoxDecoration(
            color: lit
                ? EmbxSettingsMetrics.focusedFill
                : EmbxSettingsMetrics.restingFill,
            borderRadius: BorderRadius.circular(EmbxSettingsMetrics.rowRadius),
            border: AccentRing.all(
              color: lit
                  ? AppColorScheme.accent
                  : EmbxSettingsMetrics.hairline,
              width: lit ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: DefaultTextStyle(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: EmbxSettingsMetrics.textSize,
                    height: 1.25,
                    color: foreground,
                  ),
                  child: widget.title,
                ),
              ),
              if (value != null && value.isNotEmpty) ...[
                const SizedBox(width: 14),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 260),
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: EmbxSettingsMetrics.textSize,
                      height: 1.25,
                      fontWeight: widget.valueEmphasis
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: foreground.withValues(
                        alpha: widget.valueEmphasis ? 0.9 : 0.68,
                      ),
                    ),
                  ),
                ),
              ],
              if (widget.trailing case final trailing?) ...[
                const SizedBox(width: 12),
                trailing(lit),
              ],
              if (switchValue != null) ...[
                const SizedBox(width: 12),
                EmbxSwitch(value: switchValue, focused: lit),
              ],
              if (widget.chevron) ...[
                const SizedBox(width: 10),
                Icon(
                  Icons.chevron_right,
                  size: 19,
                  color: foreground.withValues(alpha: 0.55),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: EmbxSettingsMetrics.rowMaxWidth,
        ),
        child: Opacity(opacity: widget.enabled ? 1 : 0.42, child: row),
      ),
    );
  }
}

/// The box OK opens on a row whose value Left and Right step, so neither key
/// changes anything while moving around Settings. [builder] draws the value
/// and is run again after each step.
Future<void> showEmbxStepperBox(
  BuildContext context, {
  required String title,
  required ValueChanged<int> onStep,
  required WidgetBuilder builder,
}) => showFocusRestoringDialog<void>(
  context: context,
  useRootNavigator: false,
  builder: (dialogContext) => withBackClose(
    dialogContext,
    EmbxPickerCard(
      title: title,
      subtitle: PlatformDetection.isPc
          ? 'The arrows change it. Esc closes.'
          : PlatformDetection.useMobileUi
          ? 'The arrows change it.'
          : 'Left and Right change it. OK to close.',
      children: [
        StatefulBuilder(
          builder: (boxContext, rebuild) => Focus(
            autofocus: true,
            onKeyEvent: (_, event) {
              if (event is KeyUpEvent) return KeyEventResult.ignored;
              final key = event.logicalKey;
              if (key.isLeftKey || key.isRightKey) {
                rebuild(() => onStep(key.isLeftKey ? -1 : 1));
              } else if (key.isSelectKey) {
                if (event is KeyDownEvent) Navigator.pop(dialogContext);
              } else if (!key.isUpKey && !key.isDownKey) {
                return KeyEventResult.ignored;
              }
              return KeyEventResult.handled;
            },
            child: Container(
              height: EmbxSettingsMetrics.rowHeight,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: EmbxSettingsMetrics.focusedFill,
                borderRadius: BorderRadius.circular(
                  EmbxSettingsMetrics.rowRadius,
                ),
                border: AccentRing.all(color: AppColorScheme.accent, width: 2),
              ),
              child: _stepsByPointer
                  ? _PcStepper(
                      onStep: (direction) => rebuild(() => onStep(direction)),
                      child: builder(boxContext),
                    )
                  : builder(boxContext),
            ),
          ),
        ),
      ],
    ),
  ),
);

/// Whether a stepper box has arrows to press, for a mouse or a finger.
bool get _stepsByPointer =>
    PlatformDetection.isPc || PlatformDetection.useMobileUi;

/// A stepper box's value between two arrows the mouse or a finger can press.
class _PcStepper extends StatelessWidget {
  const _PcStepper({required this.onStep, required this.child});

  final ValueChanged<int> onStep;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _arrow(Icons.chevron_left, 'Less', -1),
      Expanded(child: Center(child: child)),
      _arrow(Icons.chevron_right, 'More', 1),
    ],
  );

  Widget _arrow(IconData icon, String label, int direction) => MouseRegion(
    cursor: SystemMouseCursors.click,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onStep(direction),
      child: Semantics(
        button: true,
        label: label,
        child: SizedBox(
          width: 56,
          height: EmbxSettingsMetrics.rowHeight,
          child: Icon(icon, size: 26, color: EmbxSettingsMetrics.focusedText),
        ),
      ),
    ),
  );
}

/// A stepper box's text value, between its arrows.
class EmbxStepperValue extends StatelessWidget {
  const EmbxStepperValue({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Text(
    _stepsByPointer ? label : '‹   $label   ›',
    style: const TextStyle(
      fontSize: EmbxSettingsMetrics.textSize,
      fontWeight: FontWeight.w600,
      color: EmbxSettingsMetrics.focusedText,
    ),
  );
}

class EmbxSettingsGroupTitle extends StatelessWidget {
  const EmbxSettingsGroupTitle(this.text, {super.key});

  static const _padding = EdgeInsets.fromLTRB(
    12,
    EmbxSettingsMetrics.groupGap + 7,
    0,
    2.4,
  );
  static const _fontSize = 16.8;
  static const _lineHeight = 1.3;

  /// The room a title takes above its rows.
  static const height =
      EmbxSettingsMetrics.groupGap + 7 + _fontSize * _lineHeight + 2.4;

  final String text;

  static const _phonePadding = EdgeInsets.fromLTRB(
    EmbxPhoneMetrics.side + 4,
    20,
    EmbxPhoneMetrics.side,
    7,
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: PlatformDetection.useMobileUi ? _phonePadding : _padding,
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: PlatformDetection.useMobileUi ? 12.5 : _fontSize,
        height: _lineHeight,
        letterSpacing: 1.2,
        fontWeight: FontWeight.w600,
        color: EmbxSettingsMetrics.secondaryText,
      ),
    ),
  );
}

/// The rows of one group, BK's gap apart.
class EmbxSettingsGroupRows extends StatelessWidget {
  const EmbxSettingsGroupRows({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final phone = PlatformDetection.useMobileUi;
    final rows = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0)
            SizedBox(
              height: phone
                  ? EmbxPhoneMetrics.rowGap
                  : EmbxSettingsMetrics.rowGap,
            ),
          children[i],
        ],
      ],
    );
    if (!phone) return rows;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: EmbxPhoneMetrics.side),
      child: rows,
    );
  }
}

/// The arrow that leaves a Settings page by mouse. The keyboard has Esc, so it
/// takes no focus.
class EmbxPcBack extends StatelessWidget {
  const EmbxPcBack({super.key, required this.onPressed, this.rest});

  final VoidCallback onPressed;

  /// Its fill while the mouse is elsewhere.
  final Color? rest;

  static const _size = 38.0;

  @override
  Widget build(BuildContext context) => ExcludeFocus(
    child: PcPointed.wrap(
      false,
      (lit) => Semantics(
        button: true,
        label: 'Back',
        child: GestureDetector(
          onTap: onPressed,
          child: Container(
            width: _size,
            height: _size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: lit
                  ? EmbxSettingsMetrics.focusedFill
                  : rest ?? EmbxSettingsMetrics.railSelected,
              border: AccentRing.all(
                color: lit
                    ? AppColorScheme.accent
                    : EmbxSettingsMetrics.specular,
                width: lit ? 2 : 1,
              ),
            ),
            child: Icon(
              Icons.arrow_back_rounded,
              size: 21,
              color: lit
                  ? EmbxSettingsMetrics.focusedText
                  : EmbxSettingsMetrics.text,
            ),
          ),
        ),
      ),
    ),
  );
}

/// BK's page header: the section glyph on a glass tile, the title, and a
/// line saying what the page holds.
class EmbxSettingsPaneHeader extends StatelessWidget {
  const EmbxSettingsPaneHeader({
    super.key,
    this.icon,
    required this.title,
    this.blurb,
    this.actions,
    this.onBack,
  });

  final IconData? icon;
  final Widget title;
  final String? blurb;
  final List<Widget>? actions;

  /// Shows an arrow in front, for a window that has no remote to go back with.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    final blurb = this.blurb;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14.4),
      child: Row(
        children: [
          if (onBack case final back?) ...[
            EmbxPcBack(onPressed: back),
            const SizedBox(width: 14),
          ],
          if (icon != null) ...[
            Container(
              width: 40.8,
              height: 40.8,
              decoration: BoxDecoration(
                color: EmbxSettingsMetrics.glass,
                borderRadius: BorderRadius.circular(10.8),
                border: Border.all(color: EmbxSettingsMetrics.specular),
              ),
              child: Icon(icon, size: 21.6, color: AppColorScheme.accent),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                DefaultTextStyle(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 24,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: EmbxSettingsMetrics.text,
                  ),
                  child: title,
                ),
                if (blurb != null && blurb.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    blurb,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16.8,
                      height: 1.3,
                      color: EmbxSettingsMetrics.secondaryText,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ...?actions,
        ],
      ),
    );
  }
}

/// The glyph and line a section's first page shows in its header.
class EmbxPaneInfo extends InheritedWidget {
  const EmbxPaneInfo({
    super.key,
    required this.icon,
    required this.blurb,
    required super.child,
  });

  final IconData icon;
  final String blurb;

  static EmbxPaneInfo? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<EmbxPaneInfo>();

  @override
  bool updateShouldNotify(EmbxPaneInfo oldWidget) => false;
}

/// BK's picker card: the title over "Choose an option", a hairline, then the
/// options.
class EmbxPickerCard extends StatelessWidget {
  const EmbxPickerCard({
    super.key,
    required this.title,
    required this.children,
    this.subtitle = 'Choose an option',
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  Widget _heading() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: TextStyle(
          fontSize: PlatformDetection.useMobileUi ? 20 : 25,
          height: 1.2,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        subtitle,
        style: TextStyle(
          fontSize: PlatformDetection.useMobileUi ? 14 : 17,
          color: Colors.white.withValues(alpha: 0.6),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => PlatformDetection.useMobileUi
      ? SafeArea(
          minimum: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: _card(context),
        )
      : _card(context);

  Widget _card(BuildContext context) {
    return Center(
      child: Material(
        color: EmbxSettingsMetrics.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 456, maxHeight: 552),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 19, 17, 14),
                child: PlatformDetection.isPc
                    ? Row(
                        children: [
                          EmbxPcBack(
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                          const SizedBox(width: 14),
                          Expanded(child: _heading()),
                        ],
                      )
                    : _heading(),
              ),
              Container(height: 1, color: Colors.white.withValues(alpha: 0.08)),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  children: [
                    for (var i = 0; i < children.length; i++) ...[
                      if (i > 0)
                        const SizedBox(height: EmbxSettingsMetrics.rowGap),
                      children[i],
                    ],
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

/// One option in [EmbxPickerCard]. The current option keeps the theme's
/// selected fill at rest.
class EmbxPickerOption extends StatefulWidget {
  const EmbxPickerOption({
    super.key,
    required this.label,
    this.subtitle,
    this.leading,
    required this.selected,
    required this.onTap,
    this.autofocus = false,
  });

  final String label;
  final String? subtitle;

  /// Drawn in front of [label]: a color, an app's icon.
  final Widget? leading;
  final bool selected;
  final VoidCallback onTap;
  final bool autofocus;

  @override
  State<EmbxPickerOption> createState() => _EmbxPickerOptionState();
}

class _EmbxPickerOptionState extends State<EmbxPickerOption> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_lit(_focused), _build);

  Widget _build(bool lit) {
    final foreground = lit ? EmbxSettingsMetrics.focusedText : Colors.white;
    final subtitle = switch (widget.subtitle) {
      final text? => pcWords(text),
      null => null,
    };
    return Focus(
      autofocus: widget.autofocus,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent && event.logicalKey.isSelectKey) {
          widget.onTap();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: EmbxSettingsMetrics.rowHeight,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: lit
                ? EmbxSettingsMetrics.focusedFill
                : widget.selected
                ? AppColorScheme.selectedFill
                : EmbxSettingsMetrics.restingFill,
            gradient: widget.selected && !lit
                ? AppColorScheme.selectedShine
                : null,
            borderRadius: BorderRadius.circular(EmbxSettingsMetrics.rowRadius),
            border: AccentRing.all(
              color: lit ? AppColorScheme.accent : Colors.transparent,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              if (widget.leading case final leading?) ...[
                leading,
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.label,
                      style: TextStyle(
                        fontSize: PlatformDetection.useMobileUi
                            ? EmbxPhoneMetrics.textSize
                            : EmbxSettingsMetrics.textSize,
                        fontWeight: widget.selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: foreground,
                      ),
                    ),
                    if (subtitle != null && subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: PlatformDetection.useMobileUi
                              ? EmbxPhoneMetrics.captionSize
                              : 17,
                          color: foreground.withValues(alpha: 0.72),
                        ),
                      ),
                  ],
                ),
              ),
              if (widget.selected)
                Icon(Icons.check, size: 20, color: foreground),
            ],
          ),
        ),
      ),
    );
  }
}

/// BK's editor card: a faint fill with a hairline, holding a header or a row.
class EmbxCard extends StatelessWidget {
  const EmbxCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: EmbxSettingsMetrics.restingFill,
      borderRadius: BorderRadius.circular(EmbxSettingsMetrics.rowRadius),
      border: Border.all(color: EmbxSettingsMetrics.hairline),
    ),
    child: child,
  );
}

/// BK's small editor button: a labelled one (Edit, Done) or a square icon one
/// (move, show or hide). Focused it turns into the white platter with the
/// accent outline and grows a little.
class EmbxControlButton extends StatefulWidget {
  const EmbxControlButton({
    super.key,
    this.label,
    this.icon,
    this.tooltip,
    required this.onPressed,
    this.focusNode,
    this.autofocus = false,
  }) : assert(label != null || icon != null);

  final String? label;
  final IconData? icon;

  /// What a square button does, for screen readers.
  final String? tooltip;

  /// Null shows the button disabled; it then takes no focus.
  final VoidCallback? onPressed;
  final FocusNode? focusNode;
  final bool autofocus;

  static const size = 46.0;

  @override
  State<EmbxControlButton> createState() => _EmbxControlButtonState();
}

class _EmbxControlButtonState extends State<EmbxControlButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_lit(_focused), _build);

  Widget _build(bool lit) {
    final enabled = widget.onPressed != null;
    final foreground = !enabled
        ? Colors.white.withValues(alpha: 0.28)
        : lit
        ? EmbxSettingsMetrics.focusedText
        : Colors.white;
    final compact = widget.label == null;
    final label = widget.label;
    final icon = widget.icon;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.tooltip ?? label,
      child: Focus(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        canRequestFocus: enabled,
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent &&
              event.logicalKey.isSelectKey &&
              enabled) {
            widget.onPressed!();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        onFocusChange: (focused) => setState(() => _focused = focused),
        child: GestureDetector(
          onTap: widget.onPressed,
          child: AnimatedScale(
            scale: lit ? 1.04 : 1,
            duration: const Duration(milliseconds: 90),
            child: Container(
              height: EmbxControlButton.size,
              width: compact ? EmbxControlButton.size : null,
              constraints: compact
                  ? null
                  : const BoxConstraints(minWidth: 82),
              padding: compact
                  ? null
                  : const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: !enabled
                    ? Colors.white.withValues(alpha: 0.04)
                    : lit
                    ? EmbxSettingsMetrics.focusedFill
                    : Colors.white.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(7),
                border: AccentRing.all(
                  color: lit
                      ? AppColorScheme.accent
                      : Colors.white.withValues(alpha: 0.10),
                  width: lit ? 2 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) Icon(icon, size: 22, color: foreground),
                  if (icon != null && label != null) const SizedBox(width: 6),
                  if (label != null)
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 17,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        color: foreground,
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

/// One page in the left column of BK's editors. The open page is lighter and
/// carries a check.
class EmbxPageButton extends StatefulWidget {
  const EmbxPageButton({
    super.key,
    required this.label,
    required this.active,
    required this.onPressed,
    this.focusNode,
    this.autofocus = false,
  });

  final String label;
  final bool active;
  final VoidCallback onPressed;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  State<EmbxPageButton> createState() => _EmbxPageButtonState();
}

class _EmbxPageButtonState extends State<EmbxPageButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_lit(_focused), _build);

  Widget _build(bool lit) {
    final foreground = lit ? EmbxSettingsMetrics.focusedText : Colors.white;
    return Semantics(
      button: true,
      selected: widget.active,
      child: Focus(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent && event.logicalKey.isSelectKey) {
            widget.onPressed();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        onFocusChange: (focused) => setState(() => _focused = focused),
        child: GestureDetector(
          onTap: widget.onPressed,
          child: AnimatedScale(
            scale: lit ? 1.02 : 1,
            duration: const Duration(milliseconds: 90),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              decoration: BoxDecoration(
                color: lit
                    ? EmbxSettingsMetrics.focusedFill
                    : Colors.white.withValues(alpha: widget.active ? 0.18 : 0.05),
                borderRadius: BorderRadius.circular(10),
                border: AccentRing.all(
                  color: lit ? AppColorScheme.accent : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 19,
                        height: 1.2,
                        fontWeight: widget.active
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: foreground,
                      ),
                    ),
                  ),
                  if (widget.active) Icon(Icons.check, size: 22, color: foreground),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A BK switch row for a value that isn't a stored preference: OK flips it.
class EmbxSwitchRow extends StatelessWidget {
  const EmbxSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.focusNode,
    this.autofocus = false,
    this.caption,
  });

  final String title;
  final bool value;
  final String? caption;

  /// Null shows the row disabled.
  final ValueChanged<bool>? onChanged;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return EmbxSettingsRow(
      focusNode: focusNode,
      autofocus: autofocus,
      enabled: onChanged != null,
      title: Text(title),
      switchValue: value,
      caption: caption,
      onTap: onChanged == null ? null : () => onChanged(!value),
    );
  }
}

/// BK's colour row: a line of dots. OK opens a box where Left and Right move
/// through them, each pick applying at once.
class EmbxSwatchRow extends StatelessWidget {
  const EmbxSwatchRow({
    super.key,
    required this.title,
    required this.colors,
    required this.selected,
    required this.onSelect,
  });

  final String title;
  final List<Color> colors;
  final Color selected;
  final ValueChanged<Color> onSelect;

  int get _index => colors.indexWhere(
    (color) => color.toARGB32() & 0xFFFFFF == selected.toARGB32() & 0xFFFFFF,
  );

  /// The box on a phone: every colour, large enough to tap.
  Future<void> _openPhoneBox(BuildContext context) {
    var index = _index;
    return showFocusRestoringDialog<void>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => EmbxPickerCard(
        title: title,
        subtitle: 'Choose a color',
        children: [
          StatefulBuilder(
            builder: (_, rebuild) => Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < colors.length; i++)
                  Semantics(
                    button: true,
                    selected: i == index,
                    label: 'Color ${i + 1} of ${colors.length}',
                    child: InkResponse(
                      radius: 28,
                      onTap: () {
                        rebuild(() => index = i);
                        onSelect(colors[i]);
                      },
                      child: Container(
                        width: 48,
                        height: 48,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            width: 2,
                            color: i == index
                                ? Colors.white
                                : Colors.transparent,
                          ),
                        ),
                        child: _dot(colors[i]),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dot(Color color) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color.withValues(alpha: 1),
      border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
    ),
  );

  Future<void> _openBox(BuildContext context) {
    if (PlatformDetection.useMobileUi) return _openPhoneBox(context);
    var index = _index;
    return showEmbxStepperBox(
      context,
      title: title,
      onStep: (direction) {
        final next = (index + direction).clamp(0, colors.length - 1);
        if (next == index) return;
        index = next;
        onSelect(colors[next]);
      },
      builder: (_) => _dots(index, focused: true),
    );
  }

  @override
  Widget build(BuildContext context) => EmbxSettingsRow(
    title: Text(title),
    onTap: colors.isEmpty ? null : () => _openBox(context),
    chevron: PlatformDetection.useMobileUi,
    trailing: (focused) => PlatformDetection.useMobileUi
        ? SizedBox.square(dimension: 24, child: _dot(selected))
        : _dots(_index, focused: focused),
  );

  Widget _dots(int current, {required bool focused}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < colors.length; i++)
        Container(
          width: i == current ? 24 : 19,
          height: i == current ? 24 : 19,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: EdgeInsets.all(i == current ? 2 : 0),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              width: i == current ? 2 : 1,
              color: i == current
                  ? (focused ? EmbxSettingsMetrics.focusedText : Colors.white)
                  : (focused
                        ? EmbxSettingsMetrics.focusedText.withValues(alpha: 0.25)
                        : Colors.white.withValues(alpha: 0.25)),
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors[i].withValues(alpha: 1),
            ),
          ),
        ),
    ],
  );
}
