# EmbX status

## Now
- [ ] Settings rebuild (Opus): Lab build started Dec 18 — owner to test.
      BK Home Sections editor (full screen; Home / Top bar / Row options; replaces
      Home layout + Home rows + Row options), BK rows across submenus, Support & About
      with Need help? QR, image cache moved to About, Reset subtitle style.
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
- Old Home rows screen (home_sections_screen.dart) is no longer opened on TV; check its
  helpers before removing it.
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
