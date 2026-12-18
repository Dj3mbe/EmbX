# EmbX status

## Now
- [ ] Settings audit (Opus): list every BK menu and submenu (silo-android `custom`) and
      every EmbX one, compare, report what is missing, duplicated or not in BK style.
      Nothing may lose functionality; duplicate features get merged. Owner approves the
      list, then all submenus are rebuilt in BK's style in one consolidated build.
      (Top-level Settings, rail and avatar menu are already BK style; submenus are not.)
- [ ] Connect the embx-helper Worker: chain helper → TMDB directly → Emby art, short
      timeouts at each step, cached like today.
- [ ] Built-in defaults from the owner's tuned Lab setup (export from Lab, built in).
      Untouched settings follow new defaults; changed ones never overridden; new row
      types arrive hidden; "Reset to EmbX defaults" in About.

## Next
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
