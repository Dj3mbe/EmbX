import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';

/// What the last card of a row shows, as BK's Explore all: an arrow in a
/// circle over [label].
class ExploreAllArt extends StatelessWidget {
  const ExploreAllArt({
    super.key,
    required this.label,
    required this.isFocused,
    this.icon = Icons.arrow_forward,
  });

  final String label;
  final bool isFocused;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final onSurface = AppColorScheme.onSurface;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: onSurface.withValues(alpha: isFocused ? 0.24 : 0.14),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: onSurface, size: 24),
        ),
        const SizedBox(height: 10),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: onSurface.withValues(alpha: isFocused ? 1 : 0.85),
            fontSize: 15.5,
            height: 18.5 / 15.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
