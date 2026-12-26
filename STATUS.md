# EmbX status

## Now
- [x] RELEASE 1.0.181, "EmbX Dec 26 v2" (owner's yes Dec 26 13:32, with four notes). Code = Lab 180 (65d1457; only STATUS.md differs from ecbb98c). Run 51990591458 PASSED, tag build-181,
      published as a pre-release; the notes are in embx-config. Latest is the owner's step. Brings the slow posters fix and phone steps 3 and 4. No step 5 code in it.
      Phone testers' lists for it: steps 2, 3 and 4 under PHONE APP CLOSE TO THE TV APP.
- [ ] FREEZE SEEN ONCE (Dec 26, picture check run 51988732397, before set, code of Lab 180): the app stopped responding as the film opened in the TV layout on the virtual device, processor
      idle, so something waited on something. Once in all the picture runs so far. The player's code is the same in 178, 180 and step 5, so it isn't new. CAUSE NOT KNOWN: no stack was kept, and it
      may be the virtual device. Next: have the picture check save the stacks (/data/anr) when it happens, then compare with reports #4 and #6. Small, Opus.
- [x] HELPER ON D1 (owner's go Dec 26 12:38, live 12:49, no app build needed). Cloudflare warned at 90% of a free daily KV limit; 2,590 requests in 24 h, 740 on Dec 23.
      CAUSE (read in the Worker's code): one KV write for every new title, season, ratings, episode's skip markers and calendar show; free KV allows 1,000 writes a day.
      That it was writes is worked out from the request count, not seen in the KV metrics. The clean Home posters (TMDB directly) and the slow posters fix don't use the helper.
      FIX: answers are saved in D1 (database embx-helper, binding DB, table answers; free 100,000 rows written a day). KV (binding ART) is only read, so old answers move over as
      they are asked for: keep that binding until late January, when the last 30 day ones have run out. Seasons saved once for both picture sizes, calendar dates 24 h (was 12).
      If D1 fails or is over its limit the helper still answers. Paid plan NOT wanted (owner).
      CHECKED: same answers as the old code in 7 kinds of request, off Cloudflare. Live /health: d1-1, d1 true, d1HasAnswers true, D1 19 ms, KV 81 and 94 ms (from the owner's place).
      https://embx-helper.dddrumzzz.workers.dev/health shows this any time. NOT DONE: copies of D1 near viewers far away; the Worker's code is embx-helper.js in Dj3mbe/EmbX-reports (keep it the same as Cloudflare).
      CHECK Dec 27: no new Cloudflare KV warning.
- [x] ROUND: SLOW POSTERS + PHONE STEP 4 (Duet/Opus, owner's go Dec 26 08:30). LAB 1.0.180 IS OUT ("EmbX Lab Dec 26 09:42", run 51962619173, ecbb98c). ALL FIVE Shield tests below PASSED Dec 26 11:34; phones get it in release 1.0.181.
      CHECKED: 0 code errors, only the 178 old test failures, 13 TV pictures identical (run 51959651278).
      LAB 1.0.179 (step 3): his five Shield tests PASSED Dec 26 08:28. Back from Movies, TV Shows and For You lands on the first Continue Watching card; he counts that as a pass.
      SLOW POSTERS (owner, Shield, Lab 179): after a long scroll in Movies > Browse, or Sort by Title and the letter Z, posters stayed blank and then filled in. CAUSE, proven by
        artwork_backlog_test.dart: after 5 s in line (maxWait) the oldest waiting picture goes first, so all 420 posters scrolled past loaded before the ones on screen.
        FIX: when the last card showing a picture leaves the screen, its request goes behind everything (ArtworkInterest in image_source.dart, ArtworkRequestScheduler.leave). It still
        loads once the line is free, and comes back to the front when scrolled to. The 5 s rule stays for pictures still wanted, so screensaver slides keep loading (tested).
      PHONE STEP 4: see PHONE APP CLOSE TO THE TV APP under Next.
      TEST (Shield): 1 Movies > Browse: hold Down for a long scroll, stop: the posters on screen come first. 2 Sort by Title, letter Z: its posters come straight away. 3 scroll back
      up: posters are there. 4 let the screensaver run for a few slides: no black ones. 5 open a movie, a show, an episode, an actor and a collection: they look and work as before.
- [x] RELEASE BUILD 178 "EmbX Dec 26 v1" IS LIVE (Latest, checked Dec 26 07:27). Built from lab 540d5ca = Lab 1.0.177 (cafa0b6) + STATUS only.
      What's new notes for it saved in embx-config.json under that name (9 notes, approved Dec 26). Reports #3, #4 and #7 closed on the owner's go; #5, #6 open.
      lab-latest still "EmbX Lab Dec 25 22:23" (pre-release). Testers still open: Formuler resume (#5), weak Fire Stick season pictures, Dolby Vision, Atmos, styled subtitles.
      Subtitle fetch on shows is slower than Emby's own app (tester report, Dec 26): see Next.
- [x] RELEASE BUILD 173 "EmbX Dec 25 v4" IS LIVE (owner promoted it Dec 25 19:34; checked). Has the welcome-channel Discord link
      https://discord.gg/SEZkGxyRDR (never expires, use it everywhere), Media Bar off on phones, the blue-eyed cat. What's new saved.
      New README is live; the Moonfin credit is in docs/NOTICE.md and must stay. Lab app has no build with the new link yet.
- [x] GIT HISTORY CLEAN START (done Dec 25 21:03). release is one commit, build 174 'EmbX Dec 25 v5' is Latest, older releases,
      tags and claude/ branches are gone; embx-config and docs/NOTICE.md kept. Old history: private Dj3mbe/EmbX-history
      (all branches; tag names in TAGS.txt on branch tag-list). Older copies of the repo must never be pushed: clone fresh.
      Sessions can't push tags or delete branches. Phone and Fire Stick tests are for testers, on a release: they have no Lab (owner, Dec 26 07:35).
- [x] SIX SPEED FIXES (Duet, owner's go Dec 25 21:08), in Lab 1.0.177, his six tests PASSED Dec 25 22:46. Only the testers' part is open. Items 1, 2, 3, 4, 5 and 9 of SPEED REPORT 2, one commit each.
      1 PAGE STAYS UP after a play and after picking another version (load(keepPage: true)); films, shows, seasons and episodes only, any other reload starts over as before.
        An episode played from its card puts focus on Play when the player closes, as today, so the card can't pick the episode just watched again. Play pressed
        in the first moment waits (1.5 s at most) for where the title now stands.
      2 EPISODE START: the next episode is checked once this one plays (settleNextItem). With no file, the queue still ends before it and the next season follows.
      3 STILLS: TMDB's 300 size on the reduced tier only (CleanBackdropService.stillSize). Left out: smaller Continue Watching art, since the Shield keeps its quality.
      4 CLEAN BACKGROUNDS kept 30 days on the device, 300 titles. Not kept: a title with no picture, and TMDB's stand-in while the helper is down.
      5 BROWSE GRID: one saved first screen per library and order (FirstScreenStore, 24 files at most; random order isn't saved). The server's answer updates the grid
        in place: same title, same scroll. The old collections_first_screen.json is no longer read, so Collections is empty-then-filled once after the update.
      9 HOME'S SAVED ROWS last 14 days; library Recommended pages too.
      CHECKED on GitHub: 0 code errors. Same tests on these fixes and on lab without them (runs 51885784219, 51886840176): 17 new ones pass, the same 178 old ones fail on both.
      TEST (Shield) with the next Lab build: 1 play a film from its page, leave after a minute: the page is there at once, no grey, and Resume shows the new time.
      2 on a show, go down to the episode up next, play it, skip to the end, leave: focus is on Play, and Play is on the next episode. 3 play an episode with another
      after it and let it run out: the next one starts. 4 a film with two versions: pick the other one: no grey, Play plays it. 5 close EmbX, open it, rest on a film
      seen before, open it: clean background and logo at once. 6 close EmbX, open Movies > Browse: posters at once; move a few right straight away: focus stays on that film.
      TESTERS ONLY: how much sooner a season's pictures fill in on a weak Fire Stick, and whether they look too soft. Home after 4 to 14 days away.
      FOUND, NOT CHANGED: an episode picked in the rail (not the one up next) keeps its old position on Play after it was watched for a while (_browsedEpisode isn't
      patched in _onUserDataChanged). Playing from a card also asks for the season's episodes again before it starts, though the page has them (case 'Episode' in _playInternal).
- [ ] ANSWERS (owner, Dec 25 21:05): Media3 waits for 1.12 final. What's new on two pages: go, next update, not built. Report #2
      closed. Error reports #3 to #7: see ERROR REPORTS ROUND.
      No tester has reported on Fire Stick, Dolby Vision, Atmos or styled subtitles (Dec 25 21:05).
- [ ] ERROR REPORTS ROUND (owner's go Dec 25 21:33; build go 21:41). All five read in full, comments included.
      #5 (Formuler Z12 Ultra, 1.0.170, twice): NOT 18 min into a film. Both plays STARTED at 17:49 and 1:04:10 (most likely Resume) and the clock never moved: the
      compressed sound never started, the one rebuild didn't help, and the reopen uses the same sound path. Whether the film played after that isn't in the log. The sound type isn't either.
      DONE: rebuilt sound still stuck after 3 s of playing = decoded for the rest of that play (PassthroughFallbackWatch.kt, bitstreamRefusedForSource). Runs only after a rebuild.
      It sends "Surround sound stuck: <file>, <sound type>, now decoded". Only the Formuler user can confirm it.
      #6 (same box, item page, between the two freezes) and #4 (a Shield on Central time, up 20 days, so NOT the owner's; server select): stuck code not named.
      DONE: these reports carry the main and drawing threads in full, and each build keeps its symbols. To name the code, take the libapp.so pc values from the report:
      `gh workflow run build.yml --repo Dj3mbe/EmbX --ref lab -f run_all=false -f decode_run=<run ID of that build> -f decode_abi=armeabi-v7a -f decode_pcs="02a212a4 01d00b60"`
      then read the decode job's log. Works for builds after this change only, and for as long as GitHub keeps the artifact (90 days). #4 and #6 can't be decoded.
      #3 (owner's Shield, Lab): Emby answered 500 to "playback started". DONE: noted in the log, no longer a crash.
      #7 (owner's Shield, Lab): he probably closed the app himself. MainActivity kills its own process on close, which Android records as signal 9. DONE: those are left out.
      LAB 1.0.176 PASSED (run 51885544770), lab-latest is "EmbX Lab Dec 25 21:44", symbols kept (173,000 functions each). TV Dec 25 22:01: episode (DD+ 5.1) passthrough OK; film (DTS-HD MA 7.1)
      decoded, expected on the LG C1 (no DTS), and no "Surround sound stuck" report came. Dolby film (DD 5.1) passthrough OK 22:09. Opened again 22:06: no new report; close #7 if it stays quiet. Skip and Resume in both OK 22:21: 1.0.176 IS TESTED.
      WHAT'S NEW DID NOT SHOW, and can't have on any build: GitHub sends embx-config.json as text/plain, which dio 5.11.1 hands over as text, so _notesFor finds no notes.
      FIXED on lab (his go 22:11), not built: read as text and decoded in notesIn. Checked (run 51888679705): 0 errors, 3 tests pass.
      LAB 1.0.177 STARTED Dec 25 on his go (22:21): run 51889689997, code cafa0b6, with the What's new fix and SIX SPEED FIXES. The eight notes are saved as "EmbX Lab Dec 25 22:23".
      TEST: What's new (1 of 2, Next, Back, Got it), then Duet's six tests in SIX SPEED FIXES.
      TV Dec 25 22:44: What's new PASSED, Duet's tests 1 to 4 PASSED (film page, show page, next episode, versions). Tests 5 and 6 PASSED 22:46 (Browse: "pretty fast"). LAB 1.0.177 (cafa0b6) IS THE BUILD TO RELEASE.
      NEXT (Haiku): the release, only on his go. Everything on lab after cafa0b6 is STATUS.md only. OPEN, ask him: 1 are the What's new lines OK? 2 close #3 and #7?
      THE NAME: build.yml counts the day's releases still there, and only v5 is, so a release built on Dec 25 comes out as "EmbX Dec 25 v2". From Dec 26 it is "EmbX Dec 26 v1".
      DRAFT NOTES (users never saw any notes before, so the ones from v3 to v5 are in it), NOT approved:
      1 Movies, shows and Resume start faster, and some old films that wouldn't play now do
      2 Film and show pages stay put when you stop watching, with no grey flash
      3 Libraries and backgrounds show up faster when you reopen the app
      4 Cleaner Home: posters without the signs and ratings on top
      5 New Search page: keys on the left, results beside them
      6 New pages for film series and actors, and letters beside your libraries
      7 Up Next shows other titles you're watching, and asks if you're still there
      8 If surround sound gets stuck, the film now switches to normal sound
      9 The app now tells us when it crashes (off switch in Support & About), plus other small improvements
      WHAT'S NEW ON TWO PAGES: DONE, as in BK (up to 12 notes, two even pages, Back returns to the first).
      CHECKED (run 51885151203): 0 code errors, 60 tests pass, the same 5 old ones fail. LAB BUILD 1.0.176 STARTED: run 51885544770, code 83ad372. Next: check it and that its
      symbols artifact has functions in it, then his tests. Eight What's new test notes published Dec 25 21:46 as "EmbX Lab Dec 25 21:44" (name from the build's stamp time: check it against lab-latest).
      TEST with the next Lab build (Shield): 1 a film and an episode with surround sound still say passthrough; Resume and skip in each. 2 close EmbX from the recent apps, open it:
      no new report. 3 What's new with 7 or more notes: Next, Back, Got it. TESTERS: Formuler, Resume the films that froze.
- [ ] START HERE: GETTING THIS UPDATE TO EMBX (owner, Dec 25 08:09). In order, one step per message, tick each off here.
      STATE (Dec 25 11:35): STEPS 1 AND 2 DONE. Lab 1.0.167 (a834b5a) is the build to release; all his tests pass, the controls jump too (11:34). NOW AT STEP 3, on Haiku.
      Dec 25 11:45, BIN BUTTON (owner: "sure"): Home Sections > Home > Edit gives added rows (the default's collections too) a bin that asks first. Code 65cf53f, 0 analyze errors,
      2 new tests pass. Lab 1.0.168 (run 51816794880) started. If it and his bin test pass, 168 REPLACES 167 as the build to release. Then on to step 3.
      Dec 25 13:08: Lab 1.0.168 PASSED (build and his bin test). 1.0.168 (65cf53f) IS THE BUILD TO RELEASE. NOW AT STEP 3: asked him if Christmas is off.
      Dec 25 13:35: he wants the Collections row change BEFORE the release; Christmas is off his Home. Code 42c9990 (A to Z, stops at 240), 0 errors, 12 tests pass. Lab build 169 started;
      if it and his test pass it REPLACES 168 as the build to release. Sent him the Export photo steps (step 3): waiting for the photos.
      Dec 25 14:15: Lab 1.0.169 PASSED (build and his Collections row test). 1.0.169 (42c9990) IS THE BUILD TO RELEASE. Step 3: waiting for his Export QR photos.
      Dec 25 15:07, RELEASE (owner: "get a build over to embx now"): release fast-forwarded to 7de67a4, build 170 (run 51840984557) started. Next: check it, owner promotes it.
      STILL OPEN: he has NOT yet said yes to publishing the new default Home (10 rows, from his 15:05 photos) to embx-config; What's new lines not approved.
      Dec 25 15:13: STEP 3 DONE. New default Home (10 rows) + theme published to embx-config, verified. The starting avatar is NOT in the codes: defaultAvatar in local_avatar.dart (headshot-8); told him.
      Dec 25 15:17: he wants the other cat (headshot-16) as starting avatar: changed on lab. NOT in release build 170 (headshot-8). Asked: rebuild the release with it now, or next update.
      Dec 25 16:20: STEP 5 DONE. build-170 'EmbX Dec 25 v1' is Latest (checked), lab-latest still a pre-release. NEXT: step 4 What's new (his OK, then embx-config.json under that exact name), then step 6 testers.
      Dec 25 16:36: he wants the cat avatar in the release too. release = 6e8398c (only the avatar line + STATUS over 1.0.170), build 171 (run 51851555770) started.
      Next: check it, he promotes build-171, then publish the 6 What's new lines he OK'd under its exact name (expected "EmbX Dec 25 v2") in embx-config.json:
      "Movies, shows and Resume start faster, and some old films that wouldn't play now do" / "Cleaner Home: posters without the signs and ratings on top" /
      "New Search page: keys on the left, results beside them" / "New pages for film series and actors, and letters beside your libraries" /
      "Up Next shows other titles you're watching, and asks if you're still there" / "The app now tells us when it crashes (off switch in Support & About), plus other small improvements"
      Everything under step 2 below is history. OPEN, ask each at its step: 3 is Christmas off his Home? 4 are the What's new lines OK (offer a line on old films that now start)?
      5 does he say go for the release? ALSO OPEN: Media3 waits for 1.12 to be final, own round on Opus (recommended, asked twice, not answered; nothing is waiting on it).
      Report #2 in EmbX-reports is fixed since 1.0.166; close it only if he says so.
      1 LAB BUILD 1.0.163: run 51790122826, code f53a0cb78, started 08:10. PASSED Dec 25 08:21, lab-latest points at f53a0cb78 ("EmbX Lab Dec 25 08:11").
      2 OWNER'S TV TEST on the Shield: a Home, every row: film and show posters are clean (no 4K signs, no ratings); they fill in the first
        time, and are there at once when the app is closed and opened again. b Settings > Support & About: one switch, "Send error reports";
        no Diagnostics & Logging page. c no timing text in the corner (unless he turned Show Lab readout on himself).
        d play one film and one episode: they start and sound right.
      2 RESULT Dec 25 08:36: a Home clean, OK. b Settings switch shows OFF on his Shield (default is ON, so an old off was kept): asked him to switch it on. c Lab readout ON by him, OK. d FAILED: an old 480p film (640x480, AC3 passthrough) does NOT start on Lab (plays on BK Silo). Dec 25 08:39 readout: first picture 3.69 s, stream 0.59 s, but the first connection closed after 131 KB and the reconnect started at 1307 MB. On screen: 0:00, nothing plays. Needs Opus (player). No error report in EmbX-reports yet (only the Dec 25 setup test, issue 1), because the switch was off. Retry after switching on; then check reports. Not fixed, no go.
      2d CAUSE (read in code Dec 25, Opus; NOT proven on the file, nothing changed): the film looks like an AVI (reader goes 0 MB -> 1307 MB index -> 0 MB; that
        trip is normal, not a resume). Media3 1.10.1's AVI reader (ChunkReader) counts sound pieces only if the file's index marks them as key frames.
        If not, it divides by the byte length, so all sound is timed at about 0 s: clock stays 0:00, "playing" never comes. Fixed in Media3 1.11.0
        (release notes: "AVI: ... files without keyframe flags on audio tracks"). BK uses 1.11, so it plays there.
        build-144 (users' Latest) has the same Media3 1.10.1 and also direct plays AVI, so it is not new in this update.
        SAFETY NET MISSES IT: the buffering watchdog fails a start only with 10 s loaded ahead (bufferingHasWedged); here it is about 0, so it spins on.
        PROPOSED, needs his go: 1 bring the 1.11 AVI fix into our app (patched copy of the AVI reader, not a full Media3 upgrade); 2 a start whose clock
        never leaves 0:00 falls back to the server converting it, and sends a report. Then a new Lab build before the release.
        Dec 25 08:43: after minutes at 0:00 a spinner appeared. The spinner means the player went from "ready" to "waiting for data"; it fits the sound
        running out with the clock still at 0:00, not proven. So it can sit at 0:00 with NO spinner first.
        REPORTS: none came. They are only made for uncaught app errors (crash_report_service.dart); a film that won't play is never reported.
        Fix 2 must add that.
        Dec 25 08:44: the player controls then came up, went away and came up again without him pressing anything. The film never recovered.
        Dec 25 08:44: ended with "Playback stopped and could not be recovered." (playbackStreamLost, from streamStarvedError in playback_manager.dart): the app
        treated the film as a lost stream, reopened it, and gave up. No report arrived for this either.
        Dec 25 08:47 CONFIRMED AVI (his photos, Playback Information): Green Light (1937), tmdb 131457, XviD 640x480 23.976, AC3 2.0, 1.2 GB, 2.1 Mbps, Direct Play.
        The index size (4520 KB, 16 bytes an entry) fits about 83 min with one AC3 frame a piece, so the sound should play cleanly once timed right.
        Still not proven: that its index lacks the key frame marks. This film is the test for fix 1. WAITING FOR HIS GO on fixes 1 and 2 (Opus).
        WHAT BK DOES (read Dec 25, custom cbdd7d8): stock Media3 1.11.0, which has the AVI fix, and it lists avi for direct play, no AVI code of its own. It also has
        PlaybackStartupStallDetector.kt: 20 s without progress while buffering counts as a stall, whatever is loaded ahead. So fixes 1 and 2 copy BK; use 20 s, not 15.
        Dec 25 08:50 he said go, 08:51 he asked to "throw time at it and fix it properly" before the release. NO CODE CHANGED YET, his choice is open:
        A (small) the AVI repair alone: a small wrapper on the AVI reader that marks every sound piece in the index as a key frame, which is what 1.11 does.
        B (big) all of Media3 1.10.1 -> 1.11.0: 45 files use it; EmbxMatroskaExtractor.kt reaches private fields of MatroskaExtractor (changed in 1.11); the sound and
          video outputs changed; 1.11 is on Kotlin 2.2; our FFmpeg sound decoder is jellyfin's 1.9.0+1 (BK builds its own). Everything needs testing again, Dolby Vision,
          Atmos and Fire Stick by his testers.
        SAFETY NET, needed with A or B: Media3's own 10 s stuck check errors with ERROR_CODE_TIMEOUT, which playback_manager takes for a lost connection and reopens the
        same file for 2 min (_reconnectBudget). So the net must catch that error too, not only count 20 s. Sign of a file like this: 16 MB or more loaded, under 1 s ahead.
        Dec 25 08:55 HIS GO: A plus the full safety net, then build; B (Media3 1.11.0) is the NEXT ROUND, today, with its own Lab build. Written, on lab:
        1 AviIndexExtractor.kt marks the sound pieces in an AVI's index, and AVI is asked before MP3 (an AVI with MP3 sound could open as sound only; BK guards it too).
          PROVEN off the TV: the library's own reader timed 60 s of sound at 0.08 s, with the repair 59.97 s; a normal AVI comes out the same.
        2 Clock stuck 20 s with 16 MB loaded and under 1 s of play time: the server converts it. Clock never left the start with 10 s loaded: opened again once, then converted.
          Media3's own stuck error goes the same way. Either sends the report "Playback stuck: <file type>, ...". Pauses, live TV, music and slow loading don't count.
          4K can't be converted (off on the server), so such a 4K file ends in a message instead.
        CHECKED (run 51796202760): 0 code errors; 93 tests pass with all the new ones, 8 fail, the same 8 as in run 51695479196 before this. The 2 Kotlin tests pass off GitHub.
        LAB BUILD started Dec 25 on his go. TEST (Shield): 1 Green Light starts, clock moves, sound and picture together. 2 Skip ahead in it, then Resume it.
        3 One normal film and one episode play as before. 4 Another old .avi if he has one. The safety net can't be tried on the TV: no film is known to set it off now.
        TESTERS: only their normal checks. NEXT ROUND: B, Media3 1.11.0 (Opus). The release waits for 1 to 3.
        LAB 1.0.164 PASSED (run 51797801546, dceed3b). TV Dec 25 09:24, Green Light: stuck again, then played. The SAFETY NET WORKED: stuck at 243 ms with 68 MB loaded, given to
        the server after 20 s, report EmbX-reports #2 arrived. The AVI REPAIR DID NOT FIX THIS FILE: its sound header says sample size 0 and counts 7-byte units (scale 7, rate 24000),
        so Media3 takes each piece for 0.29 ms. A copy with that header gives the same times as his log (2333, 2625, 2916 us). The key frame marks are a second, separate flaw.
        MEDIA3 1.11.0 HAS THE SAME GAP (ChunkReader needs sampleSize != 0), so the upgrade would NOT fix this film, and how BK played it is unknown (its server may convert).
        PROPOSED, needs his go: 1 set the sample size when a header with 0 gives a piece under 2 ms, so pieces are counted from the index (proven on the copy, off the TV);
        2 broken times go to the server after 6 s, not 20 (nothing else looks like it); then one Lab build. DONE, see next lines.
        Dec 25 09:26 HIS GO. On lab (b6d7fc7): AviRepairExtractor.kt (was AviIndexExtractor.kt) mends both flaws, 4 Kotlin tests pass off GitHub; broken times caught after 6 s, any
        other stuck start still 20. CHECKED (run 51799651812): 0 code errors, 44 tests pass, 5 old ones fail as before.
        LAB 1.0.165 STARTED: run 51800031899, code b6d7fc7e2. TEST (Shield): 1 Green Light starts by itself; Playback Information still says Direct Play, sound and
        picture together. 2 Skip ahead in it, stop, Resume. 3 One normal film and one episode as before. 4 Another old .avi if he has one. No new report should arrive for Green Light.
        THEN: B, Media3 1.11.0, own round (Opus). First list what it really changes for Dolby Vision, Atmos and 4K. Then steps 3 to 6 above.
        LAB 1.0.165 PASSED (run 51800031899, b6d7fc7). TV Dec 25 09:44 (report #2, second log) and his video 09:46: Green Light STILL needs the safety net. It now plays by itself about 16 s after
        Play (caught after 6 s, then converted); was 20 s before that. The repair is in the app (checked in the APK) but changed nothing: the same times to the microsecond.
        So the header's sound LENGTH comes out at about 47 s for an 85 min film, whatever the count: most likely it counts pieces and gives the wrong time for one (7/24000 s, not 32 ms).
        PROPOSED, needs his go: when the sound's length is under half the picture's, take one AC-3 (1536) or MP3 (1152 samples) frame a piece if that adds up to the film's length, else spread
        the pieces over the picture's length. Write the header's numbers to the log, so a report shows them. Right on 9 test files off the TV, not on the real file.
        Dec 25 09:50 HIS GO, on lab (eb0efbd). 6 Kotlin tests pass off GitHub. LAB 1.0.166 STARTED: run 51802593687. SAME TEST: Green Light starts by itself, Play Method says
        Direct Play, sound and picture together; skip and Resume in it; a normal film and episode; another .avi if he has one. IF IT STILL SETS OFF THE NET: the new log in report #2 has
        "AviRepairExtractor: Sound: codec, scale, rate, length..." and "Index: ... sound chunks". Neither line there = the repair isn't reached. AGREED LIMIT: this was the last try at the
        repair before the release; if it misses, the safety net covers it and we go on to Media3 1.11.0.
        LAB 1.0.166 PASSED (run 51802593687, eb0efbd). Owner Dec 25 10:19: "seems to play better", video of In the Wake of the Bounty (1933, 480p, AC3 mono): starts in about 2.5 s, no
        stuck report since the build.
        PASS (owner, Dec 25 10:24): Green Light starts by itself, Direct Play; skip and Resume in it; a normal film and episode. THE AVI FAULT IS FIXED; report #2 can be closed.
        STEP 2 IS DONE except the controls jump below. His go: Dec 25 11:08.
        CONTROLS JUMP (same video, "often now"; seen on 1.0.153 too, not from today). Frame by frame: the bar shows in place, the whole bar goes up about 35 px (of 1150) as the spinner leaves,
        then drops back. The spinner itself doesn't move. CAUSE (measured, fits; not proven by a fix): what is drawn over the video goes in a box fitted round it (hybrid view, as in the spinner
        bounce of Dec 23). With the spinner up the box starts at the spinner's top, without it at the shade's top (scrimHeight 324), so for a frame the bar is drawn from the wrong top.
        PROPOSED, needs his go (Opus): one fixed box from the start of loading until the controls hide: the shade's area reaches above the spinner, clear at the top, and is there while loading too.
        Nothing extra once the controls are gone. TEST: Play, ten times, films and episodes; also a skip far ahead (spinner with the controls up).
        CONTROLS JUMP FIX on lab (a834b5a): TvOverlayArea (tv_player_chrome.dart), one area under both the spinner and the controls that reaches above the spinner; gone when both are.
        CHECKED (run 51812296555): 0 code errors, 38 player tests pass, one of them new. LAB 1.0.167 STARTED: run 51813416464. TEST (Shield): 1 Play ten or so films and episodes: the bar comes
        in place, no hop as the spinner goes. 2 Skip far ahead with the controls up: spinner, no hop. 3 Open and close the controls while playing: nothing darker, as before.
        NEXT: B, Media3 1.11.0: list what it changes for Dolby Vision, Atmos and 4K, he decides this release or the next. Then step 3.
        LAB 1.0.167 PASSED (run 51813416464, a834b5a), lab-latest points at it. CONTROLS JUMP: PASS (owner, Dec 25 11:34), all three tests.
        MEDIA3, READ Dec 25 11:40 (release notes and code, nothing changed). 1.11.2 (Dec 15) is the newest final one, 1.12.0-rc02 (Dec 21) is a test version. BK is on 1.11.0.
        1.11 for high-end gear: HDR details read from the video itself in MKV, short sound dips no longer show as buffering, fixed TS files with DTS-HD. Nothing new for Dolby Vision or Atmos on
          TV boxes. IT ALSO BREAKS A RETRY: on a box short of sound memory DTS-HD passthrough can fail to open (DefaultAudioSink.getMinimumRetryBufferSize, issue 3487, still in 1.11.2).
        1.12 fixes that, and adds: Dolby Vision profile 7 falls back to HDR10 (EmbX has its own way), the right decoder for a Dolby Vision profile, Dolby Vision picked over SDR, a jump to the
          wrong place after a failed load, less memory for films. 1.10.2 has nothing for us.
        WORK either way: 3 sound classes need the new AudioSink.configure, our FFmpeg sound decoder must be built for it as BK does, then every film type tested again, testers included.
        RECOMMENDED: not in this release. Skip 1.11, move to 1.12 once it is final, own round (Opus). HIS CHOICE, ask after the jump test.
      3 FRESH QR CODES: his Home has changed since Dec 22. He takes photos of the Export codes (EmbX Lab, Home Sections > Home > Export).
        Decode them as CLAUDE.md says, put rows and theme in default-home.json on embx-config, show him the row list before pushing.
        ASK FIRST: is Christmas off his Home yet? If it's still there, new installs get it until the next Export.
      4 WHAT'S NEW: he OK'd six lines on Dec 25 07:06, before clean posters and error reports. PROPOSED NEW SIX, needs his OK:
        Movies and shows start faster, and so does Resume / Cleaner Home: posters without the signs and ratings on top / New Search page:
        keys on the left, results beside them / New pages for film series and actors, and letters beside your libraries / Up Next shows
        other titles you're watching, and asks if you're still there / The app now tells us when it crashes (off switch in Support &
        About), plus other small improvements
      5 RELEASE on his go: CLAUDE.md, Releasing, steps 1-5. Then save the lines under the new build's exact name in embx-config.json.
      6 His testers install that pre-release, or Lab, and check what he can't: Fire Stick (Home scrolls well, Search opens on A, a big
        collection opens on Sort), Dolby Vision, Atmos, styled subtitles. Users get nothing until he marks it Latest.
      build-161 is out of date: never promote it.
- [ ] LAB 1.0.162 PASSED (run 51781913501, 5f27afe). Owner on the Shield, Dec 25 07:25: episodes left corner "looks better" (keep it), Letterboxd
      Top 500 opens on Sort, Search opens on the mic: all pass. Fire Stick: he can't test it, his testers must (corner, big collection, Search
      opens on the keys). NEXT: final EmbX build on his go, then save What's new under its name, then he promotes it.
- [ ] TV RESULTS FOR LAB 1.0.160 (owner, Shield, Dec 25 morning): small collections pass; first Resume "seems ok"; Home reopened pass;
      Skip Outro moved on to Up Next with On Deck pass. One Battle After Another from the start (photo 07:10): first picture 3.70 s,
      was 7.68 on 1.0.147. "skipped 2.2 (10.6 MB image/png)": fix 1 works and the guess was right. tv 1.4 (0.6 wait), server 0.66, opened 3.0,
      sound eac3 passthrough. Left to win: the TV switch (fix 3) and the server's answer (fix 4). Dolby Vision and Atmos:
      his gear can't show them, so other people's devices must. Styled subtitles: he doesn't know a title to try. Others test later today.
- [ ] ERROR REPORTS + ONE SWITCH (owner's go, Dec 25 07:28), on lab, NOT BUILT. The Diagnostics & Logging page is gone. Support & About has
      "Send error reports" (on by default, everyone; an old "off" is kept). EmbX Lab adds "Show Lab readout", now off by default, and
      the Up Next video switch. The app keeps warnings and errors only; full logging is off for good.
      WAY: app (error_report_sender.dart) -> Cloudflare Worker embx-reports -> private repo Dj3mbe/EmbX-reports, one issue per error with a
      count, builds, devices; opens again if a newer build has it. Worker code is worker.js there. The GitHub key is only in the Worker.
      WORKER LIVE (Dec 25 08:01): /health says reports-1, token true, github true. The key covers EmbX-reports only, Issues, no expiry.
      PROVEN Dec 25 08:07: the owner's test report arrived as issue 1 (closed). The daily check-in reads them (CLAUDE.md).
- [ ] CLEAN POSTERS ON ALL HOME ROWS (owner, Dec 25 07:28: "all of the homescreen art is not the clean style"), on lab, NOT BUILT:
      clean_poster.dart, films and shows on every Home row, one TMDB lookup a title ever (1,500 kept, 4 at once), the server's poster if TMDB
      has none or is down. The 4K/HDR signs and ratings go with the server's posters. Home only; library pages and collections keep
      the server's. CHECKED on GitHub: 0 code errors, nothing newly failing (12 settings tests fail the same without it).
      TEST: first open after the update fills in, the second is instant; Fire Stick scrolls as before; Support & About shows one switch.
- [ ] TWO FOCUS FIXES (owner, Dec 25 06:44), on lab, NOT BUILT: a big collection opened with nothing focused until Down (it waited for a
      button the TV page doesn't have), now it opens on Sort; Search opens on the mic, on the keys where there's no mic (Fire TV) or
      when it opens with words already in it. Tests: 19 pass. TEST: Letterboxd Top 500; Search on the Shield and on a Fire Stick.
      Build-161 doesn't have these, so EmbX needs a new Lab build, then a new release build. Lab build started Dec 25 07:05 (his yes).
      DEFAULT HOME: last updated Dec 22 (rows) and Dec 23 (theme). A new Export is needed only if he changed his Home or colours since.
      It still has the Christmas row third, for every new install. DECIDED: he takes it out himself next week. His Home has changed since Dec 22: one Export once it is final, then update rows and theme.
- [ ] OLD, REPLACED BY THE PLAN ABOVE: EMBX RELEASE BUILT, NOT SENT (owner's yes, Dec 24 23:10): build-161 "EmbX Dec 24 v1", run 51727016279, release = lab = 1a571af, still a
      pre-release. Latest is still build-144. The owner promotes it after his TV test of Lab 1.0.160 (same code):
      https://github.com/Dj3mbe/EmbX/releases/edit/build-161
      WHAT'S NEW, APPROVED by the owner Dec 25 07:06, NOT SAVED yet: the key is the name of the EmbX build that goes out (embx-config.json on
      embx-config), and build-161 is being replaced by a newer one:
      Movies and shows start faster, and so does Resume / New Search page: keys on the left, results beside them / Up Next shows other
      titles you're watching, and asks if you're still there / New pages for film series and actors / Library pages have Recommended and
      Browse, with letters down the right side / The remote's Play button starts the title you're on, plus other small improvements
- [ ] IMPROVEMENTS FOUND (read in code, Dec 24 night, nothing changed, no go):
      1 HIDDEN LIBRARIES still show elsewhere: collection pages, actor pages, More Like This and Search never check them (only Home, the
        calendar, menus and the banner do), so cams can appear there. Sonnet.
      2 Fixes 3 and 4 of the speed report, own round. Opus.
      3 The old progress tests expect 5 s, the app uses 10: fix the 28 tests in test/playback so a real break shows. Sonnet.
      4 About 67 labels in the settings pages are English only (embx_settings_pages.dart). Haiku.
      5 From .task-notes/bk-check-dec24.md, still open: HDR / Dolby Vision on-off in the player, hold to scan with the controls hidden,
        Chapters and Stats inside the player menu.
- [ ] NIGHT ROUND (owner's go, Dec 24 23:10): Lab 1.0.160 passed (run 51725305194, 1a571af), nothing seen on a TV. Duet's speed fixes 1, 2, 5, 6:
      1 a picture of 4 MB or more inside an MKV is skipped by opening the file past it (AttachmentSkip, EarlyStart.kt); fonts are still
        read. Lab line "skipped (x MB type)" names it; no line on One Battle After Another means the 11 MB is something else.
      2 a Resume held for the TV's switch finds its seek points meanwhile (CueIndex.prefetch), one short extra request, MKV direct only.
      5 four first Home rows load at once. 6 the copies lookup waits for the picture.
      HELD BACK, 3 (TV switch on the Play press) and 4 (ask how to play when the page opens): both can touch sound, HDR and DV, so they go in
      a round of their own once 1 and 2 are known good.
      COLLECTION PAGE: Down moves only the focus; the page scrolls only if the titles don't fit (a two-line name). A card that already
      counts more than 60 titles opens the grid straight away.
      CHECKED on GitHub: all Kotlin tests pass (5 new, EarlyStartTest.kt); collection tests pass; 28 old tests in test/playback fail the same
      without this round (they expect a progress report every 5 s, the app sends one every 10). Branches claude/check-speed-round and
      claude/check-speed-baseline were only for this and can go when the owner says.
      TEST in the chat, Dec 25.
- [ ] EPISODES LEFT ON CARDS (owner, Dec 24 23:14): "needs work, I don't like it like this". Mock-ups first, no code
      (media_card.dart _buildWatchedIndicator, show_progress.dart).
      Four new ideas sent Dec 25 (.task-notes/mockups/episodes-left-ideas.png): 1 words under the title (recommended), 2 gold corner,
      3 progress bar, 4 words on the selected card only. HE PICKED 2, in the theme's colour (06:52), DONE on lab (MediaEpisodesLeftCorner);
      if it looks bad on the TV, try 3. TEST: a show you've started: number in the top right corner, clear of 4K signs; Next Up too.
- [ ] SPEED REPORT 2 (Duet, Dec 25 17:00). 1, 2, 3, 4, 5 AND 9 WRITTEN, on lab, not built: see SIX SPEED FIXES at the top. 6, 7, 8, 10 and 11 wait on his go. Menus, show pages, Home, play start, read in today's code
      (42c9990 and later). Replaces what was left of the first SPEED REPORT below: its 1, 2, 5 and 6 are BUILT (NIGHT ROUND); its 3 and 4 are items 7 and 6 here.
      MEASURED (Shield): One Battle After Another 3.70 s (server 0.66, TV ready 1.4, picture data skipped 2.2, opened 3.0), was 7.68; Nocturne from the
      start 2.55; second Resume 3.03; pages 0.79-1.61; saved Home 1.14, first rows 5.22 (before four at once, not timed since); library rows 0.77-0.85, saved 0.11.
      Every saving below is an ESTIMATE. "Proven" means the code plainly does it, not that the time was measured.
      DO FIRST (proven, low risk; one round, medium in all):
      1 THE PAGE GOES GREY AFTER EVERY PLAY. Leaving the player calls load() (detail_action_buttons.dart, reloadOnReturn), which sets the page to loading and
        skips the kept copy because it isn't the first load (item_detail_view_model.dart _load, `kept = firstLoad && ...`), so the grey page shows until the
        server answers. Picking another version in Details does the same. FIX: leave the page up and refresh behind it. Saves about 0.5-1.5 s each time, on every TV;
        more on a Fire Stick, which also builds the page again. Could break: Play staying on the episode just watched, or focus. Small, Sonnet.
        CHECK on the Shield: play anything from its page, press Back: grey for about a second today.
      2 AN EPISODE WAITS FOR THE NEXT ONE. Play asks the server for the NEXT episode's file and waits before it asks for this one (_hydrateEpisodeQueue,
        _truncateQueueIfImmediateNextUnplayable). Films don't. FIX: ask beside the start, and take a missing next episode off the queue when the answer comes.
        Saves about 0.3-0.7 s on every episode but a season's last. Could break: autoplay into a next episode with no file. Same on all TVs. Small, Opus (player).
      3 EPISODE PICTURES ARE FULL SIZE. On any 1080p or 4K screen a card about 360 pixels wide (433 on Extra Large) downloads TMDB's original (_askStills), weak sticks
        too, where only two pictures load at once (reducedImageRequestSlots). FIX: TMDB's 300 size on the reduced tier. TMDB lists no size for stills between 300
        and original, so the Shield keeps the original. Also: Continue Watching asks for 1280 wide art for the same size of card; 780 covers it on a 1080p screen
        (clean_card_art.dart). Fire Stick: a season's pictures fill in sooner, how much is a guess. Shield: hardly anything. Could break: slightly softer stills on sticks. Tiny, Sonnet.
      4 CLEAN BACKGROUNDS ARE ASKED FOR AGAIN AFTER EVERY RESTART. Posters and card art are kept on the device, the backdrop, logo and score are not
        (clean_backdrop_service.dart, _answered is memory only), and a page shows no background until the answer is in. FIX: keep them as clean_poster.dart does.
        Saves about 0.2-0.5 s the first time a title is rested on or opened after a restart. All TVs. Could break: art TMDB changed shows late (give it 30 days). Small, Sonnet.
      5 THE BROWSE GRID IS EMPTY ON THE FIRST OPEN AFTER A RESTART. The first screen is saved on the device for Collections only
        (library_browse_view_model.dart, `if (!canSort)`; the store holds one list). FIX: save it for each library. Saves about 1-2 s, once per library and restart.
        Could break: a new title moves the grid as the answer lands; focus must hold, as it already does within a session. Small, Sonnet.
      NEXT (own round):
      6 ASK HOW TO PLAY WHEN THE PAGE OPENS (old 4). The answer is there at the press, so the TV switch starts at once too. Saves the whole server step: 0.66 s measured on
        One Battle After Another, 1.75 on the slow evening. One more request per page. Could break: a wrong version, audio or subtitle if it isn't asked again after a
        change; also after 5 minutes. The TV switch, its wait and the sound's order stay as they are. Medium, Opus.
      7 TV SWITCH ON THE PLAY PRESS (old 3). NOT WITH 6: both save the same 0.66 s, and this one starts the switch before the server has said yes. Risk: passthrough, HDR, a TV
        left in the wrong mode. DROP IT if 6 works. Medium, Opus.
      8 A LONG SHOW'S EPISODES. The row stays empty until every episode of every season is in (loadAllSeriesEpisodes), and a page opened again asks for all of them once
        more. FIX: the season up next first, the rest behind it. Nothing on short shows; a second or more on ones with hundreds, a GUESS, no Lab line times it. More on a Fire
        Stick (reads the whole list). Could break: season tabs, gaps, newest first. Medium, Opus.
      9 HOME'S SAVED COPY LASTS 3 DAYS (home_row_cache_store.dart _maxAge). After that Home starts empty: about 5 s instead of 1. FIX: 14 days. Only for people away over 3
        days. Could break: old titles show for the few seconds until the refresh. Tiny, Haiku.
      HIS CHOICE:
      10 GET A TITLE READY WHILE ITS CARD IS RESTED ON (half a second). Pages open 0.5-1 s sooner. 1 more request per film rested on, 3 per show, on his friend's server.
        Best feel in menus after 1, but the only one that adds steady load. Medium, Opus.
      11 THE SPLASH IS LONGER THAN THE WAIT: the video is 4 s, saved Home is ready at 1.14 s on the Shield (counted from the app's own start). Ending it early
        saves up to about 2-3 s per start. It is a look choice, and BK plays the same 4 s. Tiny.
      LOOKED AT, NOTHING WORTH DOING: moving on Home (a move redraws no whole page; the Dec 22 audit says the same), the top bar and Settings (nothing waits on the
        server, only 0.15-0.2 s fades), search (films and shows first, 0.5 s), Home's first four rows. The whole of Home redraws as new clean posters come in, but only
        the first time a title is ever seen. None of this was timed on a TV today, so held-down scrolling on a stick is still unknown.
      NOT PROPOSED: opening the film during the TV switch (perhaps 0.8 s; the last try opened the sound twice and was undone), a smaller start cushion (may stall),
        longer server connections (maybe 0.1-0.3 s; a dropped one can hang for many seconds).
      NO FIRE STICK HERE: Settings > General > Performance > Reduced, then restart, puts the Shield on a weak stick's picture path (32 MB, 1280 backdrops, stills in 3). It
        shows that 3 works and how soft it looks, NOT how fast a stick is. The seconds saved on a stick can only come from a tester's.
      None adds buffering. 1-5 together: medium. 6, 8 and 10 each use a lot of usage. SUGGESTED FIRST BUILD: 1-5 and 9; then 6 alone, so a change in sound is easy to trace.
- [ ] SPEED REPORT (Duet, Dec 24 night). 1, 2, 5 and 6 BUILT (NIGHT ROUND, above); 3 and 4 not, see SPEED REPORT 2, just above.
      MOVIE START. The 7.68 s photo is Lab 1.0.147. The early start (4cbe90b, 200bd14) came after it, in 1.0.153 and every Lab since; it covers
      4K direct MKV from the start and on Resume. MEASURED on 1.0.153: from the start 5.7 -> 2.55 s, a second Resume 3.03 s, a first Resume 11.59 s.
      This film not timed again. ESTIMATE now: about 6 s (the 5.4-7.0 s trip to the end of the file no longer holds the picture).
      DID WE MAKE IT SLOWER? No, not in the start code: from the fast Dune test (4.8 s, Dec 20, 0294ebf) to 1.0.147 (6b9b1cb) nothing was added
      before the picture. What differs is the film and the server: 1.75 s until the stream (0.5-0.8 on Dec 20) and 11 MB in front of the film.
      In 1.0.147 a page's own searches also went ahead of Play; since 8cf7b34 (1.0.153) they wait behind it.
      STEPS STILL ONE AFTER ANOTHER (code): server's answer 1.75, then the TV switch to 2.9, then the 11 MB to 5.2, then the picture.
      HOME. Job 2's fixes 1-4 are all in the code, plus a-c (5899453, in 1.0.153). MEASURED: saved rows 1.14 s; first rows 9.79 -> 5.22 s
      (1.0.139), not timed since. 5.22 is the quiet refresh behind the saved Home. Default Home, warm: 4 rows + Continue Watching + Next Up up
      front, about 7 requests (was about 25 plus 3). New since: a collection row checks titles it hasn't seen against a hidden library (a3be5e8), once.
      FIXES, savings are estimates:
      1 SKIP WHAT SITS IN FRONT OF THE FILM (EmbxMatroskaExtractor binaryElement reads it all to throw it away): about 2 s on this film, nothing on
        most. GUESS: it is attached pictures; fonts must still be read. Lab line first, naming it. Risk medium-low: styled subtitles. Opus, medium.
      2 FIRST RESUME: read the seek points on their own connection while the TV switches, not after. 1-2.5 s, only a file's first Resume. The player
        still waits, so sound isn't opened early. One more short request. Risk low-medium: jumps right after a start. Opus, medium.
      3 TV SWITCH ON THE PLAY PRESS, beside the server's answer (the page knows the frame rate). About 1 s whenever the TV switches. The settle wait
        stays whole. Risk medium: passthrough, HDR/DV, TV left in the wrong mode if the start is refused. Opus, medium.
      4 ASK HOW TO PLAY WHEN THE PAGE OPENS, not on Play. 0.5-1 s on every start, less with 3 in. One more request per page opened. Risk
        medium: must be asked again after a version, audio or subtitle change. Opus, medium.
      5 HOME: 4 first rows at once, not 3 (home_view_model.dart mapBounded): the fourth waits for a free place today. Up to 1-2 s off the refresh,
        nothing off what shows first. Same number of requests, one more at a time. Risk low. Sonnet, tiny.
      6 THE COPIES LOOKUP (video_player_screen.dart _loadVersionsForCurrentItem) goes out 3 s after Play even with no picture yet: wait for the
        picture. Saving small, unknown; only slow starts. Risk low: Version fills in later. Sonnet, tiny.
      None adds buffering; all fine on a weak Fire Stick. NOT proposed: a smaller start cushion, loading the film during the TV switch.
      TEST on Lab 1.0.158 or newer: a this film from its beginning, photo of the corner once it plays. b close EmbX, open it, photo of
      "Start:", "Home rows:" and "Charts:" once Home has settled.
- [ ] COLLECTION PAGE FIT AND NO SPINNER (owner, Dec 24 night), on lab, NOT BUILT, not on a TV. The page shows its art and header while
      the films load, no spinner (owner: "We can try it", may switch back). Hero is 500 px tall (BK: 612), overview 2 lines, so the
      films' titles and years fit under it. TEST: open a small collection: no spinner, focus lands on Play, posters, titles and years
      all on screen. A huge list still opens as the grid.
      ASK: does "fix the background" in the owner's photos mean only this cut-off row, or the artwork too?
      Lab 1.0.158 (run 51712837307, f446397) passed. Owner's TV tests: trailer list 5, 6 (person), 10, 11, 12 pass; rest untested.
      Lab 1.0.159 (run 51719361268, 7ee23eb) passed. Owner Dec 24 23:06: Down still moved the page (fixed in the night round).
      Correction: the header shows at once; its artwork still comes after the films.
- [ ] FOUR CHANGES ON LAB (Duet, owner's "Yes, write all four" Dec 24 21:53), NOT BUILT, nothing seen on a TV. One commit each.
      1 CAMS OFF HOME ROWS (row_data_source.dart _withoutHiddenCopies): rows made from a server collection leave out titles from a
        library that's hidden under Top bar. One small request per hidden library and row, kept a day and shared with the chart rows;
        none with nothing hidden. A film's HD copy stays if the collection has it. Continue Watching is left alone. The row's
        paging counts the server's list now, so nothing is skipped or shown twice.
        STILL OPEN (read in code): genre and playlist rows added to Home, a favorites row past its first 15, and Since You Watched
        when its source is "server" (default is local) don't check hidden libraries.
      2 CLEAN POSTERS on Trending TV (Weekly) and Trending Movies (Weekly) only (tmdbPosterKey, home_row_card_image.dart). The path comes
        with TMDB's list, so no lookup. w185 on 1080p, w342 on 4K. Emby's poster if TMDB has none or can't be reached.
      3 PERSON PAGE (item_detail_view_model.dart _loadFilmography): films and shows first, then up to 300 episodes without casts.
        Guest Appearances has no count when there are more. Phones as before.
      4 COLLECTIONS LIST has no letters (canPickLetter); it keeps the server's order.
      CHECKED on GitHub (run 51714466005, 7dab4e8): 0 code errors, 1,928 tests pass, 30 fail, the same 30 that fail on lab without this.
      TEST (Shield, then Fire Stick), with the Cams library hidden: 1 Trending Movies and the other collection rows: no cams. Hold Right
      to the end: no film twice. 2 the two Weekly rows: clean posters. 3 Trending Shows and Trending Movies below them: posters with
      the 4K signs and ratings, also for a title that is in a Weekly row too. 4 a director or a talk-show host: opens fast, All has
      films and shows, Guest Appearances opens. 5 the Collections list: no letters. Movies by title still has them.
      6 Fire Stick: 1, 2 and 4, no slower than before.
- [ ] TRAILER SPINNER, on lab, NOT BUILT (Dec 24): it now takes its size and stroke from Settings' Loading Animation size, as the
      movie spinner does (medium 77 by default). TEST: play a trailer: spinner the same size as before a movie.
      DECIDED (owner, Dec 24): Up Next and Skip countdown rings stay as they are; the trailer keeps following the size setting.
      DECIDED (owner, Dec 24): admin, episode browser, external player and photo player spinners stay as they are.
- [ ] LAB BUILD 1.0.157 PASSED (checked Dec 24, run 51704912654, commit 032ece15f: build success, lab-latest pre-release updated to 032ece15f). Started Dec 24 20:52, NOT yet tested on a TV. Carries everything marked
      "on lab, not built" below. First build since leaving the fork network, so it also proves the secrets. Test list given in the chat.
- [ ] COLLECTION PAGE, PERSON PAGE, LIBRARY LETTERS (Duet, owner's "Build all three" Dec 24 20:44, mock-ups approved), on lab, NOT BUILT
      (pushed after Lab build 1.0.157 started, so that build doesn't have it),
      nothing seen on a TV and not tried on the real server. One commit each. TV only; phones and Kids Mode keep their pages.
      Collection (collection_screen.dart, collection_view_model.dart): 30 films or fewer get BK's page, oldest first; bigger lists keep the
        grid and its sort. Cards, See all and Explore all all open it. Two requests at once, never more than 61 titles read. Play or
        Continue starts the next unwatched film; Back from the player lands on that film's page first.
      Person (embx_person_content.dart): portrait, biography (OK opens it all), All / Movies / Shows / Guest with counts, Favorite, grid.
        It has no sort or display buttons; the saved sort still counts. Phones keep the old page.
      Library: sorted by title, BK's letters in the right margin (library_letter_rail.dart). A letter asks Emby for its titles only
        (NameStartsWith on the sort name, # is NameLessThan=A). They replace the row of letters on a TV. Empty lists say why, with Clear filters.
      TEST (Shield, then Fire Stick): 1 open a film series from a card: picture, "8 films", years, watched count, films oldest first.
      2 Play or Continue starts the next unwatched film. 3 the same series from See all on Home and Explore all on a movie: same page.
      4 a huge list (Letterboxd Top 500): the grid, as before. 5 an actor from a movie's cast: portrait, OK on the biography opens it,
      Back closes it. 6 Movies, Shows, then a title and Back: same spot. 7 Movies > Browse by title: Right from the last poster to the
      letters, OK on M, then All. 8 a filter that matches nothing: the message, Clear filters brings the list back. 9 Fire Stick: 1, 5, 7.
- [ ] LIBRARY TITLE UNDER THE BUTTONS (owner's photo, Dec 24 20:30, Harry Potter and the Half-Blood Prince): on Recommended a two-line title
      at 88 px runs under Recommended / Browse (info_area.dart, library_screen.dart _pageButtonsExtent). DONE on lab (owner's yes 20:40), NOT
      BUILT: two-line titles at 56 px on library pages only (HeroTitle); one line and Home stay. TEST: Movies and TV Shows, move to a
      long title: clear of the buttons; a short one is full size; the rows don't move. Same on the Fire Stick.
- [ ] TWO SETTINGS FIXES (owner's yes, Dec 24 20:20), on lab, NOT BUILT: Change Avatar is at the top of Appearance on a TV (phones keep it
      in Account & Server); Advanced's "Segments & Next Up" is "Skip Button & Next Up". TEST: open both, pick an avatar, Back works.
- [ ] OLD NAME OUT OF THE CODE (owner, Dec 24 18:59: "remove Moonfin everywhere"), 3f604e8 on lab, NOT BUILT, not on a TV. 1,366 files.
      Now: package:embx, embx_design, packages/embx_native_video, Kotlin com.bingekings.embx.androidtv / .nativevideo, libembx_dovi.so.
      PULL FIRST: any chat with older files must reset to lab, every import line changed.
      CHECKED on GitHub on side branches, nothing published: the release APK compiles, the Dolby Vision library and its Kotlin names
      match, all Kotlin tests pass, analyze 0 errors, no app test newly failing against lab before it (about 140 old ones still fail).
      LEFT ON PURPOSE, never on screen: LICENSE and README credit (GPL needs them); names saved on the TV (settings values, folders,
      image cache, notification channels, moonfin:// links), or settings and saved pictures would reset; the server plugin's paths
      and fields (/Moonfin/...). The plugin isn't on the server, so that code could go in its own round (cleanup Round 6, high risk).
      Branches main, rename-check and rename-compile: deleted by the owner, checked Dec 24 20:40. Git history still holds the old project
      (7,844 commits). Owner wants it cleaned: one fresh start, only after the next Lab build passes and Duet is done, private backup
      first, old releases sorted, every chat re-clones. Needs his go.
      TV TESTS for the next Lab build: 1 it updates over the old Lab and is still signed in, Home and colours as before. 2 a Dolby
      Vision and an Atmos title play with the TV's DV and Atmos signs. 3 subtitles show, also styled ones. 4 a trailer plays. 5 a tile
      on the Android TV home screen opens the right title (old tiles may do nothing until EmbX has been opened once). 6 Fire Stick: 1, 2.
- [ ] UP NEXT: ON DECK + STILL WATCHING (owner's yes Dec 24 6:09 PM), 95da132 on lab, analyze passed (run 51688049965, 0 errors),
      NOT built, not on a TV. TV only (phones and Kids Mode keep the card and the old popup).
      On Deck: up to 12 titles from Home's Continue Watching (and Next Up, if Home has it as its own row), already in memory, this
      show left out, only titles with a picture (Home's clean TMDB one, else the server's backdrop; no lookup from the player).
      Emby is asked (Resume + Next Up) only when Home has no list, and only once Up Next is on screen. On the Finished screen too.
      OK leaves the player as Exit Playback does, then plays the title; Back lands on its page.
      Still Watching: after the countdown has started 3 episodes in a row with no press, Up Next opens with no ring and waits
      (picture 2). Play/Pause, a skip or seek, Play Next Up, or the player's Up Next button start the count over. Default is now
      3 episodes (was Off) for anyone who never changed it; phones keep the old popup, now on by default too.
      Tests: the 4 related files on a side branch: 58 pass; 7 in remote_player_navigation_test fail the same way on lab without
      this commit (a timer left running), so they were already failing.
      TEST (Shield, then Fire Stick): 1 episode with a next one: On Deck row under the video box, no show you're watching in it.
      2 Down from Auto-play reaches the row, Right moves along and the row scrolls, Up goes back. 3 OK on a card: leaves and plays
      it; Back lands on its page. 4 last episode or a movie to the end: Finished with the row; Down from Exit reaches it.
      5 let 3 episodes play on by themselves (Auto-play on): the 4th Up Next has no ring and waits. 6 press Play Next Up there:
      next Up Next has the ring again. 7 Fire Stick: Up Next opens as fast as before, cards load.
- [ ] SPINNER, ON LAB, NOT BUILT (owner's go Dec 24 18:30, Opus). EmbxSpinner is BK's (Compose Material 3) in place of the
      Comet: solid arc, three turns in 6 s, a quarter-turn kick every 1.5 s, 10% to 87% long. The player had two spinners in
      a row, "starting" (which dimmed the screen) and "buffering"; now one (PlayerSpinnerGate), from the start to the first
      picture, shown after 0.5 s and for at least 0.5 s, no dim, as BK (PlayerSpinnerVisibility.kt).
      TV TESTS for the next Lab build: 1 Play something: one spinner, no restart, gone with the picture. 2 Next episode: same.
      3 Skip far ahead: a short wait shows none. 4 Wi-Fi stall or a big 4K file: it comes and goes without flashing.
      5 Controls up while loading (Gremlins): the spinner doesn't start over. 6 Fire Stick: 1 and 3.
      The gap while the TV changes refresh rate stays; that is the TV going black.
      CHECKED on GitHub (run 51687063302, 882f64a): analyze 0 errors, all spinner tests pass. Nothing seen on a TV. Also seen:
      playback_tab_title_test.dart 5 fail, they still expect the old app name (from the rename, not this change).
- [ ] ON HOLD (owner, Dec 24 18:26): app defaults and sign-in. Plan given, nothing started; don't start without his go.
      Defaults: default-home.json carries only rows, styles, merge, theme; library pages and other settings are missing. Plan: a
      layer under the viewer's own choices (own, then owner's, then built in), published from an "EmbX Defaults" page in Lab
      to a small separate Worker, a copy inside the APK. Never sent: sound, HDR, quality, passwords, account, avatar.
      Sign-in: Emby servers have no code sign-in. Emby Connect has a PIN: POST connect.emby.media/service/pin {deviceId}, GET it
      with deviceId and pin every 3 s until IsConfirmed, POST pin/authenticate gives UserId and AccessToken (read in Emby's own
      web app, Dec 24; not tried with an account). It needs the person's Connect email on their server user. Plan: invite code
      typed once in place of the address (address kept in the Worker), then username and password, or the PIN.
      UNANSWERED: do viewers have Emby Connect; invite code or automatic address; mock-up changes; one Lab build or two.
- [x] LEFT THE FORK NETWORK (owner, Dec 24 ~17:46; checked 18:01: fork=false, 5 branches, 13 releases with APKs, install link to
      build-144, 3 workflows active). Secrets: owner to check the names; the next build proves them.
- [ ] SHIELD RESULTS, Lab build with the Play button (owner, Dec 24 17:15): 1-7 PASS. GO'D 17:19, ON LAB, NOT BUILT (with the player's Info panel: show name, year, synopsis):
      8 no "5 left" in the merged Continue Watching / Next Up row (HomeShowCounts._upNext wants rowType nextUp);
      9 after a voice search, Back from the results should go to the mic; Down from the "clear" key should go to Clear all.
      10 (the word Moonfin) not reported. Fire Stick not run.
- [ ] PLAY BUTTON (BK's; owner "build it" Dec 24 16:31): the remote's Play / Play-Pause starts the focused movie or episode on Home,
      library Recommended rows and library grids (card_play_key.dart, LockedFocusRow.onItemKey). Series, box sets, collections:
      nothing. Back from the player lands on the title's page, as "play on select" does. Nothing seen on a TV.
      LAB BUILD STARTED Dec 24 (owner, 16:31) with this and the four small fixes below.
- [ ] LAB 1.0.155 BUILT AND PASSED (run 51618811842, 15ff69c), on lab-latest. No x86_64 left in the APK (listed: arm64 and armv7 only).
      SHIELD RESULTS (owner, Dec 24 11:21). PASS: 1 splash "much better", 3 Back lands on Home's first card, 4 page says English, 6, 7, 9.
      2 NOT TESTABLE AS WRITTEN: the EmbX show page has no top bar (photo, Young Sheldon; showNavigationChrome is off for it). The same
        fault is reached from a library: Movies, then Search, up to the top bar, Down. PASS, tested that way (owner, 11:29). 11 (the word Moonfin) still to look at. Fire Stick 12-15 parked.
- [ ] FOUR SMALL FIXES, ON LAB, NOT BUILT (owner's go Dec 24 11:31; build only when he says so, he is testing search focus first):
      Clear all beside "Recent searches" (Right from the end of the first line reaches it, SearchRecentWrap); no "Default" in the
      player's audio and subtitle lists (withoutDefaultMark, track_choices.dart; subtitles go'd Dec 24 16:16); Next Up cards say "5 left"; after voice the mic holds focus until
      the results are in, or straight to All when they already are.
- [ ] SEARCH LAYOUT, IN LAB 1.0.155 (Opus chat, Dec 24; mock-up 6 approved). One commit, "Search on a TV: ...", so it can be
      reverted alone. TV only; phone and desktop search keep their page. Nothing seen on a TV.
      Left: field, mic, a-z 0-9 keys (search_key_grid.dart, one focus stop), recent searches with Clear all last. Right: results,
      or this week's Trending movies / shows (RowDataSource.loadTrending, TMDB charts kept 24 h and shared with Home's weekly rows).
      OK on the field still opens the full keyboard (accents, other alphabets). Back from the results goes to the keys, then Home.
      After speaking, focus goes to the results. One request per pause in typing, as before. Lab line "Search: trending".
      CHECKED on GitHub: search_screen_tv_test.dart opens the whole page at 1920x1080 and walks keys, trending, tabs, cards, Back.
      The two new texts are English in every language, as Recent searches is in German.
      TV TESTS for the next Lab build, both rounds (Fire Stick last):
      1 Splash: smooth, no flash at the start or end. 2 Show page > Search > Down moves. 3 Movies, TV Shows, Search, then Back: Home.
      4 Tulsa King S3E1 4K says English. 5 A started show says "5 left". 6 Long Resume label shows whole; nothing scrolls sideways.
      7 Search: type two letters, results change beside the keys; Right to them, Left back. 8 Search empty: Trending rows open.
      9 OK on the search field opens the full keyboard. 10 Mic: results take focus. 11 Fire Stick: 1, 7, and the parked 154 tests.
- [ ] FIX ROUND, IN LAB 1.0.155 (Opus chat, Dec 24; owner's "yes to all" 9:36). Analyze passed; Kotlin is only
      checked by the build. Nothing seen on a TV. No Lab build unless the owner says so. One commit each:
      1 Down from the top bar only goes to a Play button on the page being shown (NavigationLayout.detailsPlayButtonFor).
      2 Top bar pages sit straight on Home, as BK's Search does (navigateTopLevel, TV only): Back goes Home. So Back from Search
        opened over a show page goes Home too, not to the show.
      3 Show page names the audio AND subtitles that will play (detail_track_highlight.dart), not the file's default flag.
      4 Errors from Flutter's image service are no longer saved as crashes (main.dart).
      5 "5 left" on shows; season cards keep the bare number. Text reused from an unused translated one (episodesLeft).
      6 MarqueeText deleted, every caller ends in "..."; Play/Resume may be 350 px wide on EmbX (was 204).
      7 Splash in a SurfaceView (StartupSplashVideo.kt). WATCH: flash at the start or end, on both TVs.
      8 93 test files for removed features deleted (and 2 for scrolling text); 6 others in that list test live features and were mended instead.
        Still failing, old expectations, not from this round: builtin_theme_looks 6, classic_home_info 2,
        playback_manager_stale_session 3 (volume reports), live_stream_release 1.
      9 pickFirsts names the two arm paths; check the APK for lib/x86_64 after the build.
      Fire Stick tests parked (owner can't test for at least 4 h from 9:36).
- [ ] VIDEO IMG_0951 (owner, Dec 24 9:25, Mentalist S2E6 1080p Resume, readout off): spinner 1.0-1.5 s, gone until 3.0 s,
      back until about 5 s, then picture. No up-and-down movement measured (handheld, ring only). The gap is most likely
      the TV's refresh rate switch (not proven); check asked: same play with Refresh Rate Switching off.
      CONFIRMED by owner 9:33: with Match Content Frame Rate disabled the gap is gone. Normal; default stays Scale on TV.
- [ ] MOONFIN NAME GONE FROM SCREENS, ON LAB, NOT BUILT (Duet, Dec 24, b1d4015, analyze passed). Translations in 67 languages,
      theme name EmbX, colour "Cyan" (owner's pick), diagnostic report title, "doesn't take reports" message, cast names,
      fallback titles, downloads folder, log tags, user agents, Moonbase wording. New embx:// links; moonfin:// still opens.
      Kept: saved keys, /Moonfin/ server paths, LICENSE, README credit. Owner's server has NO plugin at all (owner, Dec 24).
      Internal rename skipped. Owner, Dec 24: "we dont want anything from moonfin at all anymore".
      Dec 24 8:44: unused Moonbase texts and the Moonfin theme catalog deleted (owner's go, 919d8a0). Lab build started.
      List: .task-notes/moonfin-audit.md. TV tests in the Duet thread.
      LEAVE FORK NETWORK: owner will click it after the next release. All 13 releases backed up, SHA-256 checked:
      project files embx-release-backup/ (README there has the steps and the fallback).
      Also (not yet go'd): a failed picture should not be saved as "Last crash" (8:14 AM, Images/Primary 500).
- [ ] TEST RESULTS, Lab 1.0.153 (Shield, owner, Dec 24 8:04 AM). Fire Stick 13-16 not run yet; 7 not reported.
      PASS: 6, 8, 11. 1: sees no change. 4: skips, spinner 1-2 s. 5: Down shows Skip Intro unfocused (as built, as BK).
      3: Resume 11.59 s then 3.03 s (saved jump points used). First: TV step 4.2 s, 3.5 s wait at the resume spot.
      10: pages 0.79-1.61 s. Start from the beginning (8:09): picture at 2.55 s, was 5.7; passthrough eac3.
      SPINNER still moves up and down on 1.0.153, which already has the clip fix (27ea387). Cause not known; video asked.
      8:12: start times vary (a Tulsa King episode, no lines sent). Bounce is not every time. Owner to try it with the
      Lab readout off (also asks if the readout causes it: not proven either way).
      2: odd trail on the spinner (no picture of it received). 9: Gremlins, controls jump slightly sometimes, spinner
      stops and starts again; video asked for.
      BUG A: Search opened over a show page, Down from the top bar does nothing. Read in code, not reproduced: the show
      page's Play button stays in focusDetailsPlayButtonNotifier and top_toolbar focuses that hidden button.
      BUG B (12): Back walks every top tab visited; navigateTopLevel pushes. BK gets to Home in a few presses.
      BUG C: Tulsa King S3E1 4K page says Audio German, plays English.
      OWNER'S GO: splash SurfaceView (Opus), delete old tests for removed features. NOT decided: search layout
      (recommended: build it), episodes left (recommended: B). Fixes A-C proposed, waiting on go. No build.
- [ ] OVERNIGHT REPORT (Dec 23, 11:30 PM; reports and mock-ups only, no app code changed, no build). LAB 1.0.152 BUILD PASSED
      (run 51508019586, e4d29d5), on lab-latest, NOT on a TV. Latest is still build-144; build-149 stays unpromoted.
- [x] START TIME, both parts BUILT (in Lab since 1.0.153) and passed on the Shield; what is left is in SPEED REPORT, top. Nocturne S1E9 4K direct, picture at 5.7 s.
      Read in code (media3 1.10.1 MatroskaExtractor, our MoonfinMatroskaExtractor keeps its default flags): an MKV keeps its
      list of jump points ("Cues") near the end. At the first Cluster the reader leaves, reads the Cues, then opens the start again
      (maybeSeekForCues), one connection at a time (ProgressiveMediaPeriod.load). Nothing plays until it is back.
      From the Lab lines: left the start 2.0, data again 4.6, so 2.6 s. Of that 1.6 is waiting for the end of the file, 0.8 reading
      it, 0.2 the trip back. Reopening the start took 0.2 at most, so a new connection is cheap; the end is slow to arrive.
      One Battle After Another shows the same trip (5.4-7.0 s).
      Guess: the friend's storage is slow to reach the end of a big file (test: play the same episode twice, compare the wait).
      BK does NOT avoid it: SafeAssMatroskaExtractor passes flags 0 and media3 1.11 makes the same trip. BK differs in a 0.5 s start
      cushion (ours is media3's 1.0) and 4 MB pieces fetched four at a time (ParallelRange.kt); neither removes the wait.
      PART 1, starts from the beginning (next episode too): the start keeps loading while a second connection reads the Cues.
        MKV direct play at position 0 only. FLAG_DISABLE_SEEK_FOR_CUES on the extractor; take the Cues position from the SeekHead;
        small Cues parser; one SeekMap that says seekable from the start and answers from the Cues once they're in.
        The stock Unseekable map must not reach the player: it sends any seek to 0 (ProgressiveMediaPeriod.seekToUs).
        A jump past what is loaded waits for the Cues; if they fail, re-prepare at that spot the way it works today.
        Expected: about 2.6 s off, picture near 3.1 s. Estimate, not measured.
      PART 2, Resume: needs the Cues first, so keep them on the device after a file's first read (keyed by media source id and
        file size, newest 50) and skip the trip next time. Expected about 2.5 s off a second start; the first is as today.
      RISK: medium-low. Sound and picture data, decoders, the TV switch hold and the start cushion are untouched, so passthrough,
        HDR and Dolby Vision should be the same; still test all three. Real risk: jumps in the first 2-3 s (Skip Intro at 0:00).
        One more short request to Emby per first start.
      NOT proposed: a smaller start cushion (may stall right after the start), loading during the TV switch hold (that hold
        protects passthrough), BK's four-at-a-time download (more load on the server, wait stays).
- [ ] SPLASH STUTTERS (owner, Dec 23 11:31 and 11:34 PM: "this isn't very smooth any more" was the whole startup sequence; "the rays are
      not the issue, it's that they are glitchy and pause"). CAUSE FOUND, FIX PROPOSED, waiting on go (Opus, small).
      PROVEN: the video files are smooth. Measured frame by frame, the rays turn a steady 0.3 degrees every tenth of a second in both
      copies, no repeated frames between 0.15 and 3.96 s, same as BK's file.
      PROVEN: EmbX draws it in a TextureView (StartupSplashVideo.kt:81), where every frame needs the app's main thread. Flutter 3.47.9
      runs all of the app's own code on that same thread (engine settings.h: merged_platform_ui_thread = kEnabled). So whenever
      start-up is busy (sign-in, building Home, reading saved rows) the rays stop, then jump. BK plays it in a SurfaceView
      (StartupSplashVideo.kt), which the box shows by itself without the main thread.
      GUESS: that nothing else adds to it. It would also explain "any more": start-up does more work now.
      FIX: SurfaceView above Flutter's surface (setZOrderMediaOverlay), as BK. At the end take the video away and fade only the dark
      cover, since a SurfaceView can't fade well on older boxes; the video already ends in black.
      RISK low: only the splash. Check on both TVs: no flash at the start or end, sign-in screen shows after it, Fire Stick picture clean.
      The ray mock-ups (.task-notes/splash-rays/side-by-side.jpg) answered the wrong question; kept in case he wants a new look.
- [x] NIGHT JOB 3, HOME LOAD (Dec 23, report only). a-c below are BUILT (5899453, in Lab since 1.0.153). The HOME LOAD item in Next is mostly DONE in code: first 4 rows up front and
      the rest within two screens (home_view_model.dart:114, 533), chart matches kept 24 h (library_match_store.dart), one shared
      Since you watched list kept 4 h, no plugin order call (plugin_sync_service.dart:1141). First rows were 9.79 s, last 5.22 s.
      COUNT now, default Home, account with N hidden movie/TV libraries (from code): Continue Watching 1, Next Up 1, last 100 played
      episodes 1 (+1 when a show isn't among them), Christmas and Trending Shows 1 each, two TMDB charts 1 + N each (+1 search
      for titles never seen). So 7 + 2N, about 9-11 with one hidden library, plus rows 5-7 as they come near the screen.
      LEFT TO SAVE, best first:
      a A HIDDEN LIBRARY COSTS A SEARCH PER CHART ROW ON EVERY LOAD (row_data_source.dart:2411, _itemIdsInLibraries): remember the
        answer with the 24 h matches. 1 of 2 chart requests gone, for all 7 chart rows. Risk low. Sonnet, small.
      b COMING BACK TO HOME asks 3 requests every time, even when nothing was watched (home_screen.dart:535). Skip it when no play or
        watched mark happened and the last answer is under 5 minutes old. Risk low: another TV's progress shows later. Sonnet, small.
      c /Users/{id} is read up to 3 times at start (getCurrentUser, getUserConfiguration, permittedLibraryIds): share one. Small.
      PROVEN: the counts, from code. GUESS: that provider-id searches are the slow ones; the "Home rows:" Lab line shows it.
- [ ] NIGHT JOB 4, SLOW SHOW PAGES (Dec 23, report only; item_detail_view_model.dart).
      BEFORE THE PAGE SHOWS: the show itself, alone (line 1036). Then together, 1.5 s at most (showWaitCap): seasons, next episode
      (+1 when there is none), ratings, extras, upcoming episode (TMDB), Newest First check. So a page over 5 s means the
      first answer took over 3.5 s, or waited for a free slot. PROVEN from code.
      LIKELY CAUSE (mechanism proven, that it hit those pages is a guess): the app sends 6 front-screen requests at a time
      (configure_server_dio_io.dart). After a page opens, Recommended sends 3-4 heavy searches; with any library hidden, that is 3-4
      FOR EACH shown library of that kind (_searchLibraries), then the 4K/HD copy lookup sends 1 + 2 per copy. None is marked
      background, and leaving the page cancels nothing. So the next show opened waits behind the last one's leftovers. Fits "a few
      over 5 s, then 1.91 / 1.49 / 0.66".
      FIX, waiting on go (Opus, medium):
      1 Mark Recommended, reviews, extras and the copy lookup as background (runAsBackgroundRequests, as Also in already is), and
        stop them when the page closes. The next page then always goes first.
      2 Ask for seasons and the next episode together with the show, not after it. One round trip saved on every show.
      3 Take extras, upcoming episode and Newest First out of the wait: they only add a button or a tile. Watch: a button may
        appear a moment later, which the wait was built to prevent.
      4 With a hidden library, search once and drop the hidden library's titles, instead of once per library.
      Lab line to prove it: "Page: waited x.x s for a slot".
- [ ] NIGHT JOB 5, FIRE STICK (Dec 23, report only). A 1 GB stick already gets the "reduced" tier (device_performance.dart): 32 MB of
      pictures in memory (96 on the Shield), no warming of rows ahead, no inline trailers, no blur on glass. All proven in code; how
      much each one is felt is a guess until timed on the stick.
      COSTS MOST, in order:
      1 FULL-SIZE BACKDROPS. Every card Home rests on loads TMDB's `original` picture (clean_backdrop_service.dart:286; 1920 wide
        when there is one, else up to 4K). Decoded it is about 8 MB, two during a fade: half of the stick's 32 MB, so posters
        get thrown out and decoded again. FIX: TMDB's w1280 on the reduced tier: 3.7 MB each, a much smaller download. The
        Shield keeps full size. A little softer on a big TV. Risk low. Sonnet, small.
      2 GREY LOADING CARDS PULSE (skeleton_shimmer.dart): the whole grid is redrawn as one see-through layer every frame, just when
        the stick is busiest. FIX: hold them still on the reduced tier. Risk none. Haiku/Sonnet, tiny.
      3 WORK LEFT OVER FROM CLOSED PAGES (job 4): Recommended's searches come back and are read and scored on the stick after you left.
        The job 4 fix covers it.
      4 CHAPTER AND CAST PICTURES in the player decode at full size (video_player_screen.dart:10062, 10226), outside the size limit
        every other picture has. FIX: use BoundedNetworkImage. Risk low. Tiny.
      5 APP SIZE: 71.7 MB. The stick uses the 32-bit half; the 64-bit half (25.6 MB) is dead weight there, and 4.4 MB is for PC chips
        (x86_64), which can't even run the app since its main library isn't built for them. FIX: leave x86_64 out of the APK
        (4.4 MB off for everyone, no link change). Splitting 32 and 64 bit would halve it but breaks the one-link rule: no.
      LEAVE: the splash (BK plays the same kind) and the spinner (one small square, cheap since 1.0.151).
- [ ] NIGHT JOBS 6-8, MOCK-UPS (Dec 23), pictures and script in .task-notes/mockups, waiting on the owner's pick:
      6 SEARCH LIKE PLEX: today the keyboard covers the results; new: own key grid on the left, results on the right as you type,
        Trending when nothing is typed. Opus, big. One request per pause in typing, as now.
      7 EPISODES REMAINING IS ALREADY BUILT (38c6656, show_progress.dart, home_show_counts.dart): shows you have started carry a number on
        Home, libraries and search, never on Continue Watching. Choice left: A the number as now, B "5 left", C a line under the title.
      8 EPISODE CARD TEXT: BK is 23 / 21 px at every poster size; EmbX is 21.7 / 21.7 on Standard and 25 / 23.4 on Large
        (minimalist_episode_card.dart titleFontSize). To match: 13.8 / 12.6, date line w500, title 0.92. Haiku/Sonnet, tiny.
- Night jobs 9-14 SKIPPED (owner, Dec 23 11:38 PM): BK check, bug hunt, leftover Moonfin code, old tests, before going public, TV sign-in.
- [ ] OWNER'S GO, Dec 23 11:38 and 11:41 PM: build on lab, one commit each, ONE Lab build at the end, no release. DONE in code so far, NOT built:
      START TIME part 1 (4cbe90b; EarlyStart.kt), SHOW PAGES 1-4 (8cf7b34), HOME LOAD a-c (5899453), FIRE STICK 1 and 2.
      START TIME was run against media3 1.10.1's real extractor with a 70 MB test MKV: same samples, formats and seek points as before;
      jumps before the list is in, a cancelled wait and a failed read all recover. Not on a TV.
      SHOW PAGES as built: requests not sent yet are dropped when the page closes; ones already sent finish behind the next page.
      Newest First stays in the wait for a show set to it, or its rail would flip after opening.
      HOME LOAD c: two of the three account reads are now one; the third is only made with a hidden library and is left as it was.
      FIRE STICK 4 LEFT OUT, the report was wrong: chapter pictures are already asked for at 400 wide and cast at 200 high.
      QUEUED after these: splash version A, Skip Intro 10 s, start time part 2, no x86_64, episode card text, Group by removed, bug hunt,
      old tests. Search mock-ups are done (NIGHT JOBS 6-8).
- [ ] SECOND LIST (owner, Dec 23 11:41 PM), in code, NOT built yet: splash version A (0d750ae; render_video.py in .task-notes/splash-rays makes both
      files; same 4 s, same turn, same shine; the crown no longer lets the rays through while it fades), Skip Intro 10 s (e0dfdc3; new default of
      Auto Hide Skip Button, a TV where it was set to Off by hand stays Off; back with the controls it takes neither OK, Back nor the focus),
      no x86_64 (2bfb707), episode card text (5596769), Group by removed (f57403f, a7e4aa7; it was already hidden on TV, so nothing
      visible changes there; its translated strings are left in lib/l10n), START TIME part 2 (EarlyStart.kt CueStore: cache/seek-points, newest 50,
      named by address, media source id and the file's own sizes instead of asking Emby for the size).
      Part 2 goes a little past the report: Resume now also uses our own reader the first time, or there would be nothing to keep.
      Tested on the bench against media3's own: same samples; with 1.5 s for the end of the file, first Resume 1503 ms (stock 1502), second 3 ms.
- [ ] BUG HUNT (owner's go Dec 23 11:41 PM), fixed in code, NOT built yet:
      1 (4f1474b) Last episode of a season: a few seconds in, the next season joins the queue and the player took that for a new episode. It dropped
        Skip Intro and asked again, forgot a "Watch Intro", and counted one episode extra towards "Still watching".
      2 (4f1474b) Up Next opened with its own button mid-episode, then Exit or Play Now: the episode was marked watched and lost its place. BK keeps it.
        Within the last 30 s or in the credits it still counts as watched.
      3 (4f1474b) A jump inside an intro took Skip Intro away for good; it is back with the controls now, as in BK.
      4 (29baa1a, from tonight's HOME LOAD) a failed Continue Watching refresh after watching was not asked again for 5 minutes; On Now skipped too.
      5 (29baa1a) one failed account check at start lifted the "libraries this account may see" check for the whole session.
      NOT SURE, not touched: coming back to a library after watching asks the watched ticks of every loaded title, 100 at a time (slow on a long scroll);
      if one of those asks fails, those ticks stay old until something else is watched. BK also stops Skip Intro's 10 s while paused; EmbX doesn't.
- [ ] OLD TESTS (owner's go Dec 23 11:41 PM), PARTLY DONE. They can be run now: Actions > Analyze > Run workflow (field `tests`: files, or empty
      for all, about 30-50 min; pushes don't run them). First run ever: 3699 passed, 249 failed, cut off at 25 min; 158 files did not even compile.
      59 files follow the app again. About 99 still don't compile: nearly all test removed things (Silo, Plex, Jellyfin, Seerr, Moonbase games,
      music and audiobook pages, SyncPlay). Updating those means DELETING them: needs the owner's yes. About 100 single checks also still
      expect Moonfin's looks and menus (admin pages, downloads, screensaver, themes, context menu).
- [ ] LAB 1.0.153 (run 51521818374, b154ff0): PASSED Dec 24, on lab-latest. NOT tested on a TV. Holds everything above plus the untested
      1.0.152 items. APK 67.9 MB (was 71.7), arm64 and armv7 complete. One 1.2 MB x86_64
      file is still in it (libc++_shared.so: the pickFirsts line in app/build.gradle.kts wins over the exclude); harmless on TVs. Next build: name
      the two arm paths in pickFirsts instead of `**/`. Not released: users stay on build-144, don't promote build-149.
      WAITING ON THE OWNER: splash stutter fix (BK's way of playing it), search layout pick, episodes-left look, deleting old tests, Tulsa King
      S3E1 4K German sound, corner photo of a show page over 5 s, a 4K movie with no HD copy.
- [ ] RELEASE (owner's go Dec 23 9:30 PM): release = 40db4fa, the code of Lab 1.0.148 (tested), build 1.0.149
      (run 51492075299). NEXT: owner promotes build-149 (CLAUDE.md step 5). Release does not have the three small changes in
      66e4bfc or anything below.
- [ ] TEST RESULTS, Lab 1.0.150 (Shield, owner, Dec 23 10:19 PM). Good: 1-6, 9, 10. Rows 0.77-0.85 s (first visit 2.81),
      saved rows 0.11 s. Fire Stick 1-4 tomorrow. Filters apply when the panel closes, as in BK. PROPOSED, waiting on go:
      A SCREEN BOUNCE while the player loads (video IMG_0930): the whole picture, buttons and bar too, moves about 28 px
        up and down 4 times per spinner turn. EmbxSpinner turns a square box over the video's platform view, and the box
        is taller at 45 degrees. Fix: draw the turn inside a box that never changes. IN 1.0.149 TOO (b304739): don't promote
        build-149; new release after the fix is tested.
      B CONTROLS show, vanish, come back at the start: _controlsVisible starts true and the TV goes black (about 2 s) for its
        HDR / refresh switch. Fix: spinner only until the first picture.
      C Library first visit: LibraryRow's tiny spinner; use grey cards (skeleton).
      D Sports libraries have movie/TV type on the server, so they get the page. Owner finds it odd.
      E Top Rated: owner asked for options (see chat).
      F "Top bar" page confuses beside the library list; it shows/hides/orders the libraries in the top bar menus.
- [ ] MOVIE CHAPTERS SHOW NO STILLS (owner, Dec 23 10:22 PM). No go yet.
      Film: Gremlins 4K; it does show previews while scrubbing (10:26 PM). Read in code: a chapter with a server picture
      tag only tries that picture (_ChapterTile), and a failed one leaves the film icon; the scrubbing frame is used only
      for chapters with no tag. So the server's pictures most likely fail (asked with item.id). Not proven.
      PROPOSED, waiting on go: use the scrubbing frame (_chapterFrame) for every chapter, the server's picture only when
      a film has no scrubbing frames.
- [ ] ROUND 1.0.151 (owner's go Dec 23 10:27 PM), analyze 0 errors, LAB BUILD started (run 51501125496), NOT on a TV:
      1 EmbxSpinner paints its turn inside a clip, one square at every angle (bounce A). 2 Player opens on the spinner; the
      controls come with Media3PlayerBackend.pictureShown, or sooner on a remote press (_awaitedPicture; BK opens on its
      controls, owner wants this). 3 Every chapter tile uses the scrubbing frame, the server's picture only without one.
      4 LibraryRow loads with grey cards, on Home too. 5 Libraries with "sport" in the name open on their grid
      (LibraryPageLayout.offeredFor). 6 "Top bar" page is now "Library menus". 7 Top Rated: TMDB's top 100, only what the
      library has (loadLibraryTopRated), chart kept on the device.
      NEXT: test; if it passes, a new release in place of build-149.
- [ ] TEST RESULTS, Lab 1.0.151 (Shield, owner, Dec 23 10:53 PM). Passed: 4 chapters, 6 sports, 8 Library menus. 1 from
      video IMG_0933: the spinner moves 9 px over the start (56 before), bounce gone. 2 spinner first, controls once.
      Owner, 10:54 PM: "this isn't very smooth any more" (which part: asked). Seen in IMG_0934 (Nocturne S1E9):
      a Skip Intro sits beside the spinner from about 3 s before the picture. b controls, Skip Intro and HDR badge all land at
      once with the picture. c pressing Skip Intro: controls pop up and the picture stands still about 1.7 s.
      PROPOSED, waiting on go: Skip Intro waits for the picture; with a Skip Intro due the controls stay down; no controls
      on Skip. Also seen: Tulsa King S3E1 4K says Audio German (Auto takes English when a file has it): ask the owner.
- [ ] SKIP INTRO ROUND, 1.0.152 (owner's go Dec 23 11:15 PM, after reading BK), analyze 0 errors, LAB BUILD PASSED (run 51508019586), NOT on a TV:
      Skip prompts wait for the first picture (_waitsForPicture, held like behind Up Next) and then show alone, controls
      down. Skipping on a TV no longer brings the controls up (BK handleIntroPromptSelect). Pill: size was already BK's
      within 3 px, now exact (64 dp tall, border inside); it sat 24 from the right and high with the controls down, now
      BK's 32 dp from the right, 56 dp from the bottom, gliding above the controls when they show; fades in.
      Differs from BK, asked: BK's pill leaves after 10 s and returns with the controls; EmbX's stays for the whole intro
      (mediaSegmentAutoHide, default off).
- [ ] LIBRARY PAGES (owner's go Dec 23 9:30 PM), on lab, analyze 0 errors on 93d67ad, LAB BUILD 1.0.150 started
      (run 51493498934), test list given in chat, NOT on a TV yet. Changed from the plan below by the owner, 9:26 PM:
      two pages only, Recommended and Browse (Collections stays in the top bar); buttons on the page, no flyout in the
      top bar menu; each library has "Opens on" in Home Sections, copied by "Use for all libraries" too.
      - lib/ui/screens/browse/library_screen.dart (the page), library_rows_view_model.dart (its rows: saved ones first,
        the top two loaded at once, the rest near the screen), lib/preference/library_page_layout.dart (what's saved,
        key library_pages, "*" is the one for all). Movie and TV libraries on a TV only; the rest open on their grid.
      - Rows are drawn by Home's HomeRowList, so they follow Home's look settings.
      - Same build: no Moonfin plugin check at start (supportsMoonfinPlugin false; its server messages switch goes too),
        Lab lines "Page: server answered" and "Library: ...", empty Suggestions page deleted, avatar page takes the
        caption bar's room so the fourth row fits.
      - Watch: Top Rated is the server's community rating, so little-known titles with few votes may lead it.
      - Not done: the default Home file (embx-config) doesn't carry library pages to new installs.
- [ ] LAB 1.0.148 PASSED, all ten tests, Shield and Fire Stick (owner, Dec 23 9:13 PM); held Up/Down speed is right.
      ON LAB, NOT BUILT (rides with the library pages build): a row added in Home Sections goes to the top of the list;
      the player spinner is BK's size (110 -> 77, thinner); Export (Lab only) is back in Home Sections' header.
- [ ] HOME SECTIONS ROUND (owner's go Dec 23 8:31 PM), on lab, analyze passed on b304739 (0 errors). LAB BUILD started
      on the owner's go (8:51 PM), not on a TV yet; test list given in chat.
      1 Home Sections: header has Edit and Done only; cards Home layout (Yours / Default), Next up, Add row (+), then the
        rows, all scrolling together; Export (Lab only) is the last card. Up/Down go line by line (_onPanelKey,
        home_layout_screen.dart), so no button is skipped, on Top bar too. On Default the button only explains itself.
      2 Shuffle no longer waits on the page it opens (cause read in code, not proven on a TV).
      3 Calendar glow 0.18 -> 0.24.
      4 SPINNER (owner chose Comet, Dec 23 8:44 PM): EmbxSpinner (lib/ui/widgets/embx_spinner.dart) in the accent replaces
        every spinning circle: player, trailers, libraries, search, pop-ups, sign-in, setup, Theme Colors' sample.
        On a coloured button it takes the button's text colour. The skip and Next Up countdown rings are not spinners.
      5 HELD UP/DOWN (owner: far too fast): HeldDpadPolicy.kt lets every second repeat through, about 10 rows a second
        instead of 20, on every screen. MIN_INTERVAL_MS is the one number to tune. Left/Right as before.
- [ ] LIBRARY PAGES (owner's yes, Dec 23 8:31 PM; mock-up shown, waiting on go for the build): BK's list of libraries down
      the left of Home Sections arranges each library's Recommended page. EmbX has no such page (a library opens on its
      grid; library_suggestions_screen.dart is an empty placeholder), so the page comes first. Opus, big, own round.
      OWNER, 8:36-8:38 PM: wants each library to open on that page (Continue Watching, recent, top rated), and noticed
      the menus under each library are missing (BK: TvLibraryPill.kt, a section list beside each library in the
      dropdown). Same round. OWNER, 8:51 PM: set up one library's page the way he likes, then apply it to all
      (planned: "Use for all libraries" in Home Sections).
      PLAN AGREED (owner, 8:56 PM), build in a new Opus chat after Lab 1.0.148 is tested:
      - Three pages per library: Recommended (Continue Watching, Next Up for shows, Recently Added, Recently Released, Top
        Rated), Browse (today's grid, unchanged) and Collections. Each loads only when opened; saved rows first.
      - Top bar menu lists the three beside each library, as BK; the same three as buttons on the page (not in BK).
      - OK on a library opens Recommended; each library can be set to open on Browse instead (small ones).
      - Home Sections lists the libraries down the left to show, hide and order each page's rows.
      Loaders already exist in row_data_source.dart (loadLibraryResume, NextUp, ItemsByType,
      Favorites, Collections). It adds requests per page opened: saved rows first, only the rows on screen.
- [x] build-144 (EmbX Dec 23 v2) is Latest (checked on GitHub Dec 23 8:25 PM).
- [ ] LAB 1.0.147 ON TV (owner, Dec 23 8:04 PM): 1 background ok, a bit dark. 2, 3, 5, 6 passed. 4 Shuffle plays once
      only (Next). 7 no such film to try.
- [ ] LAB BUILD started Dec 23 (owner's go 7:31 PM), code 6b9b1cb, analyze clean, NOT on a TV. Five changes: Calendar on the
      Settings glow; an empty week says "Nothing this week" with a "Next: <show> · date" button; play icon on Continue
      Watching; Shuffle pill in film and show libraries (one random film or episode, ignores filters); Home hides unwatched
      episode descriptions and stills when those settings are on (the show's art stands in).
      TEST (Shield first): 1 Calendar background. 2 empty week: Down, OK goes to the next show. 3 play icon.
      4 Shuffle in Movies and TV Shows. 5 both spoiler settings on, Next Up on Home. Fire Stick Lite: 6 Calendar smooth
      holding Down, then Right. 7 a 4K movie with no HD copy shows OK only.
      Release build-144 is still a pre-release (owner shown the promote step, Dec 23).
- [ ] HAND-OFF (Dec 23 7:10 PM): Lab 1.0.146 is the newest build; nothing on lab is waiting for one. Open for the owner: the two
      Fire Stick Lite tests, the calendar background, the "Next" line for empty weeks (all in the entry below).
      Sonnet is enough for these; no go given for any of them.
- [ ] LAB 1.0.146 (run 51460932362, code 230000146) ON THE SHIELD, owner Dec 23 6:35 PM. PASSED: Home nudge gone, held Down
      stays in the lists, clean art on Back. Following calendar loads: 23 shows, first open 3.40 s (2.72 s of it asking
      Emby what is followed). Calendar PASSED on the Shield
      (owner, 6:46-6:51 PM): opens at once the second time, picking days, OK opens the show on the UPCOMING episode, Back
      returns to the poster, shows look right, Frisco King sits on its right day weeks ahead. Weeks with nothing are real
      gaps in what he follows, though they first read as a bug. No air times show; he is fine with dates only.
      WAITING ON OWNER: keep this background or use the Settings one (EmbxSettingsCanvas). NOT TESTED: Fire Stick Lite
      (Calendar smoothness; a 4K movie with no HD copy shows a message with only OK).
      SLOW SHOW PAGES: a few took over 5 s, then others 1.91 / 1.49 / 0.66 s (corner). Owner thinks it may be the server.
      The app's own waits end at 1.5 s for a show, so 5 s points to the server's answer; not proven, needs a corner
      photo of a slow one. This round added no request to that page.
      OWNER: fast, intuitive, great looking, no bloat; wary of anything that adds requests.
- [ ] CALENDAR, FOLLOWING ONLY (owner's go Dec 23 5:51 PM), on lab, NOT on a TV. Owner's go for the Lab build Dec 23 6:07 PM.
      Why: Lab 1.0.145 on the Shield showed past weeks but never today or later; Emby's /Shows/Upcoming was
      still unanswered, and the owner wants less load on Emby. That call and the air-date query are gone.
      Screen: lib/ui/screens/calendar/episode_calendar_screen.dart (the other files there are the old plugin calendar,
      unused). Data: lib/data/services/episode_calendar.dart, model calendar_episode.dart.
      - Emby only says which running shows the account follows: favourites, fully watched, and Next Up (3 requests, one
        more to name the Next Up shows, one per hidden library). Asked again after an hour.
      - Dates and posters: CleanBackdropService.schedules, 5 shows a request (Cloudflare's free CPU limit), helper GET /schedule?ids=1,2,3, else TMDB
        directly (2-3 calls a show). Remembered 24 h per show, saved on the device. The last and next season only, so
        older weeks run out.
      - Answer the helper must give: {"shows":{"<tmdbId>":{"poster":"/x.jpg","episodes":[{"season":2,"number":5,
        "name":"...","airDate":"2026-12-25"}]}}}.
      - No watched check on the posters any more. Darker background. Shows with no TMDB id are left out.
      - Accounts shared by several people show everyone's shows.
      HELPER deployed Dec 23 6:04 PM, /health says schedule-1. Lab 1.0.145 timed out on Emby's list after 180 s (Lab corner).
      Lab corner: "Calendar, saved list", "Calendar, N shows followed", "Calendar, dates for N shows".
      Tests were not run (no Flutter here, none in CI).
- [ ] THREE HOME FIXES from the owner's videos (Dec 23 6:06 PM), on lab, in the same Lab build as the Following calendar:
      1 Top row nudge going up to the bar: focusing the first row left the list a little below the top (about 19 px on
        the video) and the bar put it back to 0. Now a row that would rest within 40 of the top rests at the top
        (_restOffset, home_screen.dart).
      2 Holding Down in the Movies / TV Shows list: repeats of a held key are handled, so focus stops on the last entry.
      3 Overlay art on Back: Home took over the details page's server art while covered. It ignores it now
        (home_row_selection.dart); setBackground(null) records its context too.
- [x] LAB 1.0.143 PASSED on the TVs (owner, Dec 23 4:38 PM), all eight: Shield remove button (both names), a removed show
      back after playing it, 4K starts with no popup; Fire Stick Lite 4K popup and Play HD version (Gremlins), Resume
      at the same spot, 4K episode popup, library hidden on the Shield gone on the Fire Stick. Not tested: the 45 s
      "This didn't start" card, a 4K movie with no HD copy, the four small items. NEXT: release, only on the owner's go;
      then Duet builds the calendar (go prompt given in chat). The round, on lab since Dec 23 3:58 PM:
      he was lost in the long lists. 1.0.142 has none of this.
      0 REMOVE, as BK (HomeDismissal.kt): one button per Continue Watching / Next Up card, "Remove from Continue
      Watching" when started, else "Remove from Next Up"; either takes the whole show (a movie alone) until it is
      played again. Only on those rows. The hidden show is kept per TV; a started card also leaves Emby's own list.
      1 4K POPUP (_refuseUndecodable4k, detail_playback_helpers.dart): Play on a 4K file where the hardware decoder
      can't do 4K (new maxHardwareWidth from MediaCodecCapabilities.kt, plus the HD-only stick models AFTSS, AFTSSS,
      AFTT, AFTM) shows "Can't play this here" with Play HD version focused: one OK starts the HD copy at the same
      spot (PlayOtherVersionException, played by playback_launcher.dart). No HD copy: OK only. Only starts from the
      show and movie pages ask; a 4K episode reached by autoplay or the player's Episodes list falls to 2.
      Found with Gremlins on a Fire Stick Lite. Why it spun rather than failed is not proven.
      2 START LIMIT: 45 s with no picture and nothing loaded for 15 s ends in "This didn't start", Try Again / Back
      (neverStartedError). A slow start still loading is left alone.
      3 HIDDEN LIBRARIES: the list is read again on a full Home refresh and on return to the app
      (UserViewsRepository.refreshConfiguration, 3 s at most), Home reloads when it changed, and the last known list
      is kept on the device for a failed read.
      4 Small: a resting pointer doesn't ring cards on TV (the likely stuck ring); collection rows ask for a plugin
      order only when the plugin is there; Sort and Filter panel words come from the language files (new ones English
      for now); missing and upcoming dates follow the date setting.
      TEST: Fire Stick Lite: 4K movie with an HD copy, 4K movie without, 4K episode, Resume keeps the spot. Shield: a
      4K movie starts as before with no popup. Hide a library on one TV, leave and reopen EmbX on the other.
- [ ] FIRE STICK on release 1.0.141 (Dec 23 2:06 PM): Harry Potter collection row shows (the server answers the quick
      lookup), yellow borders good, flickering line gone there and on the Shield (owner, Dec 23). Use Default: skipped.
- [ ] Release build-141 is published as latest (checked Dec 23 ~2 PM); Lab 1.0.142 built. Owner's results (mapped
      by content): smooth "not bad"; search quick (an earlier term still there); movie pages right; a 4K HDR title
      played; scrolling looked fine. Lab checks 1-4 (Harry Potter rows, yellow borders, flickering line, Use
      Default) not answered yet.
- [ ] RELEASE (owner's go Dec 23 1:21 PM): release = ebfcd14, build 1.0.141 (run 51407503794). Has the four fixes;
      EmbX page asks collections only the quick way (scanAll off), never one by one. NOT on a TV: franchise / Also in,
      the focus borders, the opaque open button, Use Default. NEXT: owner promotes it (CLAUDE.md step 5), then the
      Fire Stick user updates and tests 20-24 plus a Harry Potter page. Duet idle: next is the calendar mockup.
- [ ] TEST RESULTS 1.0.140 (Lab, owner in chat, Dec 23 12:39-12:49): good 1-5, 7-13. 13 passed on a fresh episode
      after setting it from the player's Playback menu. 6: brief Skip Outro before Up Next is as BK does (credits
      markers don't move BK's Up Next point), leave it. 14, 18, 19 good. 20-24 waiting.
      15 good.
      16/17 CAUSE FOUND in code: DetailSection.collections (detail_section_layout.dart) lacks _minimalist, the EmbX
      page's style, so _maybeLoadParentCollections never asks. FIXED on lab: loaded on DetailScreen.embx (the
      ListItemIds query is still untested). Trailer card focus border uses AppColorScheme.accent (green), not the
      focus colour; same for the 19 Details box ring. FIXED on lab: both use the focus colour; open player pill opaque; Use Default / Keep Mine. Also seen: J.K. Rowling
      keeps a yellow ring while a trailer has focus (not looked into).
- [ ] OPUS REVIEW since 1.0.139, done Dec 23. Fixed on lab in c511112d, NOT built: Up Next reopening while the next
      episode loads; the player's own Up Next button starting a countdown; "Also in" scanning every collection after
      one failed request. No Lab build until the owner says so.
      Owner's go Dec 23 11:56 AM, on lab in 370283dd, NOT built:
      1 No skip prompt while Up Next is open or its next episode loads (_upNextOwnsScreen); one that came due shows
      after Keep Watching.
      5 LOST HOME ROWS: a late "not installed" from the Moonfin plugin check replaced Home with three starter rows
      (in release too). It no longer writes rows. Home stops following the default only at UserPreferences.homeEdited(),
      which every settings screen that edits rows calls: a new one must call it too. The default is applied only when
      its file changed. Restore default needs a fresh download or leaves Home alone.
      Not proven this was the cause on his Lab; watch for it.
      Home Sections > Home has a line for everyone (owner's yes, 12:04 PM): "Home: yours" (locked) or "Home: following
      BingeKings", with Use BingeKings Home (asks first), in place of the Lab-only Restore default.
      The Moonfin plugin check itself is still there; removing it is a cleanup for later.
      LAB BUILD started on the owner's go (12:04 PM); analyze on 6d2e926 was still running then. Tests given in chat.
      "Also in" downloading less: More > Collections shows the collections' contents, so they can't just be dropped.
      ANSWERED: Up Next is the shrinking video; test 7 passed; recent searches fine; calendar goes in For You (shows
      only), its own job after this round, mockup first.
      Tests for the next build are done in chat; the old list is `git show c511112d:TESTS.md` (28-52, and 9-27).
- [ ] DUET, MOVIE AND SHOW PAGES (owner's message Dec 23 10:50 AM), on lab, analyze passed (0 errors), NOT built,
      tests 45-52:
      e88c09f "Also in": one request asks Emby for the box sets that list the title (ListItemIds, IncludeItemTypes
      BoxSet), plus one count of all box sets the first time; each answer is checked against the set's own list
      (the request the row needs anyway), so results match the old way. If the server ignores the filter (its
      answer is as big as the whole list) it falls back to the old full scan and remembers that for the session.
      PROVEN: the parameter exists in Emby's API docs. GUESS until tested: that this server honours it. Lab line
      "Also in: N (server answer, X checked)" or "(scanned every collection)".
      515d48a D2: a clipped description takes focus (Up from the buttons), OK opens BK's box with Close focused,
      Up/Down scroll, Back closes. An episode's summary opens with the episode's name.
      ba0ad0a + a18d23e D5: Details lists Director and Writer first (BK order, sorted, 3 max, "Written by" unless a
      screenplay credit), is a focus stop (brightens), at most 840 wide. D6/L6: section titles, Details labels,
      cast groups, header credit line, track line, Newest First, missing/upcoming episode cards and the library
      pills come from the language files (42 new strings, English in every language for now). Movie page says
      "Related Movies" (BK); shows keep "Recommended Series".
- [ ] ON LAB, NOT BUILT (owner said go, Dec 23 10:49 AM): TV Up Next opens 30 s before the end with the countdown
      following the video; Skip Outro opens it without seeking; ring and skip pill ignore Android's animation setting;
      theme colours; Lab "Restore default" Home button, and following the default now compares shown rows only
      (cause of the lost rows still unproven). Tests 40-44. Ask before building; Duet's work wants an Opus check first.
- [ ] Owner confirmed (Dec 23 10:49 AM) the four Up Next faults in the second video. The old small corner box worked
      and used theme colours; add to the proposal: new Up Next screen takes theme colours. Waiting on go.
- [ ] UP NEXT, second video (Dec 23 10:45 AM): Skip Outro with 24 s left jumped to the end, so Up Next opened on a
      black box and the ring ran 7 to 0 at once. Added to the proposal: Skip Outro with a next episode opens Up Next
      without seeking, credits keep playing in the box. Waiting on go (with the Home restore fix).
- [ ] HOME ROWS MISSING IN EMBX LAB (owner, Dec 23 10:36 AM): the 6 collection rows are gone. Both QR exports he
      sent decode to rows/styles/merge identical to embx-config default-home.json, so nothing is lost. The install
      did not take it (colours did). Suspect, unproven: default_home.dart _applyHome stops following if Home state
      differs from the first snapshot. PROPOSED, waiting on go: a Lab button that restores the default Home, and
      fix that check. Replaces the 9:23 AM "no bug" note for Lab.
- [ ] TEST RESULTS 1.0.139 (Shield, Dec 23 10:27 AM), fixes PROPOSED, waiting on go:
      Good: 1, 3, 4, 5, 6 (library switch), 8 (charts 0 looked up, first rows 5.22 s). Search: titles 0.45-3.50 s,
      the rest 5.77-10.85 s (includes the 1.2 s wait). Owner says rows from the QR export are missing: asked which.
      9 (video): Up Next opens only in the last second (threshold 1 s in _checkNextUp), so the box is black and
      there's no Keep Watching. BK opens it nextUpPromptSeconds (30) before the end and its countdown follows the
      remaining time. Ring hits 0 in about 0.5 s then waits about 6.5 s: _countdown in tv_up_next_screen.dart lacks
      AnimationBehavior.preserve (next_up_overlay.dart has it); likely the Shield has animations off. Same in
      widgets/playback/tv_skip_pill.dart _fill (eb7adef, not built).
- [ ] DUET JOBS 1-3 (owner's message Dec 23 9:12 AM), on lab, each analyze passed (0 errors), tests in TESTS.md:
      aec9491 Home speed (in 1.0.139): chart titles' library matches kept on the device a day
      (data/services/library_match_store.dart; known titles fetched by id, new ones searched by provider id,
      old ones re-matched quietly; hidden libraries still filtered every load, an HD copy in a shown library
      takes the place of a hidden 4K one). Both Since you watched rows share one base list, and finished rows
      are kept 4 hours (data/services/since_you_watched_store.dart; settings or shown libraries change it).
      Lab lines "Home rows:" (slowest row per kind) and "Charts:" (remembered / looked up).
      06b4b4f NOT built: show page opens on the show's description, switches on a season or episode, More >
      Show Series Info goes back (BK). Movie's franchise row (TMDB collection, smallest when several): films
      in release order that fit, THIS FILM tag and outline, Explore all opens the grid, focus lands on this
      film. Sections now Cast, Trailers, franchise, Also in, Recommended, Details (shows too, as BK).
      eb7adef NOT built: TV skip pill in BK's look, filling as its timer runs (auto-hide time, else the
      segment); after an intro skipped by itself, "Intro skipped" over Watch Intro for 10 s, OK plays the intro
      and it isn't skipped again. Phones keep the old capsule (label becomes Watch Intro).
      JOB 4 CALENDAR: owner chose Emby's upcoming shows (Dec 23 2:12 PM); now a separate mockup job, see CALENDAR
      MOCKUP at the top of Now.
- [ ] LAB BUILD 1.0.139 (run 51354442158, from aec9491), owner's go Dec 23 9:14 AM. In it: 6545ac7 search (movies and
      shows first; rest, People and keyboard suggestions 1.2 s after the last key), 7591253 Up Next with Auto-play
      Off (no ring, stays, comes back at the end after Keep Watching; Minimal card unchanged), 8f38635 hidden
      libraries, 00ace54 UP NEXT tag, 0a81983 + 183497d Up Next screen, aec9491 Duet's Home speed (NOT reviewed,
      its analyze was still running at dispatch). Tests: TESTS.md.
- [x] OWNER, Dec 23 9:23 AM: "Home rows lost" was EmbX (release) opened instead of EmbX Lab. No bug. EmbX gets the
      default Home only once it is released.
- [ ] NEW CHAT (Dec 23, 9:15 AM): does the search fix and Auto-play Off like BK, then one Lab build, tests in TESTS.md.
      Duet's next jobs, in order: Home speed (job2-home-load.md fixes 2 and 3), show and movie pages (D1, D3, D4 of
      job3-bk-vs-embx.md), intro skipped / Watch Intro and BK's skip pill (P6), calendar as BK's week view (K1).
      NOT the box-set page (C1): the owner decided on Dec 14 that a collection opens as the library grid. (Changed Dec 24: built, see top.)
- [ ] TEST RESULTS, Dec 23 9:04 AM (Shield, 1.0.138, "EmbX Lab Dec 23 07:58", run 51337654795 passed). Good: top bar
      menus (1-5), Home on Home (6), rows fill in (8), recent searches and Clear All (10, 11, 13), +90s chip and
      scanning (15-17), general check (18). Not done: 14 (TV is on Ethernet), Fire Stick 19-23 (later today).
      7 Start: saved rows 1.14 s, first rows 5.76 s (all rows was 9.79).
      9 PILL: owner chose option C (9:07 AM): an outlined UP NEXT tag under the card, the same one as UPCOMING,
      with a short date line ("Dec 17 · 37m", no year or score beside the tag). No pill on the picture. On lab.
      12 SEARCH took 20.24 s for "gremlin" typed letter by letter (0.5 s before that). Read in code: every typing
      pause sends movies/shows, the rest and People together, plus the keyboard's suggestions, and older ones are
      never dropped; the ~4 s ones fill the 8 request slots, so the newest waits. Proposed, WAITING ON GO: movies
      and shows first; the rest and People only once those are in, typing has stopped and the search is still the
      current one. Recent list: only shows with an empty box, not confirmed as a bug.
      DUET'S UP NEXT read, fine. Proposed, WAITING ON GO: Auto-play off counts down and leaves the player mid
      credits; BK shows no countdown then. Same here.
- [ ] UP NEXT STEPS 1-2 (owner's go Dec 23 8:05 AM), on lab, analyze passed, NOT built, not on a TV:
      0a81983 the Android video (Media3 and mpv) can sit in a box: its slot stays a Positioned, so the
      platform view moves without a rebuild. Lab Diagnostics > "Up Next: full-screen video" keeps it full
      screen and dark instead (Lab only; EmbX always uses the box).
      183497d TV Up Next screen (tv/tv_up_next_screen.dart), BK's picture 1: art (next still at 48 px, under
      the video), video box, UP NEXT / PLAYING NEXT, show, S·E title · runtime, overview, Play Next Up + ring,
      Keep Watching, Exit Playback, Auto-play pill. Finished screen (picture 3) at the end of a movie or an
      episode with nothing after, with the air date line when known. Shows at the credits as before; ring is
      the Next Up timeout setting (7 s); at zero: Auto-play On plays next, Off leaves the player (EmbX's old
      card did the same). Back = Keep Watching while the video plays, else Exit. Minimal keeps the old card,
      Off shows nothing; phones and Kids Mode keep the card. Grow and shrink are instant (no animation).
      Video corners are square inside the rounded frame. On Deck space left empty at the bottom.
      TEST (Shield and Fire Stick): 1 episode with a next one, at the credits: video jumps into the box and
      keeps playing, no stutter, no black flash, Dolby Vision/HDR and soundbar audio stay. 2 ring counts
      down, plays next full screen. 3 Keep Watching and Back: video grows back, credits play on. 4 Exit
      Playback leaves. 5 Auto-play pill flips; Off then wait: leaves the player. 6 D-pad moves between all
      buttons. 7 last episode or a movie to the end: Finished, Exit focused, leaves after the ring.
      8 subtitles on during Up Next look right in the box. 9 Lab switch on: same screen, video full screen
      and dark. 10 Next Up set to Minimal: old card.
      LEFT for after the TV test: On Deck, Still Watching (owner: on by default after 3, BK's way), polish.
- [ ] LAB BUILD run 51337654795 from f2bc0d2 PASSED (1.0.138), tested on the Shield (above). In it: DUET ROUND and ROUND OF DEC 23 7:23 AM below, test lists there.
      Fire Stick tests: owner reminded ~11:57 AM. FRESH INSTALL (7:56 AM): Home and colours came up as the owner's
      own, good (allowBackup is off, so it was default-home.json).
- [ ] HIDDEN LIBRARIES STILL ON HOME (owner's yes, Dec 23 8:02 AM): 8f38635 on lab, analyze passed, NOT in Lab run
      51337654795, waits for the next build. A library turned off in Home Sections > Top bar leaves the chart rows
      (one more small request per hidden library, none when nothing is hidden) and its own recently added/released
      rows. Continue Watching, Next Up, Favorites, collections and search unchanged. The switch is on the Emby account.
      TEST: turn a library off: its titles leave Trending and its own rows go; an HD copy in a library still on
      stays; turn it back on: all return.
- [ ] UP NEXT, owner's answers Dec 23 8:01 AM: pictures approved, picture 1 (countdown) is the closest to BK. Try the
      shrinking video first (fallback: full screen, darkened); show at the credits as now; Still Watching on after 3.
      Duet does steps 1-2 of .task-notes/up-next-plan.md now, steps 3-6 after the TV test.
- [ ] DUET ROUND, Dec 23 (owner's message 7:40 AM), on lab, analyze passed, NOT built, not on a TV:
      0821b66 SEARCH EXTRAS like BK: empty search screen shows "Recent searches" (5 newest, BK's count) as
      chips with Clear All first; Down from the field lands on the newest, OK searches it. A search is kept
      when submitted or when a result from it is opened (BK). Failed search: "Search is unavailable", the
      reason, and Try Again (TV focus lands on it after a submit). Movies/shows-first order untouched.
      New strings recentSearches, searchUnavailable (English in every language file).
      21a3f6a +30s CHIP like BK: each Left/Right tap shows a chip above the title, "+30s 12:34"; taps in a
      row add up ("+90s"), back taps subtract ("−10s"); gone 1.2 s after the last tap. Skip lengths,
      holding Left/Right, playback, audio, HDR untouched (it only reads where the tap seeks).
      TEST: 1 Search with nothing typed: chips, newest first; Down, OK: it searches. 2 Clear All: chips gone,
      focus on the field. 3 Type a title, open a result without pressing Search, come back: it's a chip.
      4 Wi-Fi off, search: message and Try Again; Wi-Fi on, Try Again: results. 5 Player, controls hidden:
      Right x3 shows "+90s" and the time; Left after: number drops; hold Right still scans as before.
      6 Fire Stick: chip and search feel as fast as before.
      UP NEXT PLAN (no code): .task-notes/up-next-plan.md, pictures embx-mockups/up-next-1..3.jpg.
      Waits for the owner's answers (video box test, when it shows, Still Watching default). Opus for steps 1-2.
- [ ] ROUND OF DEC 23 7:23 AM (owner's yes), on lab, NOT built, waits for "build" and Duet:
      DONE in code: Home pressed on Home goes to the first card, no reload (TV); only the first 4 Home rows load up
      front, the rest refresh within two screens of the view (Lab line is now "Start: first rows loaded").
      Also DONE: top bar menus (Movies, TV Shows, For You) close on OK on the page already open (in the list or on
      its tab) and on Back, and focus returns to the page; Up next pill's play icon enlarged, stays bottom-left
      "for now" (owner). Owner said yes to one Lab build once Duet's Jobs 1 to 3 are on lab.
      TEST: 1 Movies: OK on the Movies tab, OK on the open library, Back: box closes, same poster focused; Down
      then OK still opens another library. Same in TV Shows and For You. 2 Home on Home: first card, no reload.
      3 cold start photo of "Start:", scroll down Home: rows fill in, none missing. 4 pills. Plus Duet's list.
      DUET: packages and settings removal, search extras and +30s chip all on lab (see DUET ROUND above).
- [ ] TEST RESULTS, Dec 23 7:19 AM (Shield, "EmbX Lab Dec 23 06:53", 71.5 MB, was 73.8): scrolling much
      smoother; search titles 0.50 s, the rest 5.10 s (was 4.33-4.55 for everything), "way faster"; old looks
      gone and Home unchanged; sign out/in, avatar menu, Settings fine. PILLS STILL DON'T MATCH: the two card
      pills are now one widget in code, so ask for a photo of both before touching it again. One suspect: the
      header's grey "Airs <date>" button (minimalist_detail_content.dart, Colors.white 10%), left as it was.
      Left: Fire Stick (hold Down, short message) and the fresh install.
- [ ] LAB BUILD run 51325264962 from 0a08466 PASSED, tested on the Shield (above). In it: smoother library scrolling (next page asked 8 rows ahead, 100 a page, counted once),
      search with movies and shows first (Lab lines "Search: titles" and "Search: the rest"), one shared pill for
      Up next and air dates, Duet's old-style reset and Achievements removal.
      TEST: 1 hold Down in a big library, Shield and Fire Stick: no pauses. 2 search "rambo": both Search times,
      focus doesn't jump when the rest arrives. 3 Up next and air-date pills match. 4 no old Moonfin look; Home
      rows and colours unchanged. 5 sign out and in, avatar menu, all six Settings sections open. 6 fresh
      install (uninstall first): Home and colours match. 7 Fire Stick: converter message short.
- [ ] DUET JOBS, Dec 23: all three reports done, nothing changed in the code. Waiting on the owner.
      Job 1 (.task-notes/job1-unused-packages-settings.md): safe to remove json_annotation, rxdart,
      flutter_widget_from_html_core, emoji_picker_flutter, json_serializable (dev), unused lines in
      packages/server_core etc., and 7 settings (favoritesViewStyle, favoritesPosterSize, favoriteTypeFilter,
      liveTvLastChannelId, recordingsScope, two Radarr/Sonarr fetch times). Keep screen_brightness_android/ios
      (the player's brightness needs them). DONE Dec 23 (owner's yes), 3b56ae5, analyze passed (0 errors;
      pub get dropped 48 packages, upgraded none), NOT built. pubspec.lock in git is still the old one;
      pub get rewrites it on every CI run. TEST next build: app starts, player brightness on a phone, Home
      and Favorites unchanged.
      Job 2 (.task-notes/job2-home-load.md): ~25 requests per Home load, 17 rows load up front (only
      collection rows past the 8th can wait), TMDB rows re-match on Emby every load, both since-you-watched
      rows fetch the same list. BK's Home is one request. Lab lines per row type proposed first.
      Job 3 (.task-notes/job3-bk-vs-embx.md): 9 screens compared, top 10 listed.
- [ ] TEST RESULTS, Dec 23 6:38 AM (Shield, Lab Dec 22 23:51). Good: 1 Favorites, 5 background, 6 dashboard
      message, 7 episode titles, 8 the 143 Mbps message. 9 Fire Stick: later today (also hold Down there).
      2 BAD: holding Down goes fast, pauses, fast, pauses; highlight stays visible. Read in code: 48 titles a
      page, asked for only 400 px from the end (_kLoadMoreExtent), each with a fresh server count; BK asks 8
      rows ahead. Proposed: ask 8 rows ahead, bigger pages, count once.
      3 Start: app set up 0.32, signed in 1.02, saved rows 1.17, all rows 9.79 s (3 rows at a time).
      4 Search "rambo": 4.33 and 4.55 s, one request for every type, up to 240. Proposed: Movies and Series in
      their own small request shown first, the rest after. Gain not proven; Lab line for each part.
      10 Export read, theme pushed to embx-config default-home.json; rows were identical.
      11 Must be an UNINSTALL and reinstall: after an update, cleared data still counts as an updated install
      (isUpdatedInstall), so setup and the default Home are skipped. Owner can do it now. Round (2, 4, pill) built, see above.
- [ ] DEC 23 ROUND (owner's go, Job 1 + Job 2), on lab, analyze passed, NOT built, not on a TV. Lab build
      waits for the owner's go. Each step is its own commit (git revert one alone):
      8e75437 TV-only one-time reset (resetRetiredTvStyles, flag embx_retired_tv_styles_reset) of the old
      Moonfin looks TV Settings can't change: media bar, top bar style, side bar style, nav position,
      seasonal effect, loading animation (image, size, position, speed), library style, title/person page
      style, per-account copies too. Checked first: no TV Settings page, setup step or default-home.json
      sets any of them. Home rows, colours, poster size, playback, audio and subtitles untouched.
      5eac252 Achievements, friends and chat removed: 11 files, 11,452 lines (list in
      .task-notes/achievements-removal-files.md). Also gone: the plugin probe after sign-in (one request
      fewer), the hidden Friends button, Integrations' Achievements row.
      TEST: 1 a TV that had an old banner, side bar or title page style now looks like a fresh install
      (BK top bar, no banner, normal loading spinner); Home rows and colours unchanged. 2 sign in, sign out,
      switch server: no errors. 3 avatar menu, Settings (all six sections) and the user menu open as before.
- [ ] LAB BUILD run 51250438742 (owner: "Sure") from cf2744d PASSED, on lab-latest as "EmbX Lab Dec 22 23:51", 73.8 MB: Favorites, faster search,
      speed fixes. Test lists in the entries below. Not tried on a TV yet.
- [ ] FAVORITES PAGE (owner's go, night of Dec 22), 9225f88 + ed24bff, analyze passed, NOT built, not on a TV.
      /favorites is now the library page itself (LibraryBrowseScreen favoriteTabs): BK top bar, Sort and
      Filter panels, black background, tabs Movies / Series / Episodes / People. Left/Right switches tab;
      a tab loads when first opened and is kept while the page is open (the old page made 6 requests at
      once). Every way in (For You menu, side bar, phone bar, moonfin://favorites) uses the same route.
      So nothing disappears: Movies also holds favorite collections and videos, Series holds seasons.
      Episodes are wide stills with show name and S1:E2; People sort by Title or Date Added, no filters.
      Poster size follows the libraries. Old page and its two popups gone; no file deleted
      (favorites_view_model.dart is unused now, see Cleanup round 2).
      Same as before: a title un-favorited from here stays until the page is reopened.
      TEST: 1 For You > Favorites opens on the Movies tab, For You lit in the top bar. 2 Right through all
      four tabs, back to one: instant the second time. 3 Down: Sort, then posters; Up goes back the same
      way to the top bar; Down from the top bar lands on the tabs. 4 A favorite collection is under Movies,
      a season under Series, and both open. 5 Episodes: right still, show name and number. 6 People:
      portraits, opens the person. 7 Sort and Filter on Movies, Clear filters; tab with none says
      "No favorites yet". 8 Hold OK on a card. 9 Poster size changes every tab. 10 Movies and Series
      libraries unchanged. 11 Fire Stick: scroll and tab changes stay smooth.
- [ ] SPEED FIXES, night of Dec 22, on lab, NOT built, not on a TV, no feature or file removed:
      ac1b788 libraries (and Favorites) on TV no longer redraw the whole page on each D-pad move, and the
      first posters no longer wait for an image type; 1776780 start-up skips the downloads database,
      download engine and notification permission; eba1964 Lab line "Start: signed in".
      Each is its own commit: git revert it alone if something is off. Real gain unknown until measured.
      TEST: 1 hold Down in a big library, Shield and Fire Stick: smoother, focus never lost, more posters keep
      loading. 2 Open a show from a library: its backdrop is right. 3 Start the app cold, photo of the Lab
      "Start:" lines. 4 A message sent from Emby's dashboard still shows on screen. 5 In-app update works.
- [ ] CLEANUP REVIEW done, nothing deleted: see "Cleanup plan" below. Owner (Dec 22 11:38 PM) wants to go
      through the rounds on Dec 23. Waiting on: go for each round, and the questions listed there.
- [ ] LAB BUILD started Dec 22 ~10:55 PM (owner: "Build it") from 8befd51 (analyze passed): IntroDB, BK
      mic and field, episode titles. Result not checked, not on a TV. Entries below saying NOT built are in it.
- [ ] ROUND OF DEC 22 10:05 PM (owner's go and build), 79525cb, analyze passed, Lab build run 51236141266
      STARTED, result not checked, nothing tested on a TV. Default Home/colours file (embx-config branch,
      default-home.json = owner's export, no colours yet; see CLAUDE.md), Voice pill, smaller episode card
      text, short converter message, crown for missing art, Licenses centred, "Logs cleared" snackbar
      removed (a guess at the vertical line, not proven), Moonfin logo removed.
      TEST: Voice pill; episode titles; Licenses; Clear logs; crown; short message on Fire Stick; Export
      with colours ("update theme"), then clear EmbX Lab's data and sign in: Home must match the export.
- [ ] TEST RESULTS, Dec 22 10:45 PM (Lab of 79525cb): 3 Licenses good. Voice pill and clipped episode
      titles FIXED on lab (go 10:46 PM), NOT built: BK's round mic, field 64 high with 14dp corners; rail
      reserves the title and date lines. Still to test: Clear logs, short converter message (Fire Stick),
      Export with colours ('update theme'), fresh-install Home.
- [ ] INTRODB (owner's go Dec 22 10:23 PM), on lab, NOT built (waits for "build"), not on a TV: Emby's
      markers first; embx-helper /segments/{tmdb}/{season}/{episode} fills only a missing recap, intro or
      credits, after playback starts (data/services/intro_db_service.dart). Recaps ask to skip by default.
      Same push: raw MediaCodecVideoRenderer error text replaced by the plain "can't play this format" one.
      WORKER: owner has to paste the new embx-helper code in Cloudflare; without it the app adds nothing.
      Not checked against the live API from here (blocked in the workspace), only with made-up answers.
      TEST: Young Sheldon S5E2 offers Skip Recap 0:01-0:45; Lab corner line starts "IntroDB:"; a show with
      Emby markers behaves as before; Auto-skip recaps on; the 143 Mbps movie's message.
- [ ] LAB TEST of 3a6a01d (run 51223641694), owner Dec 22 9:37 PM: no counts on Continue Watching, show
      counts, Rating and filters all working. Export decoded, saved in .task-notes/owner-home-layout.json
      (19 rows on, all classic with details, Next Up merged; this server's ids; '*' = server address).
      Waiting on go: (1) Licenses window centred on the screen, not the settings pane (cause read in code:
      useRootNavigator false); (2) Lab Diagnostics Clear logs flashes a vertical line, probably the
      scrollbar (not proven, Lab only); (3) apply the layout once on new installs, after first sign-in.
      Ask: keep the Christmas collection row in the default?
- [ ] ROUND OF DEC 22 8:52 PM (owner's go), on lab, NOT built (waits for "build"), not on a TV:
      Lab-only Export button on Home Sections > Home (QR, preference/home_layout_export.dart); Rating
      filter (6+/7+/8+); audio and subtitle language filters removed; episode counts never on Continue
      Watching, on a show's poster only once partly watched (data/services/show_progress.dart, one request
      after cards are up); one Licenses window (no Moonfin by name, no library list button), Acknowledgements
      and TMDB rows gone; donation link code removed; artwork cache row text; Stats and Lab log filter in
      the menu look. Continue Watching / Ended was already in TV libraries as Series status.
      Test (Lab): 1 Export: photograph every code straight on and send them. 2 Continue Watching has no
      numbers. 3 TV library, search, favourites: number on a partly watched show (appears a moment after
      the posters), none on a never-started one. 4 Rating 7+ on Movies and TV; language filters gone.
      5 Series status. 6 Licenses window, Back and Done. 7 Player Stats; Lab Diagnostics Filter.
      NEXT: decode the codes and apply that layout once on new installs only, after first sign-in.
      Do NOT change HomeSectionConfig.defaults(): people who never edited Home rely on it. '*' in the
      export stands for the server address. Two Lab builds in all.
      Open with owner: desktop/mobile/iOS meaning EmbX running there or the Home layout covering phones;
      was the "Detach a fork" request sent.
      TV filters (Genre, Decade): owner says they look good (Dec 22 8:39 PM).
- [ ] NEXT CHAT (owner, Dec 22 8:30 PM): Export Home layout QR (see OWNER'S OWN DEFAULT HOME), Sonnet.
- [x] HIDE MOONFIN ON GITHUB: default branch is `release`, description changed, Moonfin repo files and
      jobs removed on lab (699044e7a; shows on GitHub after the next release), checks.yml and
      close-stale-issues.yml disabled. "Forked from" label: owner was given the GitHub Support "Detach a
      fork" steps (confirm releases and secrets are kept first; never "Leave fork network"); not sent yet as far as known.
- [ ] OWNER'S OWN DEFAULT HOME (asked Dec 22 7:52 PM): first install ships the owner's rows and layout.
      Proposed, waiting on go: Lab-only "Export Home layout" QR (qr_flutter is in the app; home_sections_config
      + homeRows, compressed), owner pastes the text in chat, it becomes HomeSectionConfig.defaults() /
      default row settings for new installs only. Collection rows carry this server's ids.
      Also 7:52: Next Up is combined into Continue Watching, so neither shows episode counts.
- [ ] EPISODE COUNTS, owner Dec 22 7:49 PM (3-4 tries so far): NEVER on Continue Watching (next episodes
      merged into it too); elsewhere only for shows partly watched. Code today: home_show_counts countFor
      gives a number to not-started episodes in the resume row (added in 29e4629, against the rule), and
      other rows rely on the show's playedPercentage (likely not sent by Emby, unproven). Asked: also
      hide counts on never-started shows in libraries, search and favourites? Waiting on go.
- [ ] LAB BUILD 132 (run 51211513779, 1c1615a) started Dec 22 7:45 PM with TV FILTERS and PLAYLIST ROUND below.
      EmbX (release) untouched. Owner, 8:08 PM: the bad playlist OPENS and says 10,445 titles, so the cause was
      the whole-collection add expanding to every episode. Rest of the test list still to come.
- [ ] TV FILTERS (owner's go Dec 22 7:28 PM), on lab (c80ca4a), analyze passed, NOT built, not on a TV:
      Decade is BK's fixed list 2020s-1960s; Genre and languages read from Emby's /Genres and
      /StreamLanguages, asked again if nothing came back. Unverified on the server: whether the language
      values show readably and filter. Test: Movies and TV, pick a genre, then 1980s + 1990s, then a
      language. Group by stays off on TV; the older "GROUP BY INTO FILTERS" entries are covered by this.
- [ ] PLAYLIST ROUND (owner's go Dec 22 7:16 PM), fbd76ff on lab, analyze passed, NOT built, not on a TV. Lab
      build waits for the owner's go. Playlist page: 100 titles at a time without streams or chapters, rows as a
      sliver on TV, spinner / "is empty" / "couldn't be loaded" with Retry, no PlaybackInfo for the playlist;
      Play, Shuffle, sort and filter read in about 1,000 titles at most; the Dolby Vision check looks at the
      title that starts. Playlists list: types only. Add to playlist: "Adding…", one add at a time, batches of
      100, a TV-only collection is refused with a note, shows in a mixed one are skipped. Exit record carries
      the last step (util/last_step.dart). Admin: both collection switches gone.
      Test: open the bad playlist; if it opens, scroll far down, play a title, Back, delete it. Then add a movie
      collection, try the trending TV shows one, move and remove a title, sort, Shuffle. If it still freezes:
      photo of "Last crash" in Lab Diagnostics, the State line ends with last=...
- [x] PLAYLIST FREEZE: resolved, owner confirmed Dec 22 8:30 PM.
- [ ] Owner, Dec 22 7:11 PM: hide "Automatically add movies to collections" (yes). Read in
      code: it already never shows on Emby (library_options_form.dart shows ImportCollections there instead);
      both removed in fbd76ff. People must not add to or
      remove from collections; own playlists are fine. Shows in a collection: advised NOT adding
      every episode; say so in the window instead. Done in fbd76ff.
- [ ] WHAT'S NEW, approved by the owner Dec 22 7:11 PM, not saved yet (goes in with the next EmbX release):
      Library pages look like BK, with Sort and Filter, including Genre and Decade / Menus, Settings and the
      player now share one look / New setup steps and new profile pictures / Sports shows can list the newest
      episodes first / Continue Watching and episode cards are now the same size / In the player, press Right
      or Left to move between Audio, Subtitles and Playback, plus other small improvements
- [ ] ROUND OF DEC 22 6:10 PM (owner's go), 29e4629, Lab build started, NOT released, not on a TV:
      black text on focused detail buttons; dialogs close with no fade; default picture headshot-8;
      a collection added to a playlist adds its movies; counts back on not-started next episodes in
      the merged Continue Watching row; Up next pill matches the air-date pill; TV defaults to the
      glass theme and the nouveau person page; Small in Settings' Poster Size.
      Test on a fresh install for theme, person page and picture.
      Playlist crash: cause never captured (playlist showed "no items" later); watch for it.
      build-130 (EmbX) is Latest, promoted by the owner.
- [ ] ROUND OF DEC 22 5:00 PM (owner's go), 135818f: Lab run 129 and EmbX run 130 (release moved to
      lab) started ~5:30 PM. No episode count on Continue Watching; library size names match Settings;
      TV person page plain with a fixed grid; late episodes can sit at the left; Up next tag on the
      still; Lab Diagnostics shows the last saved crash at the top. Collections open as the library
      grid, unchanged. build-130 stays a pre-release until the owner is happy (crash NOT fixed yet:
      owner wants EmbX too; advise promoting after the fix).
      Next: photo of "Last crash" from Lab, fix the playlist crash, second build. What's new draft
      shown, not approved, not saved. Diagnostics log filter sheet is tall and narrow (Lab only).
- [ ] CARD SIZES (owner's go Dec 22 4:14 PM), in the Lab build started 4:22 PM, not on a TV: TV Continue Watching, Next Up and show
      episodes share BK's card (PosterSize.wideCardWidth: 186/216/259, Extra Large stays 259);
      "Continue Watching Size" removed. Show page episode row takes the height it needs (it was capped
      near 147 wide with season tabs); header uses the top space. Check: both match at each size; title
      art not cut off on a show, a season and an episode page, mainly at Large.
- [ ] ROUND OF DEC 22 4:00 PM (owner's go), Lab build started, not on a TV: Re-detect keeps "My TV is
      not HDR"; TV libraries have no Group by (Genre and Decade filters only); poster size window in
      the Filter panel look; theme-colour focus ring on person and collection cards; episodes-left on
      Home (home_show_counts.dart, one request after rows are up); Continue Watching Size (also Next
      Up); Add to / Remove from collection gone (remove_from_collection_dialog.dart deleted, owner
      told; collections, rows and favourites unchanged); player cast cards don't grow; setup sound
      line short names; Episodes list shows 3 whole rows and hides the controls; Right onto
      Audio/Subtitles/Playback opens the menu, Left goes back.
      Stale tests still import removed collection code (tests don't run in CI).
      Playlists: no code change; EmbX sends only name and titles, the server decides sharing.
      Release to EmbX (for the owner's tester) only after the owner says the Lab build is good.
- [ ] ROUND OF DEC 22 2:41 PM (owner's "go all"), in Lab build run 51154035059 (2271bca, started
      ~2:50 PM, analyze passed), with the flashing line fix below. Not on a TV:
      1 player title, eyebrow and clock at BK's size (menus unchanged); 2 "My TV is not HDR" is an
      On/Off switch; 3 setup: plain results, Glass On/Off on the color page; 4 Extra Large cards
      (setup, Settings; library chooser calls it "Largest"), libraries follow; 5 "Up next" follows
      any watched/unwatched mark; 6 Chapters, add/remove playlist and remove-from-collection windows
      in the menu look; 7 TV filters lose Content Rating, Resolution, My rating, Features, Source,
      group by Parental Rating and Folder view, saved choices dropped.
      Check too: libraries open and scroll as before, cast row in the player.
      Still old look: Stats, Queue.
- [ ] 1.0.125 RESULTS: all pass; title too large (done above). "Can't play this here" not seen.
      Newest First: owner wants it on BK once proven (separate BK chat). Dropped: GitHub Support
      request, clean poster art. Slimming toward BK-only code: yes, in slices (own chats, show the
      removal list first). Bookshelf media bar: recommended skipping, no answer.
- [ ] FLASHING LINE, cause found (owner's go Dec 22 2:33 PM): written, NOT built, not on a TV. The line is
      in the button's own tint: it stops at the pill's edge (IMG_0859), is darker on the black tint and
      lighter on the open white one, so a row is tinted twice. Skia draws a rounded fill in strips; the
      overlap itself is inferred (not reproduced off the Shield). TvTransportButton now clips a plain
      rectangle instead. Test: bright scene, no lines in Audio/Subtitles/Playback; open Subtitles, then
      Playback, no flicker; focus colour and outline as before.
- [ ] LAB BUILD started Dec 22 12:40 with ONE MENU LOOK, setup wizard, "My TV is not HDR",
      "Can't play this here", Newest First found without multi-server libraries, subtitles lifting
      above the title. Owner testing next; neither of the last two fixes is tried on a TV.
      The older entries below that say "waiting on go" for them are done.
- [ ] TEST RESULTS, Dec 22 12:18 (Lab 1.0.124): 1 pill jiggle passed, 3 library row fixed, 6 Newest First
      seems ok. 2 avatar: owner wrote "no button", meaning unclear, asked. 4 subtitles lifting: not
      checked yet (explained). 5: owner's video is the flashing line (inside the open Subtitles button,
      flickering, one height; the black-bar cause looks weaker, Stretch test still wanted); whether
      Settings value boxes work is unconfirmed. 7: Home cards never show the count by design
      (home_screen passes unplayedCount null, "BK's Home cards carry no unwatched count"); library,
      search and favourites should. Asked whether Home should show it too.
- [ ] TEST RESULTS, Dec 22 12:25: avatar passed, counts seen in show libraries. FLASHING LINE: stays
      with Aspect = Stretch, so the black-bar cause is ruled out; cause unknown (Opus, own chat).
      SUBTITLES: lift lands on the title. Cause (read in code): _syncSubtitleLift uses
      _bottomOverlayHeight, which measures timeline + buttons only, not the title above them
      (video_player_tv_osd _bottomOverlayKey). Fix proposed, waiting on go: measure the title too.
      NEWEST FIRST: no button on the WWE show (IMG_0854). Waiting on the Lab corner line
      ("Newest First: N libraries, M shows, ...") and whether WWE is in Sports (Replay).
      Settings value boxes confirmed (Poster size, 12:33). Still asked: count on Home posters?
- [ ] NEWEST FIRST, cause found by reading (Dec 22 12:35), fix waiting on go: offeredFor asks
      MultiServerRepository.listedLibrariesNamed, which is only filled by getAggregatedLibraries. With
      multi-server libraries off (default) the toolbar uses UserViewsRepository.getUserViews instead,
      so no library is found and the button never shows. Fix: take the names from getUserViews then.
      Home posters stay without the episode count (owner: libraries is enough).
- [ ] ONE MENU LOOK (owner's go Dec 22 12:07): written, analyze passed, NOT built, not on a TV.
      Hold Play, hold a card, More, show page and player pickers, Playback menu (BK order, no tick),
      quality list (lib/playback/quality_caps.dart), TV delay rows, Dolby Vision pill, old Moonfin
      wizard and its 3 tests removed. Tests were not run (analyze only).
      Still the old look, not in the pictures: Chapters, Stats, Queue, add to playlist/collection.
      Check on TV: real picture size per quality row (Info), focus in each menu, delay Left/Right.
      FLASHING LINE, likely cause, NOT proven: the bottom edge of a letterboxed picture. The video is a
      SurfaceView only as tall as the picture, so 2.0:1 to 2.4:1 films end at about y 940-1020 of 1080,
      inside the transport buttons (y 940-1028). PaddingRowMask covers the decoder's padding rows only
      when the height isn't a multiple of 8, so 800, 960 or 1600 get no cover. TV test: while the line
      shows, Playback > Aspect > Stretch. Line gone = this cause. Line stays = look elsewhere.
- [ ] ROUND OF DEC 22 10:06 AM (owner's go for 1-7): 1-6 written in bc5152c, analyze passed, NOT built.
      Right pill border drawn over it; avatar scrolls the least it needs; first library row never
      scrolls; subtitles lift by the controls' height (Media3 setSubtitleLift, Kotlin unchecked until
      a build); every Left/Right settings value opens a box on OK; Newest First reads in pages with a
      Lab line. 7: picture sent (BK black pill, 22 high), waiting on the owner's OK; one "Episodes left
      on posters" switch under Appearance replaces the two hide-count toggles.
      10:16 AM: owner OK'd picture and build. 7 in 38c6656, analyze passed, Lab build run
      51094859133 passed. Nothing tested on a TV.
      Owner's IntroDB key is theintrodb.org's. "EmbX Dec 21 v1" promote-or-wait unanswered.
- [ ] THIS BUILD (owner's go Dec 22 9:10 AM, not checked on a TV): help card always on in the
      Advanced sections, level with the rows, no caption bar there; gap above "My TV is not HDR";
      library lists mark the open library in the Selected colour, focus is ring plus faint fill, Down
      lands on the open one; "Audio re-detected" is a dialog.
      Avatar page scrolls only when the row isn't in full view (_reveal).
      Added at 8:59 AM: top bar tabs keep one size (TablineTabLabel); Newest First matches library
      names by letters only, the owner's is "Sports (Replay)".
      Dec 22 Lab build: every test done, all pass but the ones fixed here.
- [ ] TESTS OF LAB DEC 22 09:18 (15b090a). Pass: help box, gap above "My TV is not HDR", re-detect
      pop-up, open library in the lists. More Settings menu tweaks coming from the owner.
      NEXT ROUND (Sonnet), waiting on go: the bugs below but the flashing line and the player menu,
      plus items 1 and 2 of the owner's list. Bugs:
      * Avatar page: Up doesn't lift it until the row leaves the view. Scroll to the least offset that
        shows the row (atBottom clamped, no atTop).
      * Library: Down from the Sort pill to the first poster makes the page jump (_scrollToGridRow,
        or ensureVisible 0.15 in a grouped grid).
      * Flashing hairline in the player (IMG_0849): one-pixel line flickering at a fixed height across
        the open Playback button and the subtitles. Cause NOT known. OLD bug: the owner saw it days
        before this build, so not the subtitle brightness layer. Needs Opus, own chat.
      * Subtitles run through the player's buttons while the controls are up.
      * Player menu should match BK (goes with the owner's list, item 3).
      * Newest First still missing from the show's own page (its button row, after Subtitles). Cause NOT
        found by reading. Read the library's shows in pages (startIndex/limit, not one request with no
        limit) and add a LabTimer.note: libraries matched, shows read, whether this show is in them.
      * Top bar: the right-hand pill still jiggles: _TablinePill has the same 2.5/1.5 border as the
        tabs had; draw it as foregroundDecoration too.
- [ ] OWNER'S LIST (Dec 22 9:00 AM), look at each and propose: (1) Settings rows stepped with
      Left/Right open an OK pop-up instead; (2) remaining-episodes number on show posters: a Settings
      option under Appearance, BK's look (CardWatchStatusBadge.kt: black 65% pill, white number, as
      tall as the green check), show the owner a picture before building it; (3) the menu from holding Play, the player's menus and the subtitle
      menus use different fonts and looks: make them one.
- [ ] DEC 22 MORNING (owner's go for the Lab build, Dec 22 7:46 AM): nothing checked on a TV yet.
      Done: Advanced help card (embx_row_help.dart, embx_advanced_help.dart; owner wants an Opus
      review before the build), Preview Segments row removed, Up from a library lands on its tab.
      Owner's picks (Dec 22): Collections page and Subtitle Brightness, both written, for the same
      build; "can't play" card later. Collections: first 40 kept on the device
      (first_screen_store.dart), shown while the server answers. Brightness: SDR/HDR/Dolby Vision
      rows (BK's), 10-100%, dims text, ASS and picture subtitles (Media3VideoView
      setSubtitleBrightness); player Appearance shows the row for the picture on screen.
      Emby never fills VideoRangeType, so HDR checks read the stream's own fields now
      (subtitleDynamicRange); "Dim controls in HDR" (Advanced, Player) did nothing before this.
      Opus review of the help card done: rows are keyed by their help, so Re-detect Audio keeps focus
      when Manual's format rows go away. Tallest card 442 of 503 px.
      RECAPS (own job, after this build): "Auto-skip recaps" stays but never fires yet, Emby marks only
      intro and credits. Plan: embx-helper asks TheIntroDB (GET api.theintrodb.org/v4/media by tmdb_id,
      season, episode; key optional, 100k/day with one) and caches it; app asks in the background at
      play start; Emby's own times win, TheIntroDB adds recaps and fills gaps. Owner has a key from
      Silo: Cloudflare secret, never in chat; confirm it is theintrodb.org's (idb_ = introdb.app).
      Owner saw no Skip Recap on Dec 22. If the server has the TheIntroDB plugin, recaps may be
      chapters named "Recap (TheIntroDB)" that EmbX could read directly: check Plugins first.
      Newest First (Sports Replay shows): button after Subtitles, Selected colour when on, flips season
      tabs and episodes, opens on the newest, saved per show (newest_first_shows.dart, one request for
      the library an hour); Play stays on the episode up next. Specials go last.
      TheIntroDB plugin is in Emby's catalog, not installed: scans the whole library, writes chapters
      into it, needs a restart and the friend's OK. Helper recommended instead (owner's call).
      One forum user's scan matched about 9% of TV, so test some of our shows before building it.
      Lab build run 51062664481 (813dbfa).
      Also noted: Storage row's subtitle mentions downloads, which are off.
      Later: "Up next" look, and the tag stays on the wrong card after an episode is marked unwatched.
- [ ] DEC 22 ANSWERS: BK Settings confirmed on TV. "Up next" look needs work (waiting for a photo).
      Approved for this round's build: Up from the library's Sort pill lands on the current library's
      tab, not Home (top_toolbar _focusNavbarCallback). Weekly cleanup now on main (4c42df5), first
      scheduled run Mon Dec 28; it covers Lab and EmbX (one repo).
      Waiting on owner: go for the Settings audit and Sports Replay plan; which small fixes
      (Collections page opens from a saved list; "can't play" card for DV profile 5; Subtitle
      Brightness row).
- [ ] SETTINGS: BK LAYOUT (owner's go Dec 21): 09098e5 on lab, analyze passed. NOT built into Lab yet
      (waits for the owner's go; the "Up next" restyle may join). Not checked on a TV.
      Plan: https://claude.ai/artifact/UamWE5GySoLnDBM9mLimbA. Same round: BK tab lettering
      (TablineTabLabel: unselected white 62% Medium, no shadow). Value box = SliderPreferenceTile
      opensBox. Retired rows reset once on TV (resetRetiredTvSettings). Report an Issue is behind
      _reportIssueRow. mpv leftover code not deleted (ask first). Help box is the round after.
      Test notes saved to embx-config for "EmbX Lab Dec 21 23:09" and "EmbX Dec 21 v1".
      Avatar page item: owner says done.
- [ ] "UP NEXT" TAG (owner's go Dec 21 11:54 PM): BK's white tag under the still, above the title
      (upNextSlot keeps titles level). Built into Lab with the BK Settings (run 50976309292, passed).
      Not checked on a TV.
- [ ] ROUND 15 (owner's go Dec 21 10:08 PM): b9e696c, analyze passed, Lab 1.0.118 built (run
      50963910232).
      Fixes after Lab 118 (owner's go Dec 21 10:58 PM): 4bc4c21, analyze passed. Library focus no
      longer jumps back to a poster on each page load (_restoreGridFocusIfLost); Down from the top bar
      lands on the Sort pill (focusDetailsPlayButtonNotifier); darker direction text on the focused Sort
      pill; show page current episode: no outline, dark "Up next" pill; What's new also shows for people
      updating from builds without it (package_info installTime vs updateTime). Up from Sort still goes
      to Home (owner didn't answer). Lab 119 + release build 120 started Dec 21 11:06 PM; release is a
      pre-release for the owner to mark Latest. What's new notes drafted, NOT saved until owner OKs. Owner kept all three extras (no library title/search on TV, Group by pill, Poster
      size in Filter > Options). Rule again: changes beyond an approved plan get asked first.
      Library (TV): BK page top in library_bk_panels.dart. Top bar stays (NavigationLayout, pinned,
      library tab selected; tapping the open tab does nothing), Sort pill "Sort · Release Date Newest",
      Filter pill with count, Clear filters, Group by (EmbX-only). Sort panel = BK list less what Emby
      can't sort (one community score for IMDb/TMDB, no RT audience, no progress); picking the current
      sort flips it, one reload. Filter panel: list -> values, applied in one reload on close (VM
      filterDraft/applyFilterDraft). BK facets Emby serves: Genre, Decade (years), Watch Status (+
      Favorited), Content Rating, Resolution, Audio/Subtitle Language; EmbX extras after them. Left out:
      Dynamic Range, Country, Original Language (no Emby filter), Studio/Network (thousands of
      companies, needs search; ties to the Group by rethink), Match Any (Emby only matches all),
      Watchlist. Options: Preserve sort & filters (embx_library_preserve_browse), Poster size, Reset,
      Done. Library search field and title gone on TV (top bar has Search). New sorts: Year, Latest
      Episode Air Date, Resolution, Bitrate (Emby ProductionYear, LastContentPremiereDate, Resolution,
      TotalBitrate).
      Player: Episodes panel playing row has a "Now playing" pill (Selected colour) on its thumbnail,
      text dimmed, no tint; focus ring is the only outline. Delay: TrackPicker.prepareDelay loads the
      lines with the menu still up, then the menu swaps to the box in one step
      (_tvOpenDelay); focus goes back to the Subtitles/Audio button on close.
      What's new: widgets/embx_whats_new.dart reads whats_new["<release name>"] from
      embx-config.json on the embx-config branch (created Dec 21 with an empty "whats_new": {},
      owner OK'd; notes drafts go to the owner before saving); build passes
      EMBX_LABEL. Fresh install counts as seen.
      Pills: person page tabs (NouveauSegmentedSelector, also the nouveau season selector) and the
      Favorite button draw BK pills on TV; calendar Upcoming/Recently aired tabs rest in BK colours.
      Not checked on a TV: all of it.
- [ ] ROUND 14 (owner's go Dec 21 9:15 PM): 298cd94 + 24f0d76 on lab, analyze passed, Lab build started.
      Home: back from Settings or the avatar menu keeps rows and focus (no return refresh unless
      something played: lastStopReport identity; _onSettingsPanelOpenChanged no longer re-picks first
      focus once Home had focus; a popup pushed with focus outside rows counts as from the navbar).
      Up into the top bar keeps the selection, so the banner title/episode line/badges stay
      (_moveFocusToNavbar). Back = HomeRowListState.stepBack: any card -> first card of the top row ->
      navbar -> exit confirm (_backLeavesNotifier drives QuickReturnWrapper). Other main screens are
      pushed (navigateTopLevel), so Back pops to the page before.
      Player: subtitle delay waits up to 400 ms for the track's lines and is sized once (no
      FutureBuilder placeholder; the old one reserved the timeline, then shrank when a track had no
      lines). Audio delay and DV card have no async content. DV card: takes focus on show, stays while
      focused, closes when focus leaves / OK (0.8 s after the switch moves) / Back, returns focus to
      the node it took it from; 5 s auto-close only if it couldn't take focus. Remember switch drawn
      as a Settings row (EmbxSwitch). Subtitle search/download/loading: one PlayerNotice pill
      (widgets/playback/player_notice.dart) at top centre, accent spinner, steps replace each other,
      outcome fades after 3 s; corner "Fetching subtitles" and the big buffering spinner are hidden
      while it shows; download now waits for the track switch before "X selected". Focused transport
      button labels w700. SlidingPillTabs: separated (BK) pills on every TV strip; search field focus
      ring = accent. Long-press menu: no Add to collection (dialog file removed).
      Weekly cleanup .github/workflows/cleanup.yml (BK copy, build.yml, never Latest or lab-latest):
      on main since Dec 22 (see DEC 22 ANSWERS).
      Not checked on a TV: all of it.
- [ ] ROUND 13 Emby-only cleanup (owner's go Dec 21; resumed Dec 22). Pushed to lab, Lab build on the
      owner's go. Gone: Jellyfin, Plex, Silo, Seerr/Jellyseerr, books, music (player, mini players,
      lyrics), games/emulator/RomM, Arcade, SyncPlay, Watch Party, Quick Connect, Radarr/Sonarr Home rows,
      Jellyfin-only admin pages (Library display, Resume, Trickplay, Repositories), Kids "My Games",
      Bookshelf media bar style, Media type badges setting, server shuffle/server section rows. Chart
      rows show owned titles only. Notification rows kept (new media, recordings, quiet hours) in
      lib/preference/notification_preferences.dart with the old seerr_* keys, so saved choices stay.
      Delay + DV frames: EmbxPanel.playerFrame now fits its contents (vertical 16 + panel padding 8 on
      top, same in all three). Audio Delay "None": code already draws both delays' value in
      AppColorScheme.accent through the same DelayFooter; owner's 1.0.113 audio photo shows a lighter
      panel, so it may be an older build: check on this build. 131 tests for removed features deleted;
      ~90 other tests still import removed code (tests don't run in CI). Settings layout proposal sent,
      waiting on the owner; don't reorganize until approved.
- [ ] SETTINGS ROUND PART 2 (owner's go Dec 20 10:57 PM): 0dd02a9, 945713e, 786f554; analyze passed,
      Lab build 113 (run 50726005214) started. Info out of the Playback menu (_tvInfoReturnRow gone).
      Avatars: assets/avatars now headshot-1..25.webp (512 px, ~840 KB; old 32 removed, masters stay in
      project files), bkAvatars generated, picker has no name line, old picks read as none. One avatar
      per TV (key embx_local_avatar). Down from clean playback opens the controls on Play/Pause (skip
      prompt still first). DROPPED by the owner: "Who's watching?", Switch User, any per-person
      edit/PIN/remove. Emby here has no profiles: never add profile features. Delay + DV boxes: owner
      says better but not perfect; coordinator asking what's off. Don't touch until told.
- [ ] SETTINGS ROUND PART 1 (owner's go Dec 20 10:16 PM): 0bbf0f8 + 7f6f658, analyze passed, Lab
      build 112 (run 50721521335) started. Rail: Display & General, Playback, Subtitles, Account &
      Family, Advanced, Support & About. Change Avatar moved to Account & Family; rail profile is a
      plain indicator. Advanced = 5 pages (Video & Decoding, Audio, Player & Routing, Segments &
      Queueing, Subtitles; owner OK'd the Subtitles page). Border Style is a picker (segments left the
      title no room). Source Code hidden; Diagnostics stays Lab-only (owner OK'd). Caption bar no
      longer repeats the section line. Lab: Diagnostics "Show Lab readout" switch (key
      embx_lab_readout, default on). Small fixes: EmbxPanel.playerFrame 560x210 for both delays + DV
      card (contents centred, delay title 18 on TV); Home title back to tvPx 88, InfoArea TV height
      280 (was 250); TV person page has no Display button (nouveau_person_hero); Connect drops "Works
      with any Emby server.", hint "Found in your BK Client Area". Not checked on a TV: whether
      Background Opacity's title fits beside four segments (only shows with Box). Part 2 (avatars,
      Who's watching, Switch user) waits for the owner's go.
- [ ] ROUND 13b follow-up (owner's go Dec 20 9:34 PM): e7c780a + 33a71cc, Lab build started. Connect
      dialog "Connect your BK Emby Server" / "Find your server address in the BK Client Area." / "Works
      with any Emby server.", choice line "Found in the BK Client Area" (hard-coded in
      add_server_dialog). Person page: newest first on TV, Display button only without a heart.
      Poster captions (nouveau_poster_card) wrap to 2 lines, no marquee, solid strip (no blur). Delay
      bars + DV card one width (EmbxPanel.playerWidth 560). Playback menu: menuBottomInset 104, rowHeight
      37. Home overview tvPx 29 (was 32), show page 15 (was 16), Airs pill 1.25x, Home title 74 when it
      wraps (was 88). Mock-ups: embx-mockups/round13b-a.jpg, -b.jpg.
- [ ] ROUND 13a (owner's fix list, go Dec 20 8:32 PM): 3b749eb, 8d66919, 012ceab; Lab build started.
      Sign-in, server list, Add Server on Theatre Glass (EmbxPanel in embx_settings_style.dart,
      LoginBackdrop = EmbxSettingsCanvas on TV), Emby-only address wording (all l10n) and probe error.
      Person page (nouveau person content): credits as a grid of LockedFocusRows on TV, 4K/HD folded
      (ProviderIds + foldCopies in _loadFilmography), Group multiple roles removed (Seerr only).
      Player: both delay bars at the top in EmbxPanel (playerFill near black, 480 wide), controls
      hidden while open (_delayOpen); DV card same width/spot/panel. Playback menu: Picture / Playback
      / More (Chapters, Episodes, Info, Stats). Movie Version: PlayVersionFinder counts the playing
      copy. _showControls only setStates when hidden (was a full player rebuild per key). Keyboard:
      TV default Glass + Keyboard row in General.
      NOT DONE, need owner input: person bio "scrolls left" (nouveau overview has no marquee; ask
      for a photo or video); person backdrop not following focus (code path looks right; recheck on
      this build); top bar pills match in code; red/TMDB badges at top right of person page sit under
      the right pill (source widget not found yet).
- [x] DUNE START FIXED (0294ebf, Lab build on owner's go Dec 20 21:19). Owner's A/B: early download
      on 4K 12.99 s, off 4.83 s; 1080p off 3.56 s (was 10.3 s). Moonfin's StartupPrefetch (4
      connections into a cache the player blocks on) held the start; removed with the page-open index
      prefetch, the Lab switch and its timing lines. Upcoming episode cards: air date pill 1.5x, no year
      unless >300 days out. Owner asked to also send it to EmbX (release): release is at Round 8, so it
      would carry Rounds 9-12. Owner said release now (21:24). release moved to lab (9ccfbb2); Lab build
      and release build both passed: pre-release build-109 "EmbX Dec 20 v1". Owner promotes it at
      https://github.com/Dj3mbe/EmbX/releases/edit/build-109; promoted, now latest (checked Dec 20).
- [ ] ROUND 12 FOLLOW-UP (2aeaf3a), Lab build on the owner's go (Dec 20). Test 1 of 5ec1da8: kept pages
      instant; Dune slower (16.5 s; 12.1 s; 12.5 s with EAC3; 10.9 s from the start, so resuming adds
      ~1.5 s and TrueHD isn't the cause; TV mode change only 0.9-1.7 s). The sound opened twice (TrueHD
      then EAC3), so loading with audio off during the switch was undone (Media3VideoView back to
      13a6df0). New Lab line "Steps: opened · tv · decoder · sound · playing · picture" times each
      start step: read it on Dune next. Version/Audio/Subtitles placeholder on a Continue Watching open:
      the kept episode (with files) now wins over the card's. Back from Avatar returns to Change avatar
      (settings_side_panel _returnToProfileRow). Owner said leave the dark fade as it is (mock-up
      embx-mockups/fade-shift.jpg). Cold start baseline: saved rows shown 1.63 s, all rows 6.63 s.
- [x] ROUND 12 pushed (5ec1da8) and tested Dec 20 (see follow-up above).
      Show pages: last 20 Movie/Series/Season/Episode pages kept in memory (item_detail_view_model
      _keptPages, saved on dispose, watched marks patched from userDataSync), drawn at once and
      refreshed quietly; Lab line "Page ready (kept)". Continue Watching opened the show with no
      card (grey skeleton): it now draws a series copy from the episode (name, parent art, TMDB id
      from CleanBackdropService.knownShowTmdbId), so the clean backdrop shows at once. Similar and
      reviews load after the page settles. Seerr/Silo checks already return at once on Emby.
      Movie start: on a TV mode switch the file start was held until the TV settled (quiet 1.5 s,
      up to 8 s) and only then started loading (Media3VideoView). Now it loads during the switch with
      audio off and decoders gated, then opens both (releaseHeldFileStart). Lab line "Play: TV mode
      change took Xs". If the start is still slow, read that line against "first picture".
      Small: score before Season on the show info line; avatar grid reachable again with Right from
      the profile row; DV card shows 1 s after playing, top right, near black, 5 s, takes focus only
      with controls down; speed test value is one number, caption "4 at once: N Mbps · measured T".
      Baseline for Round 13: Lab APK 81.8 MB (1.0.102), release 79.2 MB; cold start from the Lab
      "Start:" lines on the Shield.
- [ ] ROUND 11 BUILT (c2a8ad2, run 50580804392, 1.0.102, "EmbX Lab Dec 19 23:29") on the owner's go;
      owner tests in the morning. What changed and what to check:
      Sign-in: Add Server reads "By address or with Emby Connect", Emby icon only
      (add_server_dialog.dart, app_en.arb + app_localizations_en.dart). Focused Emby Connect
      field text uses readableOnFocusFill (credential_field.dart). After a Connect sign-in the
      saved name is the server's /Users/{id} Name (emby_connect_service.localUserName); every
      start also refreshes the stored name from the server (session_repository
      _refreshServerUser), so the owner's existing email name fixes itself.
      Emby Connect PIN sign-in (old connect.emby.media/service/pin flow): not checked yet.
      Splash pause: launch window is plain dark like BK (drawable*/launch_background.xml, logo
      removed; embx_launch_logo.png now unused, kept). Video re-rendered with the logo fading in
      0.1-0.5 s as the rays open (script /home/user/splashwork/render3.py, session only: redo
      from BK's startup_splash_hd.mp4 + render2.py's radial fill). StartupSplashVideo.prepare()
      runs before super.onCreate (player built, file loading), show() after; playback waits on
      onRenderedFirstFrame so the fade-in is never played out before it's on screen.
      Show page: the episode's score is on the info line (one score; MDBList has none per
      episode); movies keep their score line.
      Avatar page: first row scrolls the page to the top; other rows centre (avatar_pack_page).
      Posters: Compact = old Medium, Standard = old Large (new default), Large = Extra Large.
      Version button: no theme colour in EmbX's row (isActive off when embxRow).
      Dolby Vision on a box or TV without it: no dialog, no server transcode; HDR10 plays and the
      player shows a card (playback/tv/tv_dolby_vision_notice.dart: EmbX's own spectrum-glass
      badge, "This device can't play Dolby Vision." when the box has no DV decoder, "Your TV
      can't show Dolby Vision." when it has one but the display chain doesn't, Remember switch =
      setting "Play quietly"). Shown for any DV title when the setting is "Show a notice"
      (default). Profile 5 (no HDR10 base) still asks the server (4K transcoding is off there,
      so a 4K P5 file will likely fail: tell the owner if it happens). Settings: DV fallback is
      "Show a notice" / "Play quietly", no "Prefer server transcode".
      Report an Issue opens the support Discord (same link as Need help?).
      Speed test: one download (Auto uses it), then four at once, shown as
      "41 Mbps (4 at once: 96)". Takes about 15 s.
      To check: cold start (dark, then logo + rays, no frozen logo); Add Server wording; Emby
      Connect field; profile name; a show's info line score; avatar grid up/down; poster sizes;
      a DV title (card, Remember); Report an Issue QR; speed test.
- [x] ROUND 10 built (run 50573099296) and tested Dec 19: movie page great, splash better but a
      pause, avatar scroll broken, one score per episode (see Round 11).
- [x] ROUND 9 built (run 50565860173) and tested Dec 19 (see Round 10 above).
      Round 8 tested Dec 19 (run 50556370811, 8f175cb): Up opens Info / Down controls is good;
      Home jump not mentioned. Owner's other findings and what round 9 does:
      Splash: BK's real video (silo-android res/raw/startup_splash{,_hd}.mp4) with the BK badge
      rebuilt out (rays are radial: each angle sampled just outside the badge) and the EmbX
      logo (assets/images/logo_and_text.png) laid on with BK's timing. Owner OK'd the preview.
      Files: android/app/src/main/res/raw/embx_splash{,_hd}.mp4 (720p30 / 1080p60 tiers, picked
      by decoder capability as BK does). Played natively by StartupSplashVideo.kt (TextureView
      over the Flutter view, added in MainActivity.onCreate, first launch only); Dart's
      StartupSplash.finish() calls channel embx/splash "finish"; it fades out once the video
      ended and finish came, 8 s cap. Flutter splash widget and embx_splash_rays.jpg removed.
      Render scripts were in the session workspace (render.py), not kept; redo from BK's mp4.
      Kotlin is only checked by the build: if the Lab build fails, read StartupSplashVideo.kt.
      Tulsa King "Switch to HD" froze the Shield (old AlertDialog over 4K video, remote stuck):
      buffering offers (HD copy, lower quality) are now a BK card in the player
      (playback/tv/tv_player_offer.dart), OK picks, Back closes, gone after 20 s.
      Legacy dialogs: every showFocusRestoringDialog draws BK's TvDialog look
      (ui/theme/bk_dialog_theme.dart: card, scrim, capsule buttons) and the app theme's
      dialogTheme is BK's card; 66 direct showDialog calls (mostly admin) keep old buttons.
      Scores: show page line shows the focused episode's TMDB score (season lookup the cards
      already made); MDBList asked for movies only. MDBList TMDB/Metacritic-user came as 0-10
      and printed "8%": percent sources now use its 0-100 score.
      Cast & Crew: up to 3 directors, 3 writers, then cast, BK vertical labels + hairline
      (detail_rows.dart _CastGroupDivider, embx_detail_sections.dart _castAndCrew).
      Re-detect display / My TV is not HDR answer in a dialog. Cinema Mode rows and Theme
      music rows hidden (_cinemaModeRows / _themeMusicRows in embx_settings_pages.dart).
      Avatar: "kept on this device" caption and status text gone; Left from the grid goes to
      the profile row. Chapter frames precached 10 s after trickplay info loads.
      Trending TV (TMDB list) row: Home cards no longer draw the unwatched count (BK has none);
      a show's hero takes its newest episode's resolution/audio (one extra request, after the
      350 ms rest, cached); hero score reads "IMDb" only when MDBList's IMDb score is known,
      else "★" (the server's CommunityRating is often TMDB's: Frisco King showed "IMDb 10.0").
      To check on the Lab build: splash on Shield + a weak stick; Tulsa King buffering card;
      episode score follows the rail; Cast & Crew dividers; HDR dialogs; Trending TV hero.
- [ ] ROUND 8 pushed to lab (9bd70d2, analyze clean), NOT built: owner starts the Lab build.
      Round 7 tested Dec 19 (build c2dc6a0): avatar can be chosen and shows on Home; splash
      turns but looked nothing like BK's; ratings parser works (many sources shown).
      Done in 8: Home hero (info_area.dart) reserves the date/cast line from the start (the
      detail fetch added it 350 ms later and the bottom-anchored hero jumped); show page scores
      on their own line under the info row (fixed height, minimalist_detail_content.dart) and
      gone from the episode info row (they were the series' scores, never per episode);
      Collections first in For You (top_toolbar.dart); player: Up opens Info, Down brings up
      the controls, in Info Up closes (after scrolling to the top), Down scrolls on (owner's
      call, BK to follow); avatar page: rail shows no section highlighted and the caption reads
      "Kept on this device only, never uploaded" while it is open; splash: rays re-rendered soft
      and tapered in bronze (assets/images/embx_splash_rays.jpg), fade in over 1 s, slow pulse,
      the light sweep no longer lights the whole logo at its start (it did: gradient stops
      clamped), BK's mp4 still not ported; chapter cards use the trickplay frame when the
      server has no chapter image (video_player_screen.dart _chapterFrame); Re-detect display
      and My TV is not HDR show their result on the row (a snackbar doesn't show over the pane).
      Left alone: Cinema Mode rows (they work only when the server has cinema intros; not
      proven dead). Owner asked what Trick Play, Follow Scrub, Pause While Scrubbing, Cinema
      Mode and Replace Skip Outro do: answered in chat; the code uses all of them.
      Not done, needs owner input: the 21 s first-picture delay (need the Lab line and which
      screen); theme music helper (Worker route, own Opus chat; tvthemes.plexapp.com is
      blocked from this workspace and from Plex-less apps); Collections page speed;
      Subtitles Brightness row; hiding Theme music when the server has none.
- [x] Round 6 built in Lab (run 50537225739, 93e803f). Owner tested Dec 19: Tulsa King shows 4K and lists both
      copies; Lab lines show; avatar bigger. Not done: the avatar (see Decisions) and the items in Next.
      4K label: resolutionFromStreams() now lives in util/media_source_summary.dart and is the
      one rule (width >= 3800 or height >= 2000 is 4K); versionHeadline(), the show page row
      and the Version list sort (pixels, not height) use it. The Tulsa King 4K file (7.10 GB
      HEVC, cropped wide) reads "4K", the HD copy (1.74 GB H.264) "1080P". Player Lab line:
      "Versions: 3 libraries, 2 found (4K 3840x1600, 1080P 1920x1080), no match in <series id>".
      Show page: _loadCrossLibraryCopies asked nothing when the show card lacked ProviderIds;
      it now fetches them as the player does and writes "Page versions: N here, M in other
      libraries" (or why it failed) to the Lab line. Read that line on the show before
      changing anything else; the show page popup showed one copy (the 4K, mislabelled) and
      not the HD one.
      Home avatar: 36 px in the clock pill (was 30; pill inner height 39), no focus zoom
      inside the pill. Speed test: the 4-stream read runs in a background isolate
      (auto_bitrate_service.dart _readDownloads); Lab caption ends "read off the UI thread".
      If the isolate fails (e.g. self-signed cert, HttpOverrides are per isolate) it falls
      back to 1 stream, then the short probes. If still ~40 Mbps, time a real media file.
      4K buffering: the stall watcher offers "Switch to HD" (once per play, TV, not in a
      group watch) using the Version lookup's HD copy, via _switchVersion.
      Support & About: Acknowledgements row opens Flutter's licence list (LicensePage).
      test/util/media_source_summary_test.dart: headline cases added (CI doesn't run tests).
- [ ] ROUND 7 pushed to lab (c597ff5, 7e8485d), NOT built: owner starts the Lab build.
      Avatar: device-only (data/services/local_avatar.dart, SharedPreferences key
      embx_local_avatar, not the synced settings, never uploaded). The top Settings row (name
      row, now "Change avatar") opens avatar_pack_page.dart; Account & Server "Profile picture"
      row hidden (_showProfilePicture = false, code kept). Shown in the Home pill and the rail
      row through ui/widgets/local_avatar_image.dart (server picture or initials until one is
      picked). Not removed: ProfilePictureService, user_menu_dialog, avatar_picker.
      Settings icons use the theme accent (rail rows, pane header tile, tile icon shells; Sign
      Out stays red). Show page reserves 3 description lines (cause: the header is bottom-
      anchored, so a shorter description pulled everything down). Collections library moved into
      the For You button (Favorites, Collections, Playlists). Watched episodes: BK's mark (green
      disc, black check, 0.35 dim, sized from the still like BK's TV rail). Splash: the 4 s
      stopwatch was a lazy static and started at the first finish() call, so the splash ran its
      4 s on top of the load time (up to 10 s); it now starts when the splash first draws.
      Owner says the splash still looks "kind of broken": ask what he sees (BK's mp4 splash is
      still not ported). MDBList: data/services/ratings_service.dart asks the helper
      /ratings/{imdbId} once per title (memory kept, 1 min rest on failure); the show page
      shows every source it returns in the info row in place of server IMDb + TMDB + critic.
      The Worker's answer shape was NOT checked (no key here): parser accepts MDBList's
      {"ratings":[{source,value,score}]} (or the bare list). Read the Lab line "Ratings: ..."
      on a show first. Owner plans to move the scores to their own row in a later build.
      Dec 19 test of the first round 7 build: green checks, accent icons and 3 lines good. Avatar
      could not be chosen (cause: opened from the rail, focus stayed on the rail row; fix: the
      push now calls _enterList()). Splash read as a still (rays turn 40 degrees now, one light
      sweep over the logo, logo static so the native hand-over doesn't blink). Ratings Lab line
      said "none for tt..." (helper answered, nothing parsed; parser reads more shapes and the
      Lab line now carries the first 150 characters of the reply). Theme music: server-side
      (owner's friend installs Emby's Theme Songs plugin; it saves theme.mp3 beside the media).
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
      Remote: Up from clean playback opens Info (changed in round 8), Up again or Back closes it, Down brings up the controls; Menu key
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
- [ ] Version row in the TV Playback menu (lab, not built). Lookup: tv/tv_play_versions.dart,
      started 3 s into each play (video_player_screen.dart _loadVersionsForCurrentItem), so
      neither the menu nor play start waits; movies by provider ids in one request, episodes
      through the show's sibling series like the show page; everything cached per season.
      Row shows only with 2+ copies and not in SyncPlay or a Watch Party. Pick =
      _switchVersion: full item fetched, queue rebuilt at the same index (episodes behind it
      follow into the same library for that season), same position, source pinned, audio and
      subtitles carried by language, Quality cap dropped; a thrown start error replays the
      copy left. Owner agreed Dec 19: later episodes follow the pick. Not covered: a copy
      that starts but then fails is handled by the manager's usual recovery, not by a
      return to the old copy; no Dolby Vision transcode prompt on a switch.
      Dec 19 Lab test: a show playing in 4K (HDR, Info says 4K) whose show page lists only
      1080 showed no Version row; the row found no second copy, and the show page found none
      either, so the player picks a copy the page doesn't list. Fix pushed: all matching
      episodes kept (was the first only), playing-item check by id (was object identity),
      and a Lab line "Versions: ..." saying how many libraries and copies the lookup found
      or why it failed. Next: read that line on the show before changing anything else.
- [ ] Built-in defaults from the owner's tuned Lab setup (export from Lab, built in).
      Untouched settings follow new defaults; changed ones never overridden; new row
      types arrive hidden; "Reset to EmbX defaults" in About.

## Cleanup plan (review of Dec 22, nothing deleted)
How it was measured: files followed from lib/main.dart through every import; 389,000 lines of our Dart are
still reachable, translations not counted. Files nothing imports are already left out of the APK, so
deleting them only tidies the repo. APK today 73.9 MB. Gains marked "est." need a build to measure: note APK size
and cold start before and after each round. One round per build; show the owner the file list first.

### Round 1: speed, no features removed
DONE night of Dec 22 (owner: "I need you keeping busy"), see Now: libraries redrawing on every D-pad move,
the image type request, the downloads database, engine and notification permission at start-up.
Left, each needs a go:
1. The Moonfin plugin check (/Moonfin/Ping, not installed on our server). A first sign-in can wait up to 3 s
   for it, once; later starts don't wait. NOT touched: it also decides the starting Home rows on a new
   install, so do it after the fresh sign-in test of default-home.json passes.
2. Playing an episode asks the server for the NEXT episode's details before the video starts
   (_hydrateEpisodeQueue), one request on every episode. Could move to after the start. Risk: medium,
   it guards autoplay against a missing next file.
3. A saved sign-in does a ping, then a user check, before Home shows its saved rows. Could draw the rows
   first. Risk: medium, sign-in code. Read the new Lab line "Start: signed in" before deciding.
Second audit, what else still runs on a TV: nothing big. The anime and poster badges ask for the missing
plugin at most once every 5-10 minutes; the ~3,000-collection scan, reviews, Apple and phone widgets
never run on a TV; the top bar's library list comes from memory.
Checked and fine, leave alone: Home (only changed rows redraw, no row built mid-scroll), show and movie
pages (kept pages, parallel requests), search.

### Round 2: nothing uses it (safe; Sonnet)
DONE Dec 22 (owner's yes, 11:53 PM), 677b58a: 174 files, 57,462 lines and 20 MB of pictures, exactly the list in
.task-notes/cleanup-round2-files.md. Not in Lab run 51250438742. To bring a file back:
`git checkout 677b58a~1 -- <file>`. Left:
4. build.yml: the iOS, macOS, tvOS, Windows, Linux and web jobs (about 950 of 1,413 lines) can't build, those
   folders are gone. Also scripts/ci, web and libmpv scripts, build-android.ps1. Risk: low-medium, it is the
   file that makes our builds: own commit, then one Lab build.
Also: 7 packages no code imports (json_annotation and the six *_tvos ones). NOT cupertino_icons or
sqlite3_flutter_libs, they are used without an import. rxdart, flutter_widget_from_html_core and
screen_brightness_*: check first. About 250 functions nothing calls, 33 of them in
live_tv_guide_view_model.dart: fix file by file, some are overrides.
5. Leftover settings: favoritesViewStyle, favoritesPosterSize, favoriteTypeFilter, two Radarr/Sonarr fetch
   times, liveTvLastChannelId, recordingsScope. 1,582 of 5,762 texts are unused (no APK gain, the
   compiler already drops them).

### Round 3: switched off but still in the APK (Opus)
1. Achievements: DONE Dec 23 (5eac252), 11 files with tests, see Now.
2. Downloads and offline: about 19,000 lines. Risk: HIGH, its services are wired into the player, Home and
   sign-in. In slices, screens first. Check first whether Emby's own TV app offers downloads
   (the never-less-than-Emby rule).
3. Live TV still reachable: about 7,000 lines, part of it in admin. Risk: medium, tied to player and deep links.
4. mpv player code, media_kit: about 6,400 lines. The mpv library itself is already out of the APK.
   Risk: medium-high, shares files with HDR and letterbox code. Playback tests on every device after.
5. Apple, desktop and web code: about 6,700 + 1,400 lines, plus seven *_tvos packages, window_manager, dbus.
   Risk: medium, many "if Apple" branches inside the player. Needs question 1.

6. Styles TV's Settings no longer offers: other banner styles (makd, gallery, banner, aya), top bar and side bar
   styles, seasonal effects, loading animations, theme layout trees: up to 12,800 lines, phones still use some.
   Stuck-style bug: FIXED Dec 23 (8e75437, one-time TV reset, see Now). The code itself is still there.
7. Settings pages only phones open: home_sections, external_lists, home_row_toggles, media_bar_settings,
   ratings_config and others. Check each for a TV way in first (search, Home layout).

### Round 4: languages (biggest single size win; owner's choice)
68 languages ship. Their texts are est. 8.8 MB for each of the two CPU types before compression; English is
0.18 MB. Keep the ones the owner's viewers use. Risk: low; a viewer on a dropped language gets English.

### Round 5: phone and tablet only, TV never shows it (needs question 1)
1. Admin area: 27,000 lines, hidden on TV. Lost: managing Emby from EmbX on a phone (Emby's web page does it).
2. Settings live previews and old setup previews: 12,100 lines; untangle first (settings, app start
   and setup share code with them).
3. Title page styles TV never picks for shows and movies: marquee, frost, premiere, quick_look, 12,400 lines.
   Keep minimalist (EmbX's page), nouveau (person), modern (playlist), spotlight and stage (EmbX's page
   borrows parts), kids. The person page still follows the saved style, so test one after.
4. Phone bar and side bar styles: 5,000 lines. The side bar can still be on on an old install: check first.

### Round 6: last, highest risk
1. Moonfin plugin sync itself: 5,900 lines, but 56 files use it. Round 1 item 3 gives the speed without this.
2. Cast and DLNA: about 3,600 Dart lines plus DlnaController.kt and Google's cast library. The player reads the
   cast state all over. A TV has little use for it.
3. Moonfin and Jellyfin wording in about 13 texts still used, mostly admin and downloads (go with those).

### Leave alone
LICENSE (EmbX is still a GPL-3.0 fork); the webview (trailers play in it); org.moonfin.* Kotlin package and
moonfin_* package names (hidden, renaming risks updates and settings); subtitle fonts; Dolby Vision and AV1
libraries; Kids Mode; TheIntroDB, TMDB, helper.

### Owner's answers (Dec 23)
1. EmbX may come to more than Android later: KEEP the phone, tablet and desktop code. Skip Round 5 and
   Round 3 item 5.
2. "Detach a fork" request: not sent, not urgent. When the owner is ready, give the steps one at a time.
   Never "Leave fork network".
3. Plex-style search: not now. Maybe in a week or two, as an option viewers can choose; BK's stays the default.
4. Languages: KEEP them, not everyone is English; should be like BK (Dec 23 6:15 AM). No English-only cut.
5. Stuck old styles fix: yes, done in 8e75437.
Before dropping any language (Round 4): supportedLanguageOptions (util/language_codes.dart) builds the audio and
subtitle language pickers from the app's own languages, so a dropped language would vanish there too.
Give those pickers their own fixed list first.

## Next
- [ ] PASSTHROUGH AUTO SILENT ON FORMULER (tester, Dec 26). Formuler Z12 Ultra: Passthrough on Auto gave no surround sound; he picked another option and TrueHD and DTS-HD/X played lossless.
      Auto follows the native probe (audio_capability_probe.dart, AudioPassthroughMode.auto). Hypothesis, not proven: the probe reports no passthrough formats on this box, so Auto decodes or stays silent.
      Ask first: build number, exact menu path, and which option worked. Not started; needs the owner's go.
- [ ] LIBRARY SORT: LAST PLAYED (owner, Dec 26). Add "Last played" to the library Sort menu, so series being watched sit at the top, as in Emby's official app.
      Check first: the playlist sort bar already has a last-played sort (LibrarySortBy.datePlayed, playlist_sort_filter_bar.dart); the library grid's Sort menu may not. Not started; needs the owner's go.
- [ ] SHOW SUBTITLES SLOWER THAN EMBY (tester, Dec 26). Subtitles on shows take longer to fetch in EmbX than in Emby's own Android TV app. Speed comes first,
      and EmbX must not do less than Emby's app. Ask: which device (Shield, Fire Stick, other), which show and episode, embedded or fetched subtitles,
      and rough times in each app. Not started; needs the owner's go.
- [ ] EXTERNAL PLAYER: a server error on "playback started" stops the film from opening (external_player_host_screen.dart awaits onPlaybackStart). Found with report #3, not reported by anyone.
- [ ] PHONE APP CLOSE TO THE TV APP (owner, Dec 25 17:01: "fix this permanently"; Duet/Opus). Includes the tester
      feedback: low contrast on the phone show/movie page, slow language/subtitle list scrolling. Media Bar is now
      off by default on phones (4e8b7c616). Owner has no phone: he needs pictures, testers check on phones. One app, no
      separate phone build. Plan and mock-ups first.
      LAB TESTS ARE FOR THE TV ONLY (owner, Dec 26 07:35): no phone tester has Lab, they only get releases. Never put a phone test in a Lab list.
      STEPS 1 AND 2: his Shield tests pass, and they are live for everyone in release build 178, so phone testers can try them now. STEP 3 ON LAB (his go Dec 26 07:36, 7f66d5a),
      LAB 1.0.179: his five Shield tests PASSED Dec 26 08:28. STEP 4 ON LAB (his go Dec 26 08:30), passed on Lab 1.0.180.
      STEP 5 WRITTEN AND CHECKED (his go Dec 26 11:34) on branch claude/phone-step-5, NOT ON LAB: it waits for his OK on the pictures and for his word on a Lab build. To put it on
        lab: take the branch's lib, test and tool changes, never its pictures/ folder. Step 6 on waits for its own go. Steps are numbered from 1, as he sees them.
      STEP 5, phones and tablets only: Home opens on what you were watching (first title of Continue Watching, else the first film or show): its picture, name, episode, time left and
        two lines of description (lib/ui/screens/home/phone/phone_home_top.dart). The words come from the TV's own band, so a change there reaches both. A tap does what its card does.
        WHO GETS IT: the TV's Details switch with Classic rows, which the default Home has on. A Home someone made their own keeps its top; the switch now shows on phones too
        (Home Sections, All rows, Details). Never with the Media Bar on, which has the top already.
        EVERY PHONE: rows spaced as on the TV, Continue Watching cards at the TV's size, headings as on the title pages, no play icon by Continue Watching (as in the mock-up), the
        arrow button only once you scroll, and a shade behind the clock while scrolling.
        COST: one more picture on Home, the one the title's page shows, so opening that page doesn't fetch it again. Its address is looked up once and kept 30 days. No other requests.
        CHECKED: 0 code errors, only the 178 old test failures, 13 TV pictures identical. home_screen.dart is shared with the TV, so it needs the Shield list below.
      SHIELD TESTS, STEP 5 (when it's in a Lab build): 1 Home opens as fast, with the same picture and details at the top. 2 go right along Continue Watching, then down the rows:
        the top follows each title, and moving feels as quick. 3 open a film and press Back: you're on the same card. 4 Back from a lower row goes to the top. 5 Settings > Home
        Sections > All rows: turn Details off and on again: the top goes and comes back.
      STEP 4, phones and tablets only: movie, show, season, episode, actor and collection pages follow the TV's, from the approved mock-ups (lib/ui/screens/detail/phone/). They use the
        TV page's data, buttons, sections and settings, so a change there reaches both. Everyone on a phone gets them; the style setting is hidden there (the TV keeps it).
        Play full width, then Start Over, Version/Audio/Subtitles, Watched, Favorite, More. No bottom bar on these pages, which also fixes Play being covered sideways.
        Episodes are a list that opens at the one up next; earlier ones fold behind a button. Tap the picture to play, the rest of the row for the episode's page, hold for its menu.
        The episode page had no mock-up: it follows the show page. Chapters, reviews and studios are no longer on phone title pages, as on the TV. Collections of over 30 stay a grid.
        Playlists, music and photos are as they were.
      STEP 3, phones and tablets only: 1 the TV's colours, mixed down to solid ones so nothing is blurred (phone_tv_colors.dart). 2 bottom bar Home, Movies, TV Shows, For You,
        Search; several movie or TV libraries ask which, For You holds Collections, Favorites, Calendar, Playlists. You is the avatar at the top of Home, and has every library and
        Settings. The bar now stays on library pages. No movies or no TV library: that tab is left out; neither: Libraries. 3 the default Home and its later changes (default_home.dart).
      WHO GETS IT (phone_defaults.dart, looked at once): colours where no colour setting was ever saved; Home where no row, style or merge was changed; the bar where no tabs were
        pinned, Libraries is on and Kids Mode is off. Everyone else keeps theirs, pictures identical (phone-kept-*).
      embx-config: not touched. Phones with this code read default-home.json like TVs do, once a day at most; older phone builds never read it. "Update the default" and "update theme"
        now reach phones too.
      ALSO FIXED: turning the phone on a movie or show page drew one bad frame (step 2's shade; it is in release build 178, and step 3 fixes it).
      PICTURES: `gh workflow run analyze.yml --repo Dj3mbe/EmbX --ref lab -f pictures=true -f against=release` runs the real app on a virtual phone and TV with a made-up
      library, lists every screen that changed and fails if a TV screen did (tool/pictures/README.md). Nothing of it ships. Mock-ups and before/after: Duet project
      files, embx-mockups/phone-* (phone-fix-* = steps 1 and 2). Branch claude/project-thread-2i80tr holds old runs: never merge it; it can go in the
      history clean start.
      WHY THEY DRIFTED: phones use other pages and defaults than the TV: `modern` title page (TV: embx, detail_screen_picker.dart), own colours,
      bottom bar, library, player buttons and Settings lists; EmbxSetup.prepare returns early off TV, so phones never get default-home.json.
      TESTER POINTS: 1. Contrast, FIXED: DetailTextShade (detail_backdrop.dart) puts a dark shade under the text and moves it with the page; sideways the page uses
      the TV's numbers. A bright film went from 1.4:1 to 8.4:1 or better, a dark one from 7.0 to 10.6 (4.5 is readable). Actor,
      collection and playlist pages on phones share it. The other nine title page styles are as they were (step 4 hides them).
      2. Slow lists, FIX WRITTEN, CAUSE NOT PROVEN: phones matched the screen to the film (24 a second) with no setting to stop it. Media3PlayerBackend.frameRateSwitching
      is now off unless PlatformDetection.isTV; the TV's setting, default and saved value are as they were. A phone tester has to confirm. 3. Media Bar: done;
      off for everyone who never picked a style, a picked style is kept.
      TV UNCHANGED: 13 TV pictures against the old lab (38ae74e59): 11 pages identical, the playlist page the phone code also draws included; player: same buttons. That TV
      playlist page has the same faint shade: left alone, his call.
      FOR GOOD: one shared set of colours, shading (with a floor), pills, buttons and rows for both; phone pages built from the TV page's parts; phone
      defaults follow the TV's; the picture check stays.
      TV CHECK, every step: TV pictures before and after compared, CI checks, then a short Shield list in that Lab build (pictures can't show speed,
      remote focus or sound). Each step gets its pictures before he approves it. One step per round. Phone testers get their list with the release that has it.
      1. [x] Picture check. 2. [x] Tester fixes (above).
      3. [x] Colours, bottom bar names and default Home rows follow the TV; anything a viewer changed is kept (above).
      4. [x] Movie, show, episode, actor, collection pages (above).
      5. Home top and rows: written, not on lab (above).
      6. Player buttons, language and subtitle lists. Medium to big, Opus. Risk: gestures, picture in picture.
      7. Library and search. Medium, Sonnet. Risk: big libraries, letters down the side.
      8. Settings, You menu, sign in, calendar (mock-ups of the last three first). Medium, Sonnet.
      SPEED REPORT 2 touches the same files (its 1, 3, 4 and 8 with step 4, 2 with step 6, 5 with step 7, 9 with step 5): do its fixes first, never at the same time.
      STILL OPEN, with my pick: (a) bottom bar Home, Movies, TV Shows, For You, Search: yes. (b) phone users who never changed their look get the TV's
      colours and Home: yes. (c) hide the ten old title page styles on phones: yes. (d) Home's top shows what you were watching: yes.
      (e) tablets get the phone design, wider: yes, own pictures first.
      SHIELD TESTS, STEP 3 (this Lab build): 1 Home opens with the same top bar, rows and colours, and scrolls as fast. 2 Settings > Appearance > Theme Colors: another accent shows at once,
      then put yours back. 3 Movies, TV Shows and For You open from the top bar, and Back goes Home from each. 4 Movies > Browse: down to the last row, it shows whole. 5 close EmbX and
      open it: your Home and colours are still there.
      PHONE TESTERS, NOW, ON RELEASE BUILD 178 OR NEWER (step 2): 1 a bright film and a dark one: every line reads, also after scrolling down. 2 on the phone that was slow: play a film, open
      Audio, then Subtitles, and scroll: smooth?
      PHONE TESTERS, ON RELEASE 1.0.181 (step 3): 1 change nothing first: gold and dark colours, the five tabs, Continue Watching then Recently Added TV Shows on Home. 2 tap each
      tab; Movies asks which library, Back goes Home. 3 the avatar at the top of Home: account, Libraries (all of them) and Settings open. 4 a phone with its own tabs, colours or Home
      looks as it did. 5 Home and Movies scroll as smoothly as before. 6 turn the phone on a movie page: no flash.
      PHONE TESTERS, ON RELEASE 1.0.181 (step 4): 1 open a movie: Play, Start Over, Watched, Favorite and More all work. 2 the sliders button: pick another version, audio and subtitles,
      then Play: it uses them. 3 a show: change season, tap an episode's picture (plays), tap its name (opens its page), hold it (menu). 4 open an actor and a collection, and a film from
      each. 5 turn the phone on a movie and a show: Play stays in view. 6 Back always goes one page back.
      PHONE TESTERS, AFTER THE RELEASE THAT HAS STEP 5: 1 Home opens on the title you were last watching; tap it: its page opens. 2 watch something else for a minute, go back to Home: the
      top changes to it. 3 scroll down and up fast: as smooth as before, and the picture is still there. 4 a phone with its own Home has no top, until Details is turned on.
- [x] (on lab, not built) WHAT'S NEW ON TWO PAGES (owner, Dec 25 16:34): like BK (silo-android cbdd7d8) when notes run past six lines. EmbX cuts at 6 (embx_whats_new.dart _maxLines), 1.0.170 too.
      Next update, small, Sonnet. The blue-eyed cat went into release build 171.
- [x] COLLECTIONS HOME ROW (owner, Dec 25 13:22): up to about 250 collections, sorted like the Collections area (A to Z; canSort is false for boxsets).
      Now: first 15 newest-first by premiere date, 15 more on scrolling, cap 100 (_maxItems, row_data_source.dart). Change ONLY the row with id 'collections':
      name ascending in loadCollections and loadMore, cap 250. Don't change the collectionsRowSortBy default: pinned collection rows use it too. DONE, he passed it Dec 25 14:15 (42c9990, stops at 240).
- [x] REMOVE AN ADDED HOME ROW (owner, Dec 25 11:37): Home Sections can only hide a row you added; he wants to take it out. home_layout_screen.dart has show/hide, up and down only,
      so every row ever added stays at the end of the list, hidden. DONE, he passed it Dec 25 13:08 (65cf53f, Lab 1.0.168): a bin button in Edit on added rows (never built-in or library ones), asking once; Add row brings it back.
- SOMEDAY (owner, Dec 23 9:02 PM, just an idea): a separate copy of EmbX as a side project where all Moonfin code is
  rewritten, while EmbX itself carries on. Told: Silo's code (AGPL) counts too, so screens there need writing fresh.
- [x] (on lab, not built) SPINNERS (owner, Dec 23 8:04 PM): find a better spinner and use that one everywhere.
- [x] (on lab, not built) YOURS / DEFAULT (owner, Dec 23 8:04 PM): needs a closer look, probably a redesign. Mock-up first.
- [x] (on lab, not built) SHUFFLE PILL WORKS ONCE (Lab 1.0.147, owner Dec 23): back in the library after a shuffle, pressing it again does
      nothing until the library is left and reopened. Likely _shuffle (library_browse_screen.dart) waiting on a push
      that never completes, leaving _shuffling set. Small fix, waits for go.
- [ ] START TIME (owner, Dec 23: felt much faster before). See SPEED REPORT, top. Lab photo (1.0.147, before the early start), One Battle After Another 4K direct: 7.68 s
      (server stream 1.75, TV switch done 2.9, 11 MB read by 5.2, end-of-file read 5.4-7.0, picture 7.7). This round
      touched nothing in playback; no earlier time for this film to compare.
- [ ] 7 NEW AVATARS (owner, Dec 23 8:27 PM): headshot-26..32 on lab, all 32 shuffled in the picker (8 x 4). NOT BUILT:
      goes in the next Lab build; test that the grid scrolls to all 32 and the old pick is kept.
- [x] (on lab, not built) HOME SECTIONS REDESIGN, mock-up liked (owner, Dec 23 8:17 PM). BK's header (Edit, Done only);
      then cards: "Home layout" with a Yours / Default button (Default still asks first; replaces the "Home: yours" card),
      Next up, "Add row" with a + button, then the rows; all buttons in one right-hand column. Same build: Shuffle fix,
      brighter Calendar glow. Ask: does "add the feature" include BK's per-library pages down the left (new feature)?
- [x] (on lab, not built) HOME SECTIONS FOCUS (owner's video, Dec 23 8:05 PM): Down from Add row skips Use Default and lands on Next up,
      and Up goes back to Add row. The focused button's dark text also films very faint (may be the camera; asked).
      Part of the Yours/Default redesign. Waits for go.
- [ ] SIGN IN FROM A PHONE (owner, Dec 23 7:31 PM: look at it sometime, not now): an easy, secure way to sign in on the TV
      without typing a password: a PIN code, an authenticator app, or a QR code like Silo's, scanned by someone who has
      Emby on their phone. Not researched: find out first what an Emby server and Emby Connect really offer.
- [ ] (storage limit fixed Dec 26, see HELPER ON D1 under Now) HELPER USE (owner's photos, Dec 23): 740 requests in 24 h (free limit 100,000 a day), 226 KV writes (limit 1,000), CPU P99
      5.9 ms (limit 10). Free plan: over a limit fails until 00:00 UTC, no bill; failed writes don't stop answers.
      Before sharing EmbX widely (not agreed yet): keep answers longer (TTL_SCHEDULE 12 h -> 24 h with the next helper
      change), protect the helper key, which ships in the app, and check MDBList's daily limit.
- [x] (on lab, not built, see Now) CAMS IN COLLECTION ROWS: with the cams library hidden, its films still showed in collections added as
      Home rows (seen on Dune: Part Three in Trending Movies, Dec 23). Parked over the extra requests; the answer is now kept a day.
- [x] (on lab, not built) An old 4K movie (1984) spins forever, no message, had to stop it (owner, Dec 23). Title and device not yet
      given; 4K transcoding is off on the server. Player bug: Opus.
- [x] (on lab, not built) A library turned off under Top bar still showed in the Home ROWS until it was toggled on and off again
      (owner, Dec 23, Fire Stick on release 1.0.141).
- [x] (on lab, not built) CALENDAR in For You (owner's yes, Dec 23): upcoming episodes of shows on the server, no movies. Duet, mockup
      first, wait for go.
- [x] Home "Replace your Home?" dialog: rename "Use BingeKings Home" to "Use Default", beside "Keep mine" (owner, Dec 23).
- [x] FIXED, gone on Fire Stick and Shield (Dec 23): FLICKERING LINE on the player's pills is back (owner, Dec 23, Lab 1.0.140). The Dec 22 fix (clipped fill in
      TvTransportButton) looked fixed then and is still in the code. Clip IMG_0910: a thin line low in the OPEN Audio
      and Subtitles pills, one screen height, comes and goes. Cause not known (the clip did not stop it). PROPOSED,
      waiting on go: make the open pill's fill opaque, so no doubled row can show (Sonnet).
- [x] (on lab, not built) LIBRARY PANELS STILL ENGLISH (left from L6, Dec 23): the pills are translated; the Sort and Filter panels
      inside are not (SORT BY, FILTER BY, Genre, Decade, Watch Status, Rating, Any, OPTIONS, Preserve sort &
      filters, Reset filters, All filters, Done). Also the show page's gap dates use the device's date format.
      Haiku/Sonnet, small.
- [x] (all built, see SPEED REPORT, top) HOME LOAD (Job 2): first Lab lines per row type and a request count; then defer rows below the first
      screen, remember TMDB matches 24 h, share the since-you-watched list, skip the missing-plugin
      collection order call.
- [x] (done, passed on the Shield Dec 23) Home button while on Home reloads every row; BK jumps to the top instead (Job 3 H1). Sonnet.
- [ ] BK parity top 10 in .task-notes/job3-bk-vs-embx.md (Up Next screen, show synopsis, HDR/DV on-off,
      seek chips, intro undo, collection row, search bundle, box-set page, calendar week view).
- [x] (on lab) test/preference/screen_poster_size_test.dart refers to removed seerrPosterSize; tests aren't in CI.
- [ ] SEARCH SPEED (owner's go Dec 22 11:16 PM, coded, NOT built): pause 300ms, titles no longer wait
      for People, Lab corner "Search x.xxs". TEST next build: results feel quicker, People row appears,
      the focus doesn't jump when it does; photo of the Search time.
- [ ] PILLS, tomorrow (owner, Dec 22 11:11 PM): pills need work; "Up next" pill looks nothing like the
      upcoming (air-date) pill. Plan: one shared pill for both; "Up next" stays bottom-left (owner OK, Dec 23).
      DONE Dec 23, in the Lab build.
- [x] Lab 51241256621, on TV: recap filled from TheIntroDB worked (S5E2); search mic much better.
      Not yet reported: episode titles, the 143 Mbps message.
- [ ] CROWN for missing art (owner, Dec 22 10:45 PM): works; revisit the design someday.
- [ ] OWNER, Dec 22 9:58 PM, waiting on go for one round: Voice pill (owner: build that); episode card text
      on the show page to match BK (minimalist_episode_card.dart: title about 18 -> 15 and w700 -> w600,
      date line w500 -> w400; photos); shorter "Can't play this here" text; own missing-art picture (faded
      EmbX crown) and drop unused assets/icons/moonfin.png (told owner first); default Home file, colours
      (not answered), Licenses, Clear logs line. Wiggle: owner not worried. Movie error: fine for now.
- [ ] OWNER, Dec 22 9:50 PM, four reports, discussed only, no go:
      (a) High bitrate movie fails with raw MediaCodecVideoRenderer text: video/mp2t, HEVC hvc1.4.10.H150
      (profile 4, range extensions), 10-bit, 3840x2160, 143 Mbps. Likely the Shield can't decode that
      profile; not proven. Ask title, and whether Emby's app plays it. Needs a plain message.
      (b) Small wiggle going Up from Continue Watching to Home. The pill ring fix is in the code, so
      this is something else; ask what moves (short video).
      (c) Text under cards larger and bolder than BK. Code does not explain it for classic Home
      (EmbX 22/20 px at 1080p, BK 31/28): ask for the same screen photographed on both.
      (d) Search: separate Voice pill. Today the mic sits inside the field (Right reaches it), none on
      Fire TV.
      Also waiting on go: default Home file that users follow until they change Home ("update the
      default"; put the phrase in CLAUDE.md), colours in Export ("update theme", asked), Licenses
      centred, Clear logs line.
- [ ] TEST RESULTS, Dec 22 3:35 PM (Lab build of 2:50 PM, 2271bca): 1 flashing line looks fixed; 2 looks fixed;
      3 focus look same; 4 player title/clock size looks much better; 5 Chapters themed; 6 cast row: cards
      move slightly on Right scroll, should not (small/big pulse); 7 "My TV is not HDR": re-detect finds HDR
      and switches it off, so the choice is overridden (bug); 8 setup sound line cuts off after "Dolby TrueHD"
      then "Surround sent to your sound system": make it tidier (not a must); 9 Extra Large also makes
      Continue Watching thumbs huge: owner wants separate size adjustments for Continue Watching and the rest;
      10 playlist/collection window took a moment (maybe server hang), works; 11 playlists are personal
      (owner asked); add/remove from collection should not exist (server-wide) and was meant to be removed.
      12 Garbage removed, OK.
- [ ] NEW (owner, Dec 22 3:35 PM, clarified 4:25 PM): show "episodes remaining" on Home rows for shows being
      watched. NOT on Continue Watching; only on the other Home rows (e.g. recently added). Waiting on go.
- [ ] GROUP BY INTO FILTERS, owner's decision Dec 22 3:35 PM: only Decade and Genre as filters now (like BK),
      Studio/Network dropped. Other Group by options after those: owner open to looking later. Waiting on go.
- [x] (done Dec 22, 529d448) REMOVE Add/Remove collection from the player/menu (owner: must not exist, server-wide). Check if it was
      in the removal list, and clean up after.
- [x] (done Dec 22, 529d448) Continue Watching card size: own size setting, separate from Extra Large cards (owner's suggestion).
- [x] (done Dec 22, 2ab8dc3) Cast row: stop the Right-scroll size pulse on cast cards.
- [x] (done Dec 22, 529d448) Setup sound text: tidy the "Dolby TrueHD ... Surround sent" line (not a must).
- [ ] GROUP BY INTO FILTERS (owner, Dec 22 2:57 PM: was missed, must be done): Group by goes away as its own
      pill and becomes filters the way BK has them. Why missed: the BK filter panel was built Dec 21
      with the Group by pill kept as an extra, and the rethink sat under LATER below.
      State: Genre and Decade are already in the Filter panel; Studio/Network is the only Group by
      choice on TV with no filter. Open: how to list it (thousands of companies: search, or top ones
      first). Read BK's filter panel, show the owner the plan, wait for go. Not in build 51154035059.
- [ ] SETUP WIZARD (owner, Dec 22 10:47 AM: definitely on the to-do list). Keep lib/ui/screens/setup/
      out of any removal. It was skipped on the owner's earlier ask (too many options), so plan a
      short EmbX version and get the owner's OK on its steps before building.
      Owner 10:48 AM: a couple of quick steps that check HDR, audio, speed and the like, then set
      things up automatically. Speed result must never cap direct play without saying so.
      Decided 10:52 AM: shows once on a new install, and can be run again from Settings. Only the
      owner has EmbX, so no one-time pop-up for existing installs.
      10:53 AM: it follows the current Theatre Glass look; owner wants to move fast. Next step is
      a new Opus chat: steps and pictures first, no code before go.
      WRITTEN Dec 22 (owner's go 11:02 AM), 6308043, analyze passed, NOT built: lib/ui/screens/setup/embx_setup_screen.dart.
      3 screens: check (picture, sound, speed; OK on a line changes it), colour looks, poster size.
      Choices apply on Continue. Speed never sets maxBitrate by itself. EmbxSetup.prepare/due: new
      installs only (install_info.dart). "Run setup again" in Settings, General, Startup.
      Same build: "My TV is not HDR" is kept over later probes until Re-detect (DisplayHdrProbe
      .userSaysSdr); "Can't play this here" card before a 4K Dolby Vision file goes to the server's
      converter, with Try anyway (_confirmConverted4k). Autoplayed next episodes don't pass it.
      Waiting: owner's 7 test results, Settings tweaks, then the build.
- LEFTOVERS OF THE OLD WIZARD: setup_wizard_previews.dart (6,333) is still used by the phone/desktop
      Settings preview: goes with those old pages.
- OWN APP (owner, Dec 22 11:03 AM): wants EmbX free of Moonfin. Told: the GPL credit and source stay
      while any Moonfin code is in it; only an app written from zero would drop them. Advice: slim
      EmbX down in slices. Owner hasn't decided.
- CUT THE GITHUB FORK LINK (owner's go, Dec 22 11:08 AM): NOT done. Don't use Settings > Leave fork
      network: GitHub says it drops metadata and doesn't say whether releases (install links, updater)
      and Actions secrets (signing key) survive. Going through GitHub Support instead, asking them to
      detach in place and keep both: https://support.github.com/request/fork
- [ ] CODE AUDIT (owner's idea, Dec 22 10:25 AM, not started): Opus, own chat, report only, area by
      area; fixes wait for the owner's go. About 450k lines, mostly upstream Moonfin.
- Round 13 leftovers: admin screens still carry Jellyfin variant branches (AdminServerScope.isEmby);
  library browse still has isMusicBrowse/isBookLibrary layout branches; Apple TV native backend keeps
  unused watch party/SyncPlay hooks; ~90 tests need updating for removed code. Owner to say if the
  Bookshelf media bar style should come back (it was tied to books).
- SETTINGS ROUND (Part 1 built Dec 20, Part 2 next): plan at /mnt/project-files/embx-plans/settings-round.md
  Also in it (owner, Dec 20): Home title back to full size (info_area tvPx 88, undo the 74 for
  wrapped titles) and Continue Watching + the next row moved down so a two-line title clears the top
  bar (InfoArea.fixedHeight 250 -> about 280); the next row then shows mostly its title.
  (6 sections + Advanced pages, Keyboard row moves there, avatar menu to Account & Family).
- OLD NOTES for GROUP BY INTO FILTERS (top of Next): Group by needs a better plan. (owner Dec 20: groups need a better plan, revisit later). Group by (library_browse_view_model ensureAllItemsLoaded pages the whole
      library each open): save the grouped list per library on device; each open one getItems(limit 1,
      sortBy DateCreated desc, total count); new titles fetched newest-first until a known id and merged;
      full rebuild on removals and weekly. Studio grouping: top 25 by count, rest under Other studios
      (movies carry production companies; series carry networks).
- Avatar page Back still lands wrong (owner, Dec 20): leave it for the settings reorganize round.
- Avatar headshots batch 2 now 19 (avatars/batch2/headshot-1..19.jpg); set switch later.
- SETTINGS REORGANIZE (owner, Dec 20): easy to find anything; own Advanced tab for what most users
  never touch. Proposed rail: General · Home & Look · Playback · Subtitles · Account & Server ·
  Advanced · Support & About. Advanced takes the 5 old Moonfin Playback Advanced screens (HDR and
  display, audio output and passthrough, decoding incl. HEVC Level, buffering), the technical subtitle
  rows (PGS/ASS direct play, embedded styles, downloads, More style options) and rarely used look rows.
  Planned after Round 13's removals (fewer rows to move), Opus. Waiting on owner's OK of the layout.
- (done) Upcoming episode cards: "Airs" date much larger, readable across the room (episode_gap_card.dart
  _GapPill, 12 * scale now). Proposed ~1.5x and no year when it's within the next 12 months.
- EMBY ONLY (owner, Dec 20): drop Jellyfin, Seerr, Plex and Silo outright (owner's Kotlin
  silo-android covers Silo). Removal touches ~250 Seerr, ~120 Plex and many Jellyfin/Silo files
  plus packages/: do it in slices (Seerr, Plex, Jellyfin + SyncPlay, Silo), each with its own
  analyze + Lab build. Owner, Dec 20: arcade (after_hours) goes; books and music go (they come
  back from git history / main if ever wanted); Watch Party stays only if doable on Emby, easy
  and secure: it needs the Moonbase plugin on the Emby server (moonbase_endpoint.dart; Emby
  serves it at the server root), which only the friend can install, so owner to ask him.
  Live TV not answered (CLAUDE.md already excludes Live TV/DVR from the "never less than Emby"
  rule). AGREED Dec 20 7:43 AM ("let's get it out"): Round 12 speed, Round 13 removal,
  Watch Party goes too (read as part of "get it out"; owner can still say keep). Measure APK
  size and cold start before and after. Hand-off: .task-notes/round12-handoff.md.
- SPEED + CLEANUP (owner, Dec 20: "did we drift from speed and quality?"; video
  embx-feedback/dec20/reload-example.mov, stills only). Opening a show from Home shows the grey
  placeholder every time, even the same show twice: Page ready 3.08 s, 1.68 s, 0.73 s.
  Cause: item_detail_view_model.load asks the server for item, seasons, next up, versions,
  ratings, similar, extras each visit; nothing kept between visits; the Home card's data
  isn't used to draw first. Helper serves art/scores only, can't hold per-user page data.
  BK draws from the tapped card (shared/.../viewmodel/DetailSeed.kt) while the detail loads.
  Proposed main task for Round 12 (Opus, fresh chat): seed the page from the card + keep the
  last ~20 pages in memory and refresh quietly; Emby-only load path (skip Seerr overlay, Silo
  issue status, book checks); Similar/Extras after first draw; find the 11-13 s movie start
  (player buffering vs TV HDR switch); measure cold start and keep unused features (Seerr,
  Silo, watch party, arcade, SyncPlay) from starting. Code is ~510k lines of Dart without
  translations, most of it Moonfin's other servers and features; hide/stop first, delete only
  with the owner's OK. Small fixes with it: score order, avatar re-entry, DV card timing and
  placement, speed test row.
- ROUND 11 TEST (owner, Dec 20 morning, 1.0.102). Working: splash (rays item above), sign-in
  ("best it's been"), name in Change avatar, avatar grid scroll. To fix next round:
  - Show info line: score before "Season x · Episode y" (_embxInfoParts).
  - TMDB score mark: owner looking at examples (project files embx-feedback/dec20/
    tmdb-logo-examples.png: 1 square logo now, 2 BK's alt-short wordmark, 3 plain "TMDB").
  - Avatar page: after picking, Left to the rail then Right back into Avatar doesn't reach
    the grid (autofocus only on first build; give the grid a focus entry point).
  - DV card (video embx-feedback/dec20/dv-example.mov, stills): shows ~4 s in while the
    player is still loading, over the spinner and the open controls, and looks pale. Plan:
    show it only after the first frame, solid dark card, top right, gone after ~5 s.
  - Movie start is slow: Dune Part Two (4K, TrueHD passthrough) first picture 11-13 s while
    the server answered in 0.5-0.8 s (Lab lines); same before Round 11. Likely player
    buffering and/or the TV's HDR/refresh switch. Worth a main task (Opus).
  - DV profile 5 (no HDR10 base) on a non-DV box: server transcode fails with 4K transcoding
    off. Options for owner: play the HD copy (separate HD library) instead, or a card saying
    it can't play here.
  - Speed test row cut off ("166 Mbps (4 at once: 245..."): value just the single number,
    four-at-once number and time in the caption; Lab line shorter.
  - Show/movie description: EmbX 16 px / 1.35 matches BK (13 sp x 1.2, 17.5 sp line); owner
    wants to discuss size/spacing (earlier BK note: description indent).
  - 5 more avatar headshots (avatars/batch2/headshot-5..9.jpg): keep with the others, more
    coming, the set switches later.
- Splash (owner, Dec 20 Round 11 test: "looks great", sign-in "best it's been"): rays show
  through the gaps in the crown and between the letters. Fix: in render3.py darken the rays in
  a soft band around the logo's shape (alpha dilated ~15 px, blurred, 92% to the background)
  before laying the logo on. Mock-up: project files embx-splash/rays-behind-logo-before-after.png.
- NEXT ROUND MAIN (owner, Dec 19): go through every screen and popup in use and convert what
  is still Moonfin style to BK style (66 direct showDialog calls, track picker, chapters
  "styled player dialog", context menus). Opus.
- Re-detect display / My TV is not HDR: owner unsure they're needed; offer to hide.
- Home avatar click opens a menu (Change avatar, Settings, Switch user, Sign out; later more).
  Planned for Round 12 with the popup conversion.
- Emby Connect PIN sign-in (code typed on a phone): check the old Connect pin endpoints still
  answer before offering it.
- 21 s first-picture delay: owner thinks it may be one file; look later.
- Theme music: only if the friend's Emby server gets a theme songs plugin (EmbX already
  plays server themes; turn _themeMusicRows back on). Helper route parked.
- "Hide Unwatched Count" settings row now does nothing on Home (counts never drawn): hide it.
- Watch Party (big design, Opus, own chat; Emby has none).
- ROUND BUNDLE (owner, Dec 19: always pair the main task with small fixes). Main: whatever the
  Round 6 Lab test turns up (read the "Page versions" and "Versions" Lab lines on Tulsa King).
  Small ones to pick 3-4 from: Subtitles Font Family + Brightness rows (Font downloads
  files); Avatar menu items; Collections page speed (not done in round 7); Home full load;
  Trim Row options. The Keyboard
  shortcuts row is already desktop-only, nothing to remove on TV.
- Settings audit leftovers vs BK (owner to decide): Playback Advanced is 5 old Moonfin
  screens (BK: one group of 8 rows) and Subtitles has an extra "More" group (BK has none);
  suggestion: BK's rows first, extras behind a "More" row (EmbX never does less than Emby's
  app). Missing from BK: Subtitles Font Family + Brightness; Account "Active Server" and
  "Accounts"; Support "Privacy"; Playback
  learned-limit row and "Reset" group. Keyboard shortcuts row is pointless on TV.
- Phone/desktop Settings (later, owner's call): the old non-TV Settings path is still shipped
  and still uses HomeRowTogglesScreen, MediaBarSettingsScreen, _OsdButtonsScreen,
  _PlaybackTimeLayoutScreen, the old Home Screen category page, the settings search index and
  9 tests. Plan: (1) report what the new BK-style pages need for touch/mouse (Sonnet, no code),
  (2) make them the only Settings on every device, (3) then delete the old screens.
  Keep home_sections_screen.dart helpers (Home Layout uses them). Delete nothing until then.
- Husband/wife on one shared Emby login share Continue Watching: a second Emby user fixes it.
- Owner still to check the Lab corner audio line while playing E-AC3 (passthrough vs decoded).
- Save settings on the Emby user account (follow across TVs, reinstalls, Lab ↔ EmbX).
- Speed: Collections page (~4.7s server query: show saved list instantly and/or ask the
  Collections folder directly); Home full load (~4s). Resume start time later.
- Trim Row options and Hero bar pages; BK's Spoilers group on Show Pages.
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
- Avatar (owner, said 5 times; built in round 7): the app's own profile picture, chosen per device and kept on the
  device only. NEVER tied to the Emby account (people share one login: husband in the man
  cave, wife in the bedroom). No upload, no "your Emby account isn't allowed" message.
  Picker opens from the top row of Settings (name row, now "Switch User"); that Switch User
  screen is not wanted: EmbX has no profiles and Sign Out is in Settings.
- Settings icons use the theme accent, not a fixed colour.
- No Switch Profile on EmbX: Emby has no profiles (owner, Dec 19).
