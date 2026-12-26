# Up Next, On Deck and Still Watching: plan (Dec 23, no code yet)

Pictures for approval: project files `embx-mockups/up-next-1-countdown.jpg`,
`up-next-2-still-watching.jpg`, `up-next-3-finished.jpg` (drawn at BK's sizes x2).

## What BK does (silo-android `custom`, read only)

- One full-screen Up Next screen (TvPlayerScreen.kt `TvNextUpOverlay`, ~line 3810).
  The playing video shrinks into a 16:9 box on the left (two card widths) and keeps
  playing; the rest of the screen is the next episode's still, decoded tiny (48 px),
  scaled up, darkened 60%, with a darker bottom. The box is cut out of that art.
- Right panel: eyebrow (UP NEXT / PLAYING NEXT at the end / FINISHED / MORE TO WATCH),
  show name, `S2·E5  Title · 52 min`, overview (2 lines), Play Next Up (focused) with a
  countdown ring, Keep Watching, Exit Playback, and an "Auto-play is On/Off" pill that
  OK flips. Focus starts on Play Next Up.
- On Deck: up to 12 in-progress or next-up items from Home's Continue Watching / Next Up,
  minus this show, only those with 16:9 art; five cards fit the width. A pick leaves the
  player and opens that item (TvOnDeckItems.kt, `loadOnDeckItems`).
- When it shows: at the credits marker or N seconds before the end (setting, default 30).
  Shown before the end, the ring counts the time left in the video (pauses with it,
  grows on a seek back) and moves on when the video ends; shown at the very end it is a
  10 s clock. The Up Next button on the transport opens it with no countdown.
- Still Watching is not a separate screen: after 3 automatic advances in a row
  (setting "Still Watching Prompt", 0 = off) the same screen shows with no countdown and
  waits. Any press (play/pause, seek, Play Next Up) resets the count.
- Nothing next: FINISHED, "End of playback", "No next episode is available.", Exit
  Playback (Keep Watching too if the video hasn't ended), On Deck under it.

## What EmbX has now

- `lib/ui/widgets/playback/next_up_overlay.dart`: a 340 px card in the bottom-right
  corner over the full-screen video, Play and X, 7 s countdown (`nextUpTimeout`),
  Extended / Minimal / Off (`nextUpBehavior`), auto-play (`autoplayNextEpisode`).
  Shown at the outro segment or in the last second (`_checkNextUp`,
  video_player_screen.dart ~2753). The TV Up Next button opens it early.
- Next air date card when the library has nothing after (`_presentNextAirDate`).
- Still watching: a separate popup (`still_watching_dialog.dart`) after Play, when
  `stillWatchingBehavior` episodes in a row passed (2/3/5/8, default Off).
  `_noteViewerActivity` resets the count on a seek.
- No On Deck.

## What Emby can and can't do

- Can: next episode (EmbX's queue already has it), `/Users/{id}/Items/Resume` and
  `/Shows/NextUp` for On Deck (small requests, Limit 12), stills/backdrops/thumbs,
  runtime, overview, played state. Credits start comes from Emby's markers or
  IntroDB (already in EmbX).
- Can't: profiles, so the Still Watching count and Auto-play stay per device as now.
  No "spoiler" flags; BK's hide-unwatched-stills option is left out.
  BK's shuffle extras (Pick Another, Stop shuffling) are left out of this plan.

## Steps (each its own commit and Lab test)

1. **Video box test (M, Opus).** Shrink the playing video into the box and back on the
   Shield and a Fire Stick, nothing else. The video is an Android view under Flutter
   (`initExpensiveAndroidView`); resizing it can stutter, blank for a frame, or upset
   Dolby Vision on weak devices. If it does, fall back: the video stays full screen
   behind the art at 85% dark, the box shows the paused frame. Decide on the TV first.
2. **The screen (L, Opus).** New `lib/ui/screens/playback/tv/tv_up_next_screen.dart`
   with BK's layout and the three states in the pictures. TV only; phones keep the card.
   Uses the theme's focus ring, `TvPlayerChrome` sizes, language files. Replaces
   `NextUpOverlay` on TV; the next air date line moves into the Finished state.
   Background art decoded at 48 px, so no extra memory.
3. **On Deck (M, Sonnet).** Resume + NextUp asked together only when the screen opens
   (never at play start), this show left out, 16:9 art only (TMDB clean art when Emby's
   has rating overlays, same cache as Home), max 12, Home's wide card. A pick exits the
   player and plays it. If the requests fail or are slow, the row just doesn't appear.
4. **When it shows (S, Sonnet).** Keep today's trigger (credits/outro or the end) or
   BK's "30 s before the end" setting: owner's choice. Ring follows the video when shown
   early, 7 s clock (`nextUpTimeout`) at the end. Keep the existing setting keys.
5. **Still Watching (S, Sonnet).** Same screen with no countdown after N automatic
   advances, as BK; the separate popup goes on TV. Keeps `stillWatchingBehavior`.
6. **Polish (S, Haiku/Sonnet).** Auto-play pill, Back = Keep Watching while playing,
   Exit Playback after the end, Lab line "Up Next: shown at" for timing.

Risks: step 1 on weak Fire Sticks; focus moving between the screen, the transport and
the Skip button; the countdown racing a late "end of video" callback (EmbX already holds
the player with `suppressAutoNext`); two extra requests per Up Next (none at start).

Size in all: about the size of the Settings round (big). Steps 1-2 are most of it.

## Questions for the owner

1. OK to try the shrinking video box first (step 1), with the dark full-screen fallback?
2. When should Up Next show: at the credits as now, or BK's "30 s before the end"?
3. Still Watching: BK's way (same screen, no countdown, after 3) and on by default at 3?
   EmbX's is off by default now.
