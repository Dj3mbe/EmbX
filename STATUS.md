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
- [ ] Round 4 (owner has not said go yet; Lab build 2d1a4a1 is round 3's fixes, owner tested):
      1. Speed test: Silo runs 4 parallel downloads on one shared clock (BASELINE then PARALLEL
         in BandwidthProbe.kt); EmbX's single 100 MB read showed 53 Mbps. Do 4 parallel
         BitrateTest reads; Lab line says which test ran. 2. Spinners follow the Theme Colors
         accent (app_theme.dart progressIndicatorTheme uses the old blue). 3. Animated EmbX logo
         splash, ends the moment Home is ready (BK has StartupSplashVideo). 4. Hide Profile
         Selection unless the server lists more than one user (owner's login is one shared
         account). 5. Theme music: Emby has none (Plex uses its own online theme service);
         try tvthemes.plexapp.com/<tvdbId>.mp3 for shows, untested. 6. Title art: take the
         logo from the TMDB request already made (include_image_language null,en; keep
         backdrops with no language). 7. Episode tiles: BK is 180dp x1.2 = 216 wide x poster
         scale; EmbX asks 266..340 (detail_layout_metrics.dart minimalistEpisodeRail).
         8. Resolution picker order: Auto, 4K, 1080p, 720p, 480p. 9. Remove rows (keep code):
         Show advisory age, Group items into collection, Trailer captions.
         10. BK's Theatre Glass settings (BK custom, #1270, Dec 17): canvas #060608 with a
         radial glow from the top centre (accent at 18%, fading by 0.72x the screen), resting
         row white 3.6%, focused platter #F4F4F7 on #060608 text, rail selected white 10%,
         switch ON #30D158 / OFF white 16%. Use the EmbX theme accent for the glow, not Silo
         blue. First audit BK's settings (custom) against EmbX for anything else missed.
         11. White thin frame near the screen edge, Settings only (owner confirmed): likely
         SettingsPanel (lib/ui/widgets/settings/settings_panel.dart) wrapping the full-screen
         Settings page in its own Material (theme surface colour) plus the theme's navBorder
         on the left; the page inside is black, so the wrapper shows as a line at the edge.
         For FullScreenSettingsContent skip the wrapper's colour and border. Unverified on device.
         12. Lab corner readout repeats "Theme music"
         lines and overlaps the Settings rail: one line, hidden on Settings.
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
