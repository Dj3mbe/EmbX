# EmbX status

## Now
- [ ] Episode rail gaps like BK (pushed to lab, NOT built yet: owner starts the Lab build).
      Show, season and episode rails add TMDB's episodes the server lacks, placed by number,
      from the season lookup the cards already make (no extra call; real episodes draw
      first). Upcoming: greyed hatched art, dashed outline, "Airs – <date>" pill, italic
      title, UPCOMING + "In N days". Missing (aired): amber outline, "Aired <date>" pill,
      MISSING tag; runs of 4+ fold into a stack ("N missing episodes", "Show all"); OK
      unfolds, with a Fold card at each end. OK on a single gap does nothing. Focusing a gap
      puts it in the header (title · description, tag, date, Season/Episode); the track line
      and buttons hide (room kept), only a dimmed "Airs <date>" for one upcoming episode;
      Up leaves the gap and the buttons come back, as on BK. Model: data/models/episode_gap.dart
      (EpisodeGap, EpisodeRail.build); card: minimalist/widgets/episode_gap_card.dart.
      Not matched: BK swaps the backdrop to the gap's art (EmbX keeps the show backdrop, as it
      does for real episodes); no Request/Notify chips (EmbX has no requests); card text
      sizes follow EmbX's episode cards, not BK's smaller captions.
- [ ] Settings round 3 fixes built (Lab): owner to test on the Shield. Title art now draws
      the show logo in the BK header; Settings speed test reads one 100 MB download in 0.5 s
      windows like Silo's (playback start keeps the short probes); PIN dialog in BK style;
      Parental controls asks the server for its ratings in one request; self-signed and
      client certificate rows only when already on; Settings sync row only when the plugin
      answers; startup screen matches the native splash (no spinner) and Home no longer waits
      on a server recheck when the last check said it was up; no "lower quality when
      buffering" on 4K (server has no 4K transcoding); Lab line says if theme music is none
      on the server or playing.
      Round 3 base (9fb78c5): BK's Playback, Subtitles, Appearance, Theme Colors, General.
      Skipped: Metadata language, "This device only", Watch Party, Audiobooks toggle.
- [ ] Connect the embx-helper Worker: chain helper → TMDB directly → Emby art, short
      timeouts at each step, cached like today.
- [ ] Built-in defaults from the owner's tuned Lab setup (export from Lab, built in).
      Untouched settings follow new defaults; changed ones never overridden; new row
      types arrive hidden; "Reset to EmbX defaults" in About.

## Next
- Phone/desktop Settings (later, owner's call): the old non-TV Settings path is still shipped
  and still uses HomeRowTogglesScreen, MediaBarSettingsScreen, _OsdButtonsScreen,
  _PlaybackTimeLayoutScreen, the old Home Screen category page, the settings search index and
  9 tests. Plan: (1) report what the new BK-style pages need for touch/mouse (Sonnet, no code),
  (2) make them the only Settings on every device, (3) then delete the old screens.
  Keep home_sections_screen.dart helpers (Home Layout uses them). Delete nothing until then.
- Buffering on 4K: offer "Switch to the HD version" (4K/HD copies match by provider id).
- Husband/wife on one shared Emby login share Continue Watching: a second Emby user fixes it.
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
