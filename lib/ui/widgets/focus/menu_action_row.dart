import 'package:flutter/material.dart';

import '../../screens/playback/tv/tv_player_menu.dart';

class MenuActionRow extends StatefulWidget {
  const MenuActionRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.autofocus = false,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool autofocus;
  final Color? color;

  @override
  State<MenuActionRow> createState() => _MenuActionRowState();
}

class _MenuActionRowState extends State<MenuActionRow> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'MenuActionRow');

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    // Focus follows the pointer so the arrow keys carry on from the row
    // under the mouse.
    onEnter: (_) => _focusNode.requestFocus(),
    child: TvMenuRow(
      focusNode: _focusNode,
      autofocus: widget.autofocus,
      icon: widget.icon,
      iconColor: widget.color,
      label: widget.label,
      onSelect: widget.onPressed,
    ),
  );
}
