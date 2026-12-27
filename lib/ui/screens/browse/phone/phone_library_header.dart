import 'dart:math' as math;

import 'package:embx_design/embx_design.dart';
import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../preference/library_page_layout.dart';
import '../../../navigation/destinations.dart';
import '../../../widgets/bottom_nav/home_top_bar.dart';
import '../../detail/phone/phone_detail_parts.dart';

/// The top of a library on a phone: the crown and the avatar, or Back on a
/// page the bottom bar has no tab for, and the TV's buttons under them. On its
/// side the phone has the height for one line, so the buttons go between.
class PhoneLibraryHeader extends StatelessWidget {
  const PhoneLibraryHeader({
    super.key,
    required this.underTopBar,
    required this.title,
    this.tabs = const [],
    required this.pills,
    this.onSearch,
    this.searchField,
  });

  /// Whether [HomeTopBar] is drawn over this header.
  final bool underTopBar;

  /// Empty where the bottom bar already names the page.
  final String title;

  /// Its own line over [pills].
  final List<Widget> tabs;
  final List<Widget> pills;

  /// Opens and closes the search inside the library, with a button beside the
  /// avatar.
  final VoidCallback? onSearch;

  /// In place of [pills] while the search is open.
  final Widget? searchField;

  static const pillLine = 48.0;

  /// What the crown and the avatar take at the sides of [HomeTopBar].
  static const _crown = 68.0;
  static const _avatar = 62.0;

  /// Its height with one line of [pills].
  static double heightOf(BuildContext context) =>
      MediaQuery.paddingOf(context).top +
      HomeTopBar.height +
      (PhoneDetail.isShort(context) ? 0 : pillLine);

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final side = 16 + math.max<double>(padding.left, padding.right);
    final short = PhoneDetail.isShort(context);
    final pillPadding = EdgeInsets.symmetric(horizontal: side);
    final l10n = AppLocalizations.of(context);
    final onSearch = this.onSearch;
    final searchField = this.searchField;
    return Padding(
      padding: EdgeInsets.only(top: padding.top),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: HomeTopBar.height,
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: underTopBar ? _crown + padding.left : side - 4,
                end: underTopBar
                    ? _avatar + padding.right
                    : onSearch == null
                    ? 0
                    : side,
              ),
              child: Row(
                children: [
                  if (!underTopBar) ...[
                    PhoneRoundButton(
                      icon: Icons.arrow_back,
                      label: l10n.back,
                      onTap: () => context.popOrHome(),
                    ),
                    const SizedBox(width: 12),
                  ],
                  if (short && title.isNotEmpty)
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * 0.25,
                      ),
                      child: _title(),
                    ),
                  Expanded(
                    child: !short
                        ? _title()
                        : searchField == null
                        ? PhonePillRow(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            children: [...tabs, ...pills],
                          )
                        : Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: searchField,
                          ),
                  ),
                  if (onSearch != null && !short) const SizedBox(width: 10),
                  if (onSearch != null)
                    PhoneRoundButton(
                      icon: searchField == null ? Icons.search : Icons.close,
                      label: searchField == null
                          ? l10n.searchThisLibrary
                          : l10n.close,
                      onTap: onSearch,
                    ),
                ],
              ),
            ),
          ),
          if (!short)
            for (final line in [tabs, if (searchField == null) pills])
              if (line.isNotEmpty)
                SizedBox(
                  height: pillLine,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: PhonePillRow(padding: pillPadding, children: line),
                  ),
                ),
          if (!short && searchField != null)
            Container(
              height: pillLine,
              padding: pillPadding,
              alignment: Alignment.center,
              child: searchField,
            ),
        ],
      ),
    );
  }

  Widget _title() => Text(
    title,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: AppColorScheme.onSurface,
      fontSize: 20,
      fontWeight: FontWeight.w700,
    ),
  );
}

/// Recommended and Browse, the pages of a library that has both.
List<Widget> phoneLibraryPagePills(
  AppLocalizations l10n, {
  required LibraryPageView open,
  required ValueChanged<LibraryPageView> onOpen,
}) => [
  for (final view in LibraryPageView.values)
    PhonePill(
      label: switch (view) {
        LibraryPageView.recommended => l10n.libraryRecommended,
        LibraryPageView.browse => l10n.browse,
      },
      selected: view == open,
      onTap: () => onOpen(view),
    ),
];
