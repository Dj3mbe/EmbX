# EmbX status

## Now
- [ ] BingeKings avatar pack (pushed to lab, NOT built: owner starts the Lab build).
      Settings > Account & Server > Profile picture opens BK's picker: the focused avatar
      large on top with its name, the 24 avatars in an 8 x 3 grid of circles (accent ring
      and lift on focus, Selected-colour check on the one just saved). OK uploads the
      bundled 512 px WebP as the user's Emby picture (POST /Users/{id}/Images/Primary via
      ProfilePictureService), then the new image tag refreshes the top bar and the Settings
      rail. Art bundled in assets/avatars/ (~820 KB), decoded only while the page is open,
      at cell size. Masters: project files avatars/*.png. Not matched: BK's picker sits
      inside Edit Profile with category chips (one pack here, no chips); cells 72 px (BK
      48 dp = 57.6) so faces read on a TV; Moonfin's Moonbase avatar pack in the old
      account window is untouched.
- [ ] Episode rail gaps like BK: in Lab build "EmbX Lab Dec 18 22:24" (653cfce); owner to check on a show page.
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
- [ ] Round 4 pushed to lab (31bfc79, 88c3d0c), NOT built: owner starts the Lab build.
      Settings in BK's Theatre Glass look (Dec 17, #1270): #060608 canvas with the theme
      accent glowing from the top centre (18%, fading by 0.72x the screen); rows 48 high,
      672 wide, 10.8 corners, 19.2 text, resting white 3.6% with a 6.8% hairline, focused
      #F4F4F7 platter; green switches (ON #30D158, OFF white 16%); BK's bottom caption bar
      (focused row's description, else the section's line); uppercase 76% group titles;
      glass pane-header tile; rail selected white 10% with a 9% edge, glass profile row,
      red Sign Out. Full-screen editors share the canvas. White frame: SettingsPanel no
      longer wraps full-screen Settings in its glass/fill/border (owner confirmed gone). Profile Selection only when the server has more
      than one profile (stored + /Users/Public, asked once a session after the page is up).
      Resolution order Auto, 4K, 1080p, 720p, 480p. Show Advisory Age, Trailer captions,
      Group into collections hidden (_showRemovedRows, code kept). Seek group titled
      "Video" like BK. Spinners use the Theme Colors accent. Speed test: 4 parallel 100 MB
      BitrateTest reads on one clock (falls back to 1, then short probes); Lab caption on
      the Connection speed row names the method. Animated splash: the launch logo stays,
      an accent light band sweeps it, gone the moment Home shows rows (6 s cap; ends early
      for sign-in, PIN or warnings). Theme music: shows with none on the server try
      tvthemes.plexapp.com/<tvdbId>.mp3 (owner confirmed playing on Lab); Lab corner keeps one Theme music line
      and hides on Settings. Title art: TMDB logo from the same lookup (include_image_language
      null,en; English backdrops skipped; PNG logos only), server logo as fallback.
      Episode tiles: BK width 216 x poster scale (0.86/1/1.2), 24 apart.
- [ ] Round 5 built in Lab with the player controls (code 230000091, Dec 19); owner to test.
      Round 4 tested: white frame gone, title art and episode tiles right
      (owner's card size was Compact; default is already Standard). Fixes:
      Theme music: the Lab line said "playing" while silent (it only knew the link was
      handed over). Now plays through Media3 (ThemeMusicPlayer.kt; follows https→http
      redirects MediaPlayer refuses); open() answers once sound starts, else the Lab line
      reads "TV themes failed (<reason>)". Same theme plays in Plex on the Shield.
      Speed test: EmbX ~40 Mbps vs BK 140–159 to the same host (Silo and Emby share it);
      the row already shows the raw rate. Lab caption now gives method, MB per download,
      seconds and how many ended early, to tell Emby's BitrateTest, Dart reading on the
      UI thread, or a proxy apart. Fix the cause next round.
      Splash: BK's look (BK plays a 4 s video, BK logo with turning gold rays): EmbX logo
      over assets/images/embx_splash_rays.jpg (one 47 KB image, rotated ~12° and faded in),
      always 4 s, Home loads underneath, 6 s cap, 0.3 s fade out.
      Avatar on TV opens Settings directly (Sign Out is in Settings); profile_dropdown.dart
      kept, unused.
- [ ] Player controls in BK's layout (Silo #1251, in BK Dec 18): built in Lab with round 5
      and the avatar pack (lab-latest code 230000091, 6a5ac0f, Dec 19). Owner to test. TV only; phones keep Moonfin's.
      Files: playback/video_player_tv_osd.dart (part of video_player_screen.dart: layout,
      menus, Info, remote) and playback/tv/ (tv_player_chrome, tv_player_menu,
      tv_player_info_panel, tv_seek_rate_ladder). Bottom only: eyebrow + title, BK's bar
      (chapter gaps, intro/recap/credits bands, puck only when focused), elapsed left and
      "−left · Ends at" right; Back 10 / Play / Fwd 30 left, Up Next (next episode),
      Audio, Subtitles, Playback, Close right; Paper focus with accent outline. Menus sit
      above the timeline at the right; a choice closes them; Back steps out a level.
      Audio: tracks, Timing (delay). Subtitles: Tracks page, Search online (OpenSubtitles),
      Delay, Appearance page (BK's options, writes the HDR set when that is on screen).
      Playback: Chapters, Info, Quality (Mbps caps), Aspect, Black bars, Speed, Skip
      intros, Autoplay next, Sleep timer, Episodes / Watch Party, Stats (plain, no graphs).
      Remote: Down from clean playback opens Info, Down again or Back closes it; Menu key
      opens Playback; CC/audio keys open their menus; L/R tap skips, hold scans 1-2-4-8x
      (BK's ladder up to 32x, taps change speed, OK lands, Back cancels).
      Owner cut (Dec 19): Queue, Cast & Crew, Favourite, second subtitles, live stats
      graphs, hold-Pause 2x. Not this round: Version switch in the player (needs a
      PlaybackManager source switch), Font row (Settings keeps it: it downloads files),
      HDR/Dolby Vision toggles. test/playback/video_player_osd_hide_test.dart: old held-seek
      tests removed; the TV tests there aren't run by CI and need a pass.
      Dec 19 TV test: all passed. Fixes on lab, not built: Play/Pause takes focus when a
      play starts; Back or Down from Info opened in the Playback menu returns to it;
      Quality as Auto/1080p/720p/480p (20/8/3 Mbps caps); a TV themes failure shows its
      address in the Lab line (The Mentalist got 403 from tvthemes.plexapp.com).
      Still to do: chapters as BK's card strip with trickplay frames where the server has
      no chapter image; episodes panel with the show page's season pills; BK's splash
      video (BK custom android-shared/.../raw/startup_splash.mp4, played natively once,
      ends when the video and Home are both done) instead of the rays.
      Lab build of these 4 (Dec 19 run 50492941564): focus, Info and Quality confirmed.
      Owner added for tonight: Version row in the Playback menu (4K and HD copies, which sit in
      separate libraries matched by provider ids; picking one restarts it at the same spot);
      theme music: tvthemes.plexapp.com blocks non-Plex apps ("you have been blocked"), so try
      it through embx-helper, else drop the online fallback and keep server themes only.
- [ ] embx-helper connected (lab, not built). CleanBackdropService asks the Worker first
      (X-EmbX-Key from secret EMBX_HELPER_KEY via build.yml → build-android.sh dart-define;
      2 s connect / 3 s read), then TMDB directly, then callers use Emby art. A helper failure
      rests it 1 min so a dead Worker costs one timeout a minute. Art: fanart.tv backdrop/logo
      first, TMDB second (Worker's choice). Seasons: used only when the Worker sends name,
      overview and airDate (gap cards need them), else TMDB directly. Updated Worker (season
      fields + season2 cache keys) deployed by owner Dec 19; check on a show page in the next Lab build. /ratings (MDBList) not used yet: later, for
      BK-style rating logos.
      Theme music: tvthemes.plexapp.com blocks non-Plex apps, so the online fallback is off
      (_onlineThemes = false, code kept); server themes only, like Emby's app. Lab line:
      "Theme music: none on the server". Owner (Dec 19): the Lab line has never said
      "playing (server)", so the server holds no theme songs. Fix is server-side: Emby's
      theme songs plugin, which the friend who runs the server would install.
      Speed test answered (Dec 19): EmbX Lab caption "4 parallel downloads, 9+9+9+9 MB in
      7.0 s, 0 of 4 ended early" = 41 Mbps; BK 143 Mbps on Ethernet to the same host.
      The server never cut a download short; 4 streams total what 1 did, so the limit is
      shared: most likely Dart reading on the UI thread. Next round: read in a background
      isolate; if still ~40, time a real media file to rule out Emby's BitrateTest.
- [ ] Built-in defaults from the owner's tuned Lab setup (export from Lab, built in).
      Untouched settings follow new defaults; changed ones never overridden; new row
      types arrive hidden; "Reset to EmbX defaults" in About.

## Next
- Settings audit leftovers vs BK (owner to decide): Playback Advanced is 5 old Moonfin
  screens (BK: one group of 8 rows) and Subtitles has an extra "More" group (BK has none);
  suggestion: BK's rows first, extras behind a "More" row (EmbX never does less than Emby's
  app). Missing from BK: Subtitles Font Family + Brightness; Account "Active Server" and
  "Accounts"; Support "Need help?" Discord QR, Acknowledgements list, Privacy; Playback
  learned-limit row and "Reset" group. Keyboard shortcuts row is pointless on TV.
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
