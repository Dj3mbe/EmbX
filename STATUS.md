# EmbX status

## Now
- [ ] Settings polish round 3 (Opus): compared BK's four pages with EmbX, owner go still
      to come (plus answers on the wiring items below). Findings:
      Playback: BK is ONE flat page (Video Quality: Resolution, Max Bitrate, Lower quality
      when buffering, Connection speed; Audio & Episodes: Audio Language, Next episode,
      Skip Intros, Skip recap, Skip credits, Still watching; then Advanced). EmbX is a menu
      of 5 sub-pages: flatten it, EmbX's decoding/DV/passthrough/cinema extras go in one
      Advanced page.
      Subtitles: BK = Tracks (Language, Behavior Off/Auto/Always, Show Forced) + Appearance
      (Use system captions, This device only, Font Size S-2XL, Font Family, Font Color dots,
      opacity, background) with preview card on the right; EmbX has the old Moonfin page:
      use BK's order, extras (rewind, quick toggle, SDH/text/external, download languages,
      PGS/ASS) in a third group.
      Appearance: Poster Size 3 choices in BK (Compact/Standard/Large) vs 4 in EmbX; Theme
      music one Off/Once/Loop row in BK; keep EmbX's trailer captions + group-into-collections
      in a small bottom group.
      Theme Colors: port BK's TvThemeColorsPanel.kt (dialog: look tiles + Glass tile, Accent
      and Selected lists with Custom... rainbow row, colour grid dialog with names, live
      preview; the Appearance row shows sample tabs + two colour tiles). EmbX's is 3 plain
      rows (panel/theme_colors_screen.dart).
      General: BK = Startup (Profile Selection), Languages (App language, Metadata Language),
      Features (Audiobooks, Watch Party); EmbX has Clock + Confirm exit instead (keep in an
      extra group unless owner says drop). No Watch Party in EmbX yet.
      Rail, Home Sections, BK look pieces unchanged from round 2.
- [ ] Connect the embx-helper Worker: chain helper → TMDB directly → Emby art, short
      timeouts at each step, cached like today.
- [ ] Built-in defaults from the owner's tuned Lab setup (export from Lab, built in).
      Untouched settings follow new defaults; changed ones never overridden; new row
      types arrive hidden; "Reset to EmbX defaults" in About.

## Next
- BK settings still missing in EmbX: Spoilers (blur unwatched episode images, hide
  unwatched descriptions), Show Advisory Age, Show title art, Metadata language,
  Lower quality when buffering + speed test, HEVC Level Override, Use system captions,
  "This device only" subtitles. Each needs app wiring, not just a row.
- Screens no longer opened on TV (home_sections, home_row_toggles, home_row_settings,
  media_bar_settings, OSD buttons, playback time layout): check what still uses them
  before removing.
- Owner still to check the Lab corner audio line while playing E-AC3 (passthrough vs decoded).
- Save settings on the Emby user account (follow across TVs, reinstalls, Lab ↔ EmbX).
- Speed: Collections page (~4.7s server query: show saved list instantly and/or ask the
  Collections folder directly); Home full load (~4s). Resume start time later.
- Trim Row options and Hero bar pages; BK's Spoilers group on Show Pages.
- Switch Profile opens Moonfin's old picker: make it BK's.
- Avatar menu: History / Requests / Watch Party when EmbX has them.
- Own Emby server plugin (one-request Home, MDBList ratings, clean art), needs the
  friend who runs the server.

## Done
- Dec 18: Continue Watching shows the show's TMDB backdrop (episodes share one entry per
  show; Next Up keeps episode stills); season/episode pages now ask TMDB for full-size
  stills too. Owner confirmed the CW cards now match the backdrop (Lab build d85ac17).
- Dec 18: Home rows opens instantly (saved rows first, new rows found in the background
  with 20 s limits, no blocking overlay); confirmed on Lab.
- Dec 18: Settings rebuilt in BK's layout and style (rail, rows, groups, header,
  picker, black page); BK avatar menu; Lab BACKDROP/LAB lines removed; one-time
  passthrough retry for surround tracks opened decoded + Lab audio readout.
- Dec 16: EmbX Dec 16 v1 (build-79) is Latest; TMDB episode scores on episode cards (lab).

## Decisions
- BK clone in look and behaviour; Emby only; Android TV/Fire TV only.
- Live TV/DVR, Seerr, mpv, Jellyfin/Plex/Silo, search in Settings: removed.
- Settings search gone on TV (BK has none).
