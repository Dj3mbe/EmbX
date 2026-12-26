# Moonfin name audit (Dec 24, lab aef90a3)

Search only. No app code changed, no build.
"Proven" = read in code. "Guess" = not checked on a TV.

## A. What people can see, and the plan

1. Translations. English already says EmbX, but 67 other languages still say
   Moonfin: 295 lines under 61 keys (Exit Moonfin?, Support Moonfin, Moonfin
   Recommends, Moonfin Logo, Downloads/Moonfin...). A TV set to French, German,
   Korean etc. shows them. PROVEN (app follows the TV's language, lib/app.dart:313).
   Plan: rename to EmbX in every app_*.arb and the generated app_localizations_*.dart.
   Keys stay. Fix grammar endings where a language joins them to the name
   (Korean particles, Finnish/Czech/Hungarian endings).
2. Theme name "Moonfin" (packages/design/builtin_themes/moonfin.theme.json
   displayName, + builtin_themes.g.dart). Shows in the media-bar layout subtitle
   (media_bar_settings_screen.dart:353). PROVEN. Plan: displayName EmbX, id
   "moonfin" stays (saved setting).
3. Colour "Moonfin Cyan" in the overlay colour picker (overlay_color_palette.dart:105).
   PROVEN. Plan: label "Cyan" (or "EmbX Cyan"); saved key moonfinCyan stays.
4. Diagnostic report first line "Moonfin diagnostic report" (log_service.dart:280).
   Lab only on screen, but also uploaded to the server. Plan: "EmbX diagnostic report".
5. "This Emby server needs the Moonfin plugin..." (log_service.dart:333), Lab diagnostics.
   Plan: "This Emby server doesn't take reports." (the plugin really is Moonfin's;
   calling it an EmbX plugin would be false).
6. Error "This server has no Moonfin plugin" (kids_ask.dart:94). Guess: never
   reached (kids feature needs the plugin). Plan: "This server can't do this."
7. Cast / DLNA / AirPlay: device profile names "Moonfin Chromecast/DLNA/AirPlay"
   (receiver_device_profiles.dart) and "Moonfin" fallback titles
   (MainActivity.kt:1177,1381,1429, DlnaController.kt:206). Casting is removed from
   the app, so guess: never seen. Plan: rename to EmbX (strings only).
8. Phone/remote "now playing" fallback title 'Moonfin'
   (remote_media_notification_service.dart:564). Plan: EmbX.
9. Downloads folder "Moonfin" (MediaStoreHelper.kt:16) and its text. Downloads are
   off (supportsOfflineDownloads = false), so no one has that folder. Plan: EmbX.
10. moonfin:// links (AndroidManifest.xml:53,62; MainActivity.kt:348). Not shown on
   screen. Plan: add embx://, make new links embx://, keep moonfin:// working silently
   so links already on the TV's home screen still open.
11. Log tags "[Moonfin]" (8 debugPrints, tmdb_repository, home_screen,
   change_artwork_dialog). Show in the diagnostic report. Plan: [EmbX].
12. User agents 'Moonfin/<version>' (server_user_agent.dart:16) and
   'MoonfinUpdateChecker/1.0' (app_update_service.dart:208). Only in server logs
   (owner is the admin). Plan: EmbX.

Web, Apple, Linux only (never on Android TV): sample server "Moonfin Sample Library",
web branding name, MPRIS name, tvOS top shelf links, web HLS bridge. Leave; they go
when those platforms' code is removed.

## B. Keep (renaming would reset settings or break features)
- Server plugin paths /Moonfin/... (~70), websocket "MoonfinEvent", MoonfinInputId,
  header x-moonfin-image-priority: the server plugin answers to these names.
- Saved keys: theme id "moonfin", colour key moonfinCyan, MoonfinStudioLogoUrl,
  MoonfinMediaSegments, SharedPreferences files moonfin_cast, moonfin_tv_channels,
  moonfin_process_exits, moonfin_art_hosts/tokens, offline DB path Moonfin/DB,
  notification channel ids moonfin_* (new ids would leave old channels behind in
  Android settings).
- App-private folders .../Moonfin/images, themes, messages (no one can see them;
  renaming would throw away the image cache).
- LICENSE, copyright notices, README "modified version of Moonfin" paragraph
  (GPL-3.0 asks a modified work to say so).

## C. On-screen legal credit
None names Moonfin. Settings > Support & About > Licenses says "EmbX is free software
(GPL v3)... Source and license: github.com/Dj3mbe/EmbX". Nothing to remove.

## D. GitHub
- README: only the licence credit (keep). Release names and notes: none of the 13
  releases mention Moonfin. embx-config branch: clean.
- Repo page says "forked from Moonfin-Client/Moonfin-Core" (GitHub fork link).
  Only GitHub Support can detach a fork. Owner's call.
- build.yml: Moonfin_*.ipa/.exe/.dmg names only in iOS/macOS/Windows/Linux jobs,
  which EmbX never runs (android only). Could remove those jobs later.

## E. Related word: "Moonbase" (Moonfin's server plugin)
Shows in a few settings texts (Plugin settings row, TMDB key note, Seerr rows,
watch party). Not in the brief; owner to say whether to include.

## F. Internal rename (packages, classes, folders) - NOT planned
~6,700 lines: 2,194 imports of package:moonfin/, 329 refs to moonfin_design /
moonfin_native_video, 195 Kotlin files under org/moonfin, 234 files with moonfin in
the path, 32 class names. Big job, lots of usage, CI must pass several times.
Risk: Android scheduled jobs (WorkManager) remember class names, so moving the
Kotlin package needs care. No one using the app would see a difference.
Recommendation: skip.

## Size of the visible round (A)
Medium: one scripted pass over the translations plus ~15 small code edits.
Sonnet is enough (Duet runs on Opus anyway). One Lab build after it.
