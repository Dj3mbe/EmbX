# Job 2: why Home takes 9.79 s to finish loading (Dec 23, report only, no code changed)

Your numbers (Shield): app set up 0.32 s, signed in 1.02 s, saved rows shown 1.17 s, all rows 9.79 s.
Rows read from embx-config default-home.json: 103 rows, 19 on.

## What the 9.79 s is (proven from the code)
- At 1.17 s the saved copy of Home is on screen. The 9.79 s is the quiet refresh behind it
  (home_view_model.dart `_load`, "Start: all rows loaded" stops after `mapBounded(..., 3, ...)`).
  So you can browse from 1.17 s; the cost is that the refresh holds server slots while you do.
- Continue Watching + Next Up (merged, your file has merge on) load on their own and are NOT in the
  9.79 s.
- The other 17 rows all load up front. `_eagerSectionCount = 8` only defers collection rows past the
  8th; your 6 collection rows are rows 1-8, and TMDB, favorite and since-you-watched rows can never
  be deferred (`_isDeferrable` = plugin rows only). So 17 rows, 3 at a time = about 6 waves.
- All Home requests are "background": they share 6 server slots (configure_server_dio_io.dart),
  and anything you open gets 2 extra slots and goes first.

## Each row type, requests per Home load

| Row (how many) | Requests | What it asks for | What could be smaller, shared or skipped |
|---|---|---|---|
| Collections (6) | 1 each, a page of 15 with full card fields. If your collection sort is Playlist Order: +1 each first, /Moonfin/Collections/{id}/Order, which your server doesn't have (plugin not installed), sent anyway (`requireAvailable: false`) | getItems parentId=collection | Skip the order call when the plugin is missing (6 wasted round trips, only if you use Playlist Order: question 1) |
| TMDB charts (7) | TMDB itself: 2 pages, but only once a day (24 h device cache). Emby: 1 match query each, EVERY load | getItems recursive, Movie+Series, AnyProviderIdEquals = ~40 TMDB ids, full card fields | The matches are never remembered. Keep the TMDB id to library item answer with the 24 h list and refresh it in the background; or match all 7 rows in one pooled query (about 280 ids, 3 batches of 100) instead of 7 |
| Favorites (2) | 1 each | getItems IsFavorite, 15 | Fine |
| Since you watched (2) | 4-5 each, about 10 together: recently played movies (30, with People and Tags), then genre, tag and people searches (40 each) and sometimes a filler search (30), scored on the TV. Each search is sent once per library if some libraries are hidden from Home, else once | heavy recursive searches with People | Row 1 and row 2 each fetch the same recently-played list from scratch: share it. The candidate lists are kept in memory only, so every cold start redoes all of it: save the finished rows for a few hours |

Total: about 25 server requests per load (about 31 with Playlist Order), plus Continue Watching and
Next Up (3 more) at the same time. BK's Home is ONE request: the Silo server builds every row
(shared/.../HomeViewModel.kt, `/home/sections` with items inline, fallback fetches 4 at a time).
Emby has no such endpoint without a server plugin.

## Where the time goes (guess, not measured)
Most likely the 7 provider-id match queries (Emby searches the whole library by provider id, with
full fields) and the 2 since-you-watched rows (about 10 heavy searches). Collections are cheap pages
of 15. This needs the Lab lines below before any fix.

## Fixes ranked by likely gain and risk
1. Load rows below the first screen only when Home scrolls near them (make TMDB, favorite and
   since-you-watched rows deferrable, like collections already are). Saved copies keep showing, so
   nothing looks empty. Gain: large (the first screen's 4-5 rows finish in 1-2 waves, the server is
   free for your first click). Risk: low-medium, a row refreshes as you reach it. Sonnet.
2. Remember TMDB matches for 24 h with the list (refresh in the background, watched ticks still
   patched live by `applyUserDataChanges`). Gain: 7 heavy queries gone on most loads. Risk: medium, a
   title added to the library shows in a chart up to a day late unless the refresh runs. Opus.
3. Since you watched: one shared recently-played list for rows 1 and 2, and the finished rows saved
   for a few hours. Gain: medium (about 5-10 requests). Risk: low. Sonnet.
4. Skip the collection order call when the plugin is missing. Gain: 6 requests, only with Playlist
   Order. Risk: low. Haiku/Sonnet.
5. Raise 3 rows at a time to 4. Gain small, more server load at once. Not recommended.

All of these lower the number of requests; none adds load, so all are fine on weak Fire Sticks.

## Lab lines that would prove it (small, Sonnet)
- One line per row type when its section finishes: "Home: collections 6 rows 1.2 s", "Home: TMDB
  7 rows 4.1 s (match 3.6 s)", "Home: since you watched 2 rows 3.0 s", "Home: favorites 0.4 s".
  Per section a LabTimer start/stop in `loadConfigItem`, summed per type with `LabTimer.note`.
- A request count for the load: "Home: 25 requests, slowest 1.9 s" (count in the slot adapter
  while the Home zone runs).
- "Home: first screen done" when the rows visible at start have loaded (what you actually feel).
