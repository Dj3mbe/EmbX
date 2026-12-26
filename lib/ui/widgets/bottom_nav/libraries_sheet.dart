import 'package:flutter/material.dart';
import 'package:embx_design/embx_design.dart';

import '../../../data/models/aggregated_library.dart';
import '../../../l10n/app_localizations.dart';
import '../../../preference/preference_constants.dart';
import '../../navigation/destinations.dart';
import '../../navigation/library_route.dart';
import '../adaptive/sf_symbol.dart';
import 'bottom_nav_controller.dart';
import 'bottom_nav_sheet.dart';
import 'bottom_nav_theme.dart';

/// One row of a [showBottomNavListSheet].
typedef BottomNavListEntry = ({
  IconData icon,
  String label,
  VoidCallback onOpen,
});

/// The Libraries tab. Libraries have no screen of their own, so the tab asks
/// which one to open.
Future<void> showBottomNavLibrariesSheet({
  required BuildContext context,
  required BottomNavController controller,
  required BottomNavTheme theme,
  required BottomNavbarStyle style,
  required double barHeight,
}) {
  return showBottomNavListSheet(
    context: context,
    title: AppLocalizations.of(context).libraries,
    entries: [
      for (final library in controller.navLibraries)
        bottomNavLibraryEntry(context, library),
    ],
    theme: theme,
    style: style,
    barHeight: barHeight,
  );
}

BottomNavListEntry bottomNavLibraryEntry(
  BuildContext context,
  AggregatedLibrary library, {
  bool replace = false,
}) => (
  icon: libraryIcon(library),
  label: library.name,
  onOpen: () => openBottomNavLibrary(context, library, replace: replace),
);

void openBottomNavLibrary(
  BuildContext context,
  AggregatedLibrary library, {
  bool replace = false,
}) => context.navigateTopLevel(
  libraryRoute(
    library.id,
    library.collectionType,
    library.name,
    serverId: library.serverId,
  ),
  replace: replace,
);

/// A sheet that asks which of [entries] to open.
Future<void> showBottomNavListSheet({
  required BuildContext context,
  required String title,
  required List<BottomNavListEntry> entries,
  required BottomNavTheme theme,
  required BottomNavbarStyle style,
  required double barHeight,
}) {
  return showBottomNavSheet(
    context: context,
    theme: theme,
    style: style,
    barHeight: barHeight,
    builder: (sheetContext) => _ListSheet(
      title: title,
      entries: entries,
      theme: theme,
      onOpen: (entry) {
        Navigator.of(sheetContext).pop();
        if (context.mounted) entry.onOpen();
      },
    ),
  );
}

class _ListSheet extends StatelessWidget {
  final String title;
  final List<BottomNavListEntry> entries;
  final BottomNavTheme theme;
  final ValueChanged<BottomNavListEntry> onOpen;

  const _ListSheet({
    required this.title,
    required this.entries,
    required this.theme,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final onBar = theme.onBar;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BottomNavSheetGrabber(color: onBar),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 10),
          child: Text(
            title,
            style: theme.labelStyle.copyWith(
              color: onBar,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            children: [
              for (final entry in entries)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.circular(16),
                  ),
                  leading: Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: theme.accent.withValues(alpha: 0.16),
                      borderRadius: AppRadius.circular(12),
                    ),
                    child: AdaptiveIcon(
                      entry.icon,
                      size: 20,
                      color: theme.activeColor(0),
                    ),
                  ),
                  title: Text(
                    entry.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: onBar,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () => onOpen(entry),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
