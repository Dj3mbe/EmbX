import 'dart:async';

import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../l10n/app_localizations.dart';
import '../../../util/focus/dpad_keys.dart';
import '../../../util/platform_detection.dart';
import '../../../util/tv_ui_scale.dart';
import '../../theme/focus_foreground.dart';
import '../../widgets/alphabet_scrub_rail.dart';
import '../../widgets/pc_pointed.dart';

/// BK's A to Z rail (TvAlphabetRail.kt) at the right edge of a TV library
/// sorted by title: a short line of dots until focus comes in, then All, # and
/// the letters. Focus always comes in on All, Up holds there, and OK shows only
/// that letter's titles.
class LibraryLetterRail extends StatefulWidget {
  const LibraryLetterRail({
    super.key,
    required this.focusNode,
    required this.selected,
    required this.onSelect,
    required this.onExit,
  });

  final FocusNode focusNode;

  /// The letter picked, or empty for All.
  final String selected;
  final ValueChanged<String> onSelect;

  /// Back to the grid.
  final VoidCallback onExit;

  /// The rail's width, which fits in the margin the grid leaves at its right.
  static final width = tvPx(84);

  @override
  State<LibraryLetterRail> createState() => _LibraryLetterRailState();
}

class _LibraryLetterRailState extends State<LibraryLetterRail> {
  static const _entries = ['', ...kAlphabetLetters];
  static final _extent = tvPx(88);

  final _scroll = ScrollController();
  bool _focused = false;

  /// Whether the mouse is over the rail in a window on Windows, which opens
  /// the letters as focus does.
  bool _pointed = false;
  int _index = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onFocusChange(bool focused) => setState(() {
    _focused = focused;
    _index = 0;
  });

  void _moveTo(int index) {
    if (index < 0 || index >= _entries.length) return;
    setState(() => _index = index);
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    unawaited(
      _scroll.animateTo(
        ((index + 0.5) * _extent - position.viewportDimension / 2).clamp(
          0.0,
          position.maxScrollExtent,
        ),
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (isActivateKey(event)) {
      widget.onSelect(_entries[_index]);
      return KeyEventResult.handled;
    }
    final key = event.logicalKey;
    if (!event.isActionable || !key.isDirectional) {
      return KeyEventResult.ignored;
    }
    if (key.isUpKey) {
      _moveTo(_index - 1);
    } else if (key.isDownKey) {
      _moveTo(_index + 1);
    } else if (key.isLeftKey) {
      widget.onExit();
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: widget.focusNode,
    onFocusChange: _onFocusChange,
    onKeyEvent: _onKey,
    child: Semantics(
      label: AppLocalizations.of(context).libraryJumpToLetter,
      child: PlatformDetection.isPc
          ? MouseRegion(
              onEnter: (_) => setState(() => _pointed = true),
              onExit: (_) => setState(() => _pointed = false),
              child: _focused || _pointed ? _letters() : _dots(),
            )
          : _focused
          ? _letters()
          : _dots(),
    ),
  );

  Widget _dots() {
    final picked = _entries.indexOf(widget.selected) ~/ 2;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var dot = 0; dot < _entries.length ~/ 2; dot++)
          SizedBox.square(
            dimension: tvPx(20),
            child: Center(
              child: Container(
                width: tvPx(dot == picked ? 12 : 8),
                height: tvPx(dot == picked ? 12 : 8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(
                    alpha: dot == picked ? 0.9 : 0.35,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _letters() => ListView.builder(
    controller: _scroll,
    padding: EdgeInsets.zero,
    itemExtent: _extent,
    itemCount: _entries.length,
    itemBuilder: (context, index) => Center(
      child: PcPointed.wrap(
        _focused && index == _index,
        (lit) => PlatformDetection.isPc
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => widget.onSelect(_entries[index]),
                child: _letter(context, index, lit),
              )
            : _letter(context, index, lit),
      ),
    ),
  );

  Widget _letter(BuildContext context, int index, bool focused) {
    final entry = _entries[index];
    final selected = entry == widget.selected;
    final fill = focused
        ? AppColorScheme.buttonFocused
        : selected
        ? AppColorScheme.selectedFill
        : Colors.transparent;
    return Container(
      width: LibraryLetterRail.width,
      height: tvPx(entry.isEmpty ? 60 : 84),
      padding: EdgeInsets.symmetric(horizontal: tvPx(8)),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        gradient: selected && !focused ? AppColorScheme.selectedShine : null,
        borderRadius: BorderRadius.circular(entry.isEmpty ? 999 : tvPx(16)),
        border: focused
            ? AccentRing.all(color: AppColorScheme.accent, width: 2.4)
            : null,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          entry.isEmpty ? AppLocalizations.of(context).all : entry,
          style: TextStyle(
            color: focused
                ? readableOnFocusFill(fill)
                : selected
                ? AppColorScheme.selectedContent
                : Colors.white.withValues(alpha: 0.55),
            fontSize: tvPx(entry.isEmpty ? 28 : 36),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
