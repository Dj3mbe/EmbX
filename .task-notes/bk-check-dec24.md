# BK vs EmbX, check of Dec 24 (report only, no app code changed)

BK = Dj3mbe/silo-android `custom` cbdd7d8 (read only; 137 commits since the Dec 23 report's a53902e).
EmbX = lab b6e066f. Starts from `job3-bk-vs-embx.md`. Search and Live TV left out.
"Proven" = read in both codebases today. "Guess" = one side, or behaviour not read.
Model: Haiku = text/value, Sonnet = clear-plan feature, Opus = redesign or hard.
Nothing below adds buffering or touches play start.

## 1. The old list, item by item

| # | Item | Today | Evidence |
|---|---|---|---|
| H1 | Home on Home: top, no reload | DONE | top_toolbar.dart:1526 sends returnToTop on TV (fd994b7, 6c1764f). Proven |
| H2 | Spoilers on Home | DONE | hidesUnwatchedEpisodeOverview/Image used in home_screen.dart and info_area.dart:566 (6b9b1cb). Proven |
| H3 | Timed announcement pill | MISSING | BK TvBkAnnouncementPill.kt (reads BkConfig, fades out after N s). No "announcement" anywhere in EmbX lib. Proven |
| H4 | Play icon on Continue Watching | DONE | home_screen.dart:6849 Icons.play_circle. Proven |
| H5 | Backdrop colour tint | MISSING, still not recommended | No palette code in EmbX. Work on every move, weak on Fire Sticks |
| L1 | Library pages | MOSTLY DONE | EmbX: Recommended + Browse per library (library_screen.dart, 93d67ad). BK movies/shows now offer Recommended, Browse, Collections only (TvLibraryPill.set). Gap left: BK's per-library Collections tab. Emby keeps collections in one BoxSets library, so a per-library tab would mean filtering ~3,000 collections: not recommended. Proven |
| L2 | Shuffle pill | DONE | library_bk_panels.dart:146. Proven |
| L3 | A-Z rail | PARTLY | EmbX TV: a bar under the pills, setting off by default (user_preferences.dart:2543), jumps. The right-edge rail (AlphabetScrubRail) is phones only (_showsScrubRail needs _isCompact). BK: rail always on in Browse when sorted by title. Proven |
| L4 | Empty grid messages + Clear filters | MISSING | library_browse_screen.dart:1798 still "No items found". Proven |
| L5 | "3 / 8 watched" on collection cards | MISSING | No caption code. Emby's count fields for a BoxSet: guess |
| L6 | Library pills in English only | DONE | l10n.libraryClearFilters etc. (ba0ad0a). Proven |
| D1 | Show page opens on the show's synopsis | DONE | 06b4b4f; More > Show Series Info (detail_action_buttons.dart:2238). Proven |
| D2 | Long synopsis opens in full | DONE | 515d48a. Proven |
| D3 | Franchise row on movie pages | DONE | _BoxSetSection, Explore all (embx_detail_sections.dart:248). Proven |
| D4 | BK section order | DONE | 06b4b4f. Proven from commit + code |
| D5 | Director and Writer rows | DONE | embx_detail_sections.dart:826 (ba0ad0a). Proven |
| D6 | Section titles in English only | DONE on show/movie page | ba0ad0a. Proven |
| D7 | Seasons the server doesn't have | MISSING | BK SeasonPicker.kt UnavailableSeason (missing/upcoming seasons, folded runs). EmbX does missing episodes only. Proven |
| D8 | Person page | MISSING, bigger than thought | TV person pages still go to Moonfin's Spotlight page (detail_screen_picker.dart:116; Person isn't in detailPageTypes). BK TvPersonDetailScreen.kt: big portrait header, bio 7 lines then OK opens it, "Filmography" with count and Movies/Shows chips, grid. Proven |
| C1 | Box-set page | MISSING | Collection cards open the library grid (destinations.dart:302). BK TvBoxSetScreen. Proven |
| C2 | Two different collection pages | STILL TWO | Home "See all" opens the EmbX detail page with films behind a pop-up (home_screen.dart:7026); cards open the grid. Proven |
| P1 | BK Up Next screen | PARTLY | tv_up_next_screen.dart: full screen, video box, Play Now, Keep Watching, Exit, Auto-play, Finished screen (183497d). Missing: On Deck row of 12; the file says "The row isn't built yet" (line 34) and leaves room for it. Proven |
| P2 | Still Watching on that screen | MISSING | video_player_screen.dart:3284 still StillWatchingDialog. Proven |
| P3 | HDR / Dolby Vision on-off in the player | MISSING (player) | BK TvPlayerHud.kt:1131 HDR passthrough + Dolby Vision rows (DV off plays HDR10, restarts the session). EmbX player menu has no such row; it has the DV notice pill and a setup HDR switch (783338c). Proven |
| P4 | "+30s" chip | DONE | tv_skip_chip.dart (21a3f6a). Proven |
| P5 | Hold-to-scan with controls hidden | PARTLY | Speed ladder matches BK (tv_seek_rate_ladder.dart), but a hold opens the controls (video_player_tv_osd.dart:1435). BK keeps them hidden, chip at top with speed and trickplay frame (TvHoldSeekIndicator.kt). EmbX already has trickplay. Proven |
| P6 | Intro skipped / Watch Intro, filling pill | DONE | eb7adef, e0dfdc3. Proven |
| P7 | Chapters and Stats in the menu's place | MISSING | video_player_tv_osd.dart:1017, 1171: both close the menu and open pop-ups. Proven |
| P8 | Reset timing / Font rows | MISSING, low value | No reset or font row in the TV menu. Guess for Reset (delay panel not fully read) |
| T1 | Playback > Advanced as one BK page | PARTLY | EmbX: one Advanced row, then 5 group pages (embx_settings_pages.dart ~810). Still yours to decide |
| T2 | HDR / DV rows in Settings | PARTLY | Setup's HDR switch and DV fallback exist; no plain DV on/off. Goes with P3 |
| T3 | Force HDR passthrough, True Black Bars | MISSING | Crop black bars exists (different thing). BK player side not read: guess |
| K1 | Calendar as BK's week view | DONE | episode_calendar_screen.dart "BK's Calendar ... week strip" (ea740f4, 3f4f969). Proven |

