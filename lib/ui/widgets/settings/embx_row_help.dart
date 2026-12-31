import 'package:flutter/material.dart';
import 'package:embx_design/embx_design.dart';

import '../../../util/pc_words.dart';
import 'embx_settings_style.dart';

/// What the help card says about one setting. The card's name is the row's
/// own title.
class EmbxHelp {
  const EmbxHelp({
    required this.does,
    required this.when,
    required this.fallback,
  });

  final String does;
  final String when;

  /// The setting's default, as the card words it.
  final String fallback;
}

/// Gives the settings row under it a help card. Keyed by its help, so a row
/// keeps its focus when rows above it come and go. Rows that share one help
/// need keys of their own.
class EmbxRowHelp extends InheritedWidget {
  EmbxRowHelp(this.help, {Key? key, required super.child})
    : super(key: key ?? ObjectKey(help));

  final EmbxHelp help;

  static EmbxHelp? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<EmbxRowHelp>()?.help;

  @override
  bool updateShouldNotify(EmbxRowHelp oldWidget) => oldWidget.help != help;
}

/// The row the card describes, by its name and help. Kept while focus is away
/// in the rail or a picker, so the card never empties.
class EmbxHelpController extends ValueNotifier<(String, EmbxHelp?)> {
  EmbxHelpController() : super(('', null));
}

/// A settings page with a help card. The page shows [EmbxHelpCard] beside its
/// rows, and the card takes the place of the caption bar.
class EmbxHelpHost extends StatefulWidget {
  const EmbxHelpHost({super.key, required this.child});

  final Widget child;

  static EmbxHelpController? maybeOf(BuildContext context) => context
      .getInheritedWidgetOfExactType<_EmbxHelpScope>()
      ?.controller;

  @override
  State<EmbxHelpHost> createState() => _EmbxHelpHostState();
}

class _EmbxHelpHostState extends State<EmbxHelpHost> {
  final _controller = EmbxHelpController();
  EmbxCaptionController? _caption;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_caption != null) return;
    final caption = _caption = EmbxCaptionScope.maybeOf(context);
    if (caption == null) return;
    // Not during build: the caption bar is elsewhere in the tree.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) caption.cover(this);
    });
    // The bar comes back as the page starts to leave, not once it's gone.
    ModalRoute.of(context)?.popped.then((_) => caption.uncover(this));
  }

  @override
  void dispose() {
    final caption = _caption;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => caption?.uncover(this),
    );
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _EmbxHelpScope(controller: _controller, child: widget.child);
}

class _EmbxHelpScope extends InheritedWidget {
  const _EmbxHelpScope({required this.controller, required super.child});

  final EmbxHelpController controller;

  @override
  bool updateShouldNotify(_EmbxHelpScope oldWidget) => false;
}

/// The focused row's help, the height of the page's rows. [belowTitle] starts
/// it level with the first row on a page whose rows open with a group title.
class EmbxHelpCard extends StatelessWidget {
  const EmbxHelpCard({super.key, this.belowTitle = false});

  final bool belowTitle;

  @override
  Widget build(BuildContext context) {
    final controller = EmbxHelpHost.maybeOf(context);
    return Container(
      width: 270,
      height: double.infinity,
      margin: EdgeInsets.only(
        top: belowTitle ? EmbxSettingsGroupTitle.height : 0,
      ),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: EmbxSettingsMetrics.glass,
        borderRadius: BorderRadius.circular(EmbxSettingsMetrics.rowRadius),
        border: Border.all(color: EmbxSettingsMetrics.hairline),
      ),
      child: controller == null
          ? null
          : ValueListenableBuilder(
              valueListenable: controller,
              builder: (context, row, _) => switch (row) {
                (final name, final help?) => _EmbxHelpText(name, help),
                _ => const SizedBox.shrink(),
              },
            ),
    );
  }
}

class _EmbxHelpText extends StatelessWidget {
  const _EmbxHelpText(this.name, this.help);

  final String name;
  final EmbxHelp help;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: TextStyle(
            fontSize: EmbxSettingsMetrics.textSize,
            height: 1.25,
            fontWeight: FontWeight.w600,
            color: AppColorScheme.onSurface,
          ),
        ),
        for (final (label, text) in [
          ('What it does', pcWords(help.does)),
          ('When to use it', pcWords(help.when)),
          ('Default', pcWords(help.fallback)),
        ]) ...[
          const SizedBox(height: 12),
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 13.2,
              height: 1.3,
              letterSpacing: 1,
              fontWeight: FontWeight.w600,
              color: EmbxSettingsMetrics.secondaryText,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            text,
            style: const TextStyle(
              fontSize: 16.8,
              height: 1.3,
              color: EmbxSettingsMetrics.text,
            ),
          ),
        ],
      ],
    );
  }
}
