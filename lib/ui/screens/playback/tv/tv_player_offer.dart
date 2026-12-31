import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../util/focus/dpad_keys.dart';
import '../../../widgets/pc_pointed.dart';
import 'tv_player_chrome.dart';

/// Something the player offers while it plays, such as the HD copy of a 4K
/// title that keeps buffering. One with an [onKeep] waits for an answer; the
/// others go away on their own.
typedef TvPlayerOfferData = ({
  String title,
  String message,
  String keepLabel,
  String acceptLabel,
  VoidCallback onAccept,
  VoidCallback? onKeep,
});

/// BK's card for a player offer, drawn over the picture at the lower right.
/// It is part of the player, not a dialog: a dialog route takes the remote
/// from the player, and composing one over 4K video is heavy on a weak box.
/// OK on a button picks it, Left and Right move between them; Back reaches
/// the player, which closes the card.
class TvPlayerOffer extends StatelessWidget {
  const TvPlayerOffer({
    super.key,
    required this.offer,
    required this.acceptFocus,
    required this.keepFocus,
    required this.onAccept,
    required this.onKeep,
    required this.bottomInset,
  });

  final TvPlayerOfferData offer;
  final FocusNode acceptFocus;
  final FocusNode keepFocus;
  final VoidCallback onAccept;
  final VoidCallback onKeep;
  final double bottomInset;

  @override
  Widget build(BuildContext context) => Positioned(
    right: TvPlayerChrome.sideInset,
    bottom: bottomInset,
    child: Container(
      width: 470,
      padding: const EdgeInsets.fromLTRB(29, 26, 29, 24),
      decoration: TvPlayerChrome.panel(color: TvPlayerChrome.card),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(offer.title, style: TvPlayerType.dialogTitle),
          const SizedBox(height: 8),
          Text(
            offer.message,
            style: TvPlayerType.row.copyWith(color: TvPlayerChrome.graphite),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              _OfferButton(
                label: offer.acceptLabel,
                focusNode: acceptFocus,
                onPressed: onAccept,
                right: keepFocus,
              ),
              const SizedBox(width: 12),
              _OfferButton(
                label: offer.keepLabel,
                focusNode: keepFocus,
                onPressed: onKeep,
                left: acceptFocus,
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// A capsule that fills Paper with Ink text while focused, as BK's dialog
/// buttons do.
class _OfferButton extends StatefulWidget {
  const _OfferButton({
    required this.label,
    required this.focusNode,
    required this.onPressed,
    this.left,
    this.right,
  });

  final String label;
  final FocusNode focusNode;
  final VoidCallback onPressed;
  final FocusNode? left;
  final FocusNode? right;

  @override
  State<_OfferButton> createState() => _OfferButtonState();
}

class _OfferButtonState extends State<_OfferButton> {
  bool _focused = false;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    final arrow =
        key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown;
    // Anything else, Back and Play/Pause included, reaches the player.
    if (!arrow && !key.isSelectKey) return KeyEventResult.ignored;
    if (event is KeyDownEvent) {
      if (key.isSelectKey) {
        widget.onPressed();
      } else if (key == LogicalKeyboardKey.arrowLeft) {
        widget.left?.requestFocus();
      } else if (key == LogicalKeyboardKey.arrowRight) {
        widget.right?.requestFocus();
      }
    }
    // Up and Down stay here: under the card they would open Info or the
    // controls.
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => PcPointed.wrap(_focused, _build);

  Widget _build(bool lit) => Focus(
    focusNode: widget.focusNode,
    onFocusChange: (focused) => setState(() => _focused = focused),
    onKeyEvent: _onKey,
    child: GestureDetector(
      onTap: widget.onPressed,
      child: Container(
        height: 53,
        padding: const EdgeInsets.symmetric(horizontal: 31),
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          shape: const StadiumBorder(),
          color: lit
              ? TvPlayerChrome.paper
              : Colors.white.withValues(alpha: 0.08),
        ),
        child: Text(
          widget.label,
          style: TvPlayerType.buttonLabel.copyWith(
            color: lit ? TvPlayerChrome.ink : TvPlayerChrome.paper,
          ),
        ),
      ),
    ),
  );
}
