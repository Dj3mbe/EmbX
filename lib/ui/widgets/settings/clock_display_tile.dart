import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../preference/preference_constants.dart';
import '../../../preference/user_preferences.dart';
import 'preference_tiles.dart';

/// Whether the menus show a clock. A saved [ClockBehavior.inMenus] reads as
/// On, which is all it ever did.
class ClockDisplayTile extends StatelessWidget {
  const ClockDisplayTile({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EnumPreferenceTile<ClockBehavior>(
      preference: UserPreferences.clockBehavior,
      title: l10n.clockDisplay,
      icon: Icons.access_time,
      values: const [ClockBehavior.always, ClockBehavior.never],
      labelOf: (value) => value == ClockBehavior.never
          ? l10n.impellerOff
          : l10n.impellerOn,
    );
  }
}