Score: 15 done, 8 partly, 14 missing (H5 and per-library Collections not recommended).

## 2. New since the last report (BK has it, EmbX doesn't)

| # | What BK does | What EmbX does | Files | Size | Model | Cost | |
|---|---|---|---|---|---|---|---|
| N1 | Remote's Play button starts the focused card on Home, rows and grids (ee90a3e0, TvCardPlayKey.kt) | Play only works in Search (search_screen.dart:615) | home_screen.dart, library_browse_screen.dart, media_card.dart | small | Sonnet | none | proven |
| N2 | Player Info panel shows synopsis, show name, year and the audio language playing (5fd1426e) | Title, S/E, runtime, badges, stream rows (tv_player_info_panel.dart) | tv_player_info_panel.dart, video_player_tv_osd.dart ~1270 | small | Sonnet | none, item already loaded | proven (EmbX audio row: guess) |
| N3 | What's new runs onto a second page past six lines (cbdd7d8) | Cuts at 6 lines (embx_whats_new.dart:18) | embx_whats_new.dart | small | Haiku | none | proven |
| N4 | Add a movie or show to a collection from More (b3e18f8f) | Not in More (detail_action_buttons.dart) | detail_action_buttons.dart + one dialog | small | Sonnet | one request on use. Non-admin Emby users may not be allowed: guess | proven |
| N5 | Calendar: Following / Trending / All (TvCalendarScreen.kt:139), focus lands on the nearest day with shows (8d4f4359) | Following only. Trending was Silo-only. "All" = every running show on the server: hundreds of helper lookups, not recommended. Nearest day: guess | episode_calendar_screen.dart | small (nearest day) | Sonnet | none | partly proven |
| N6 | Player menus and shade in the tvOS look: see-through grey menus, shorter lighter shade so a paused picture shows (70bba105, Dec 24) | EmbX chrome from Dec 22 (tv_player_chrome.dart) | tv_player_chrome.dart, tv_player_menu.dart | small | Sonnet | none | proven (look not compared on screen) |
| N7 | Every label translated | ~90 English-only labels in Settings (embx_settings_pages.dart 62, about 7, others), ~14 in the player menu ("Video", "Speed", "Stats", "Delay"...), "Favorites" in the top bar | settings/panel/*.dart, video_player_tv_osd.dart, top_toolbar.dart:668 | medium (67 languages) | Haiku | none | proven by count |

Clean-up seen (not for viewers, no speed effect): old Moonfin calendar screens (calendar_agenda_view, calendar_month_screen, calendar_countdown_view, ~2,200 lines) are only used by the Settings live preview; `/calendar/month` has no route. Placeholder pages still routed: library_letters_screen.dart, collection_screen.dart. Hard-coded TMDB row titles in home_view_model.dart:2115-2249.

## 3. Detail for the open items worth doing

- **P1+P2 On Deck + Still Watching.** BK: row of 12 (Resume + Next Up) under the video box; Still Watching is the same screen without the countdown. EmbX: room already left (`_topShare`). Fill it from Home's Continue Watching and Next Up lists already in memory, so normally no new request; if Home never loaded, two Emby calls when Up Next opens, 30 s before the end, never during play start. Medium, Opus.
- **C1+C2 Box-set page.** Hero, "8 films · 2001-2011 · 3 of 8 watched", overview, Play / Continue on the next unwatched film, films on one row; every collection tap and "See all" opens it. One Emby request for the films with their watched state (same as the grid now). Order: release year like BK (see question). Medium-large, Opus.
- **D8 Person page.** BK layout above. One Emby request for the person's titles (already made by today's page). Medium, Sonnet.
- **P3+T2 HDR and DV on/off.** Player Video menu rows; DV off maps the file to its HDR10 base on the device (EmbX already has the DV-to-HEVC mapping, media3MapDolbyVisionProfile7ToHevc) and restarts the player at the same spot. Only costs a restart when toggled. Fits your hybrid DV/HDR10 files. Medium, Opus. How DV off would work on the device: guess.
- **P5 Hidden scan.** Keep controls hidden during a hold, show a top chip with speed and the trickplay frame (EmbX trickplay prefetch already runs in _tvScanTick). Medium, Sonnet.
- **P7 Chapters/Stats in place.** Open as menu pages, Back returns to the row. Small-medium, Sonnet.
- **L3+L4 Library grid.** Right-edge A-Z rail always on in Browse when sorted by title (reuse AlphabetScrubRail), BK's two empty messages with Clear filters. Small-medium, Sonnet.
- **D7 Missing seasons.** BK lists seasons the server lacks, consecutive ones folded. Needs the season list from the helper/TMDB (one lookup per show, remembered). How EmbX gets missing episodes today was not read: guess. Medium, Sonnet.
- **L5 Collection captions, H3 announcement pill.** Small, Sonnet each. Announcement could live in embx-config beside What's new, so it needs no build to change.

## 4. New Top 10 (best for viewers first)

1. N1 Remote's Play button starts the focused title. Small, Sonnet.
2. P1+P2 Up Next: On Deck row and Still Watching on the same screen. Medium, Opus.
3. C1+C2 Box-set page, one page for every collection. Medium-large, Opus, lots of usage.
4. D8 BK person page (bio, Filmography with Movies/Shows). Medium, Sonnet.
5. P3+T2 HDR and Dolby Vision on/off in the player and Settings. Medium, Opus.
6. P5 Hold to scan keeps the controls hidden, chip with picture. Medium, Sonnet.
7. N2 Info panel: synopsis, show, year, audio language. Small, Sonnet.
8. L3+L4 A-Z rail on the right, clear empty messages. Small-medium, Sonnet.
9. P7 Chapters and Stats open in the menu. Small-medium, Sonnet.
10. N7 Translate the ~100 English-only labels. Medium, Haiku.

Cheap add-ons for any round: N3 What's new second page, L5 collection captions, H3 announcement pill,
N5 nearest calendar day, N6 tvOS menu look, the clean-up list. Later: D7 missing seasons, N4 add to collection.

Question for the owner: a box-set page would list films by release year, as BK does. CLAUDE.md says a
server plugin orders the collections, but the owner said on Dec 24 the server has no plugin. Release year OK?
