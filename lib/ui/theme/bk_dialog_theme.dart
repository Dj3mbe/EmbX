import 'package:flutter/material.dart';

import '../screens/playback/tv/tv_player_chrome.dart';

/// BK's one dialog surface (Silo's TvDialog): an opaque card with a hairline
/// over a deep scrim, buttons as quiet capsules that fill Paper with Ink text
/// when focused. Sizes are BK's dp times 1.2.
abstract final class BkDialogTheme {
  static final scrim = Colors.black.withValues(alpha: 0.78);

  static const _corner = 26.4;

  static const _title = TextStyle(
    fontSize: 28.8,
    height: 30 / 24,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.43,
    color: TvPlayerChrome.paper,
  );

  static final _body = TextStyle(
    fontSize: 18,
    height: 22 / 15,
    color: TvPlayerChrome.graphite,
  );

  static const _button = TextStyle(
    fontSize: 18,
    height: 19 / 15,
    fontWeight: FontWeight.w600,
  );

  static final _capsule = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(0, 52.8)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 31.2),
    ),
    shape: const WidgetStatePropertyAll(StadiumBorder()),
    textStyle: const WidgetStatePropertyAll(_button),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? TvPlayerChrome.paper
          : Colors.white.withValues(alpha: 0.08),
    ),
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? TvPlayerChrome.ink
          : TvPlayerChrome.paper,
    ),
  );

  /// The card alone, the app theme's default for any dialog.
  static final card = DialogThemeData(
    backgroundColor: TvPlayerChrome.card,
    surfaceTintColor: Colors.transparent,
    elevation: 30,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(_corner),
      side: BorderSide(color: TvPlayerChrome.panelStroke),
    ),
    titleTextStyle: _title,
    contentTextStyle: _body,
    actionsPadding: const EdgeInsets.fromLTRB(38.4, 0, 38.4, 33.6),
  );

  /// [base] with BK's dialog card and buttons. Text and filled buttons both
  /// take the capsule, since dialogs use either.
  static ThemeData of(ThemeData base) => base.copyWith(
    dialogTheme: card,
    textButtonTheme: TextButtonThemeData(style: _capsule),
    filledButtonTheme: FilledButtonThemeData(style: _capsule),
  );
}
