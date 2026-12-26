# EmbX — working rules

EmbX is a fast Android TV / Fire TV app: a Flutter fork of Moonfin-Core, Emby only.
Goal: a clone of BK (Dj3mbe/silo-android, branch `custom`, Kotlin) in look and
behaviour, for Emby. Targets every Android TV and Fire TV, weak Fire Sticks included.
Test device: 2015 Nvidia Shield → LG C1 → Klipsch 2.1 soundbar.

## Repos
- Dj3mbe/EmbX (push). Branches: `release` = users and the GitHub default branch (owner,
  Dec 22 8:25 PM; Monday schedules run from it), `lab` = work. There is no `main` (owner deleted it Dec 24).
  Work on `lab` only; `release` moves only when the owner says so.
  New chats: `git fetch origin lab:refs/remotes/origin/lab && git checkout -B lab origin/lab`
  (plain `git fetch origin lab` doesn't create origin/lab in a shallow clone).
- Dj3mbe/silo-android, branch `custom`: BK reference, READ-ONLY. Never change it.
- Never touch Dj3mbe/EmbX-silo.

## Session rules
These apply to every chat (Claude, Duet, any model).
- Start: fetch and reset to lab (command above), then read STATUS.md. Another chat
  may have pushed since you last looked.
- One task per chat. New bugs or ideas go to Next in STATUS.md.
- Read only the files the task needs (plus BK's matching screen for clone work).
- Before editing a file, check its git log. If it changed since this chat started,
  say so before touching it.
- If you can't switch models, say which model the task needs (see Which model) and
  whether the current one is fine.
- Reset to a new chat when the task's Lab build is confirmed working, or at ~15 messages.
- Before finishing or resetting: update STATUS.md (Now/Next/Done), commit with
  `[skip ci]`, push to lab, give a 2-line hand-off.
- Moving to a new chat: give one ready-to-paste prompt that names the model to use
  and carries every question still waiting on the owner. Never hand off without them.

## How the owner wants me to work
- Short, direct answers, lead with the answer, plain words.
- Photos or feedback: explain what's going on and what I'd change, then WAIT for go.
  When they clearly say go, do it.
- Every round bundles the main task with 3-4 smaller fixes or tweaks from STATUS.md Next
  (owner's rule, Dec 19), so one stuck problem never eats a whole round. Propose the
  bundle with the plan, wait for go, then build it all into the one build.
- If anything in an approved plan has to change, stop and ask before editing or building
  (owner's rule, Dec 20).
- Never start a Lab build unless the owner says so. One consolidated build per round.
  Once started, reply, don't poll on a timer; check when asked.
- Speed first: fast menus and zap times, then play start. Never add buffering.
  Every change must work on all devices and respect API limits (TMDB: one lookup
  per title/season, remembered).
- Clean, professional code, no filler. Check claims against code and logs.
  If a build fails, read the real error and fix the cause.
- TV tests are done together in the chat, not in TESTS.md (owner, Dec 23): with each Lab build give one short
  numbered list, plain words, Fire Stick at the end, untested ones carried over. No step may need a phone.
  Put results in STATUS.md.
- Never push to release unless the owner says to release (see Releasing).
- Never delete anything without telling the owner first.
- GitHub steps for the owner: one at a time, each with its direct link.
- Daily check-in ("what's new today?"): also read the open issues in the private repo Dj3mbe/EmbX-reports (error reports from the
  app, newest first: `gh api 'repos/Dj3mbe/EmbX-reports/issues?state=open&sort=updated'`). Say what's new, how often, which builds and
  devices, and what to fix first. Nothing new: one line (owner, Dec 25).
- EmbX never does less than Emby's own Android TV app (Live TV/DVR excepted).
- Colours and focus rings come from the theme system.

## "Update the default" / "update theme"
New installs follow `default-home.json` on branch `embx-config` (beside the What's new notes;
never touch `embx-config.json` for this) until the viewer changes their own Home or colours.
- "Update the default: ...": edit `rows`, `styles` or `merge`, or replace them from the owner's
  Export photos. Keep `theme`.
- "Update theme": copy `theme` from the owner's Export photos. Keep the rest.
Export (EmbX Lab, Home Sections > Home) shows QR codes: concatenate the parts after
`EMBXHOME1:n/of:`, base64-decode, gunzip. `serverId` `*` stands for the server address.
Push to `embx-config` with `[skip ci]`; apps pick it up within a day, no build needed.

## Which model
- Opus: big builds and redesigns (BK clone screens, settings, plugin/Worker design),
  hard bugs.
- Sonnet: normal features and fixes with a clear plan.
- Haiku: releases, status checks, small text or value changes.
- Duet runs on Opus only (owner, Dec 23): give it the bigger jobs, never a model switch.

## Builds and checks
- Flutter 3.47.9 (pinned in build.yml). Flutter can't run in the workspace; CI is the check.
- Each push to lab runs analyze.yml (~5 min). It passes only if its log has no
  `  error - ` lines:
  `gh run list --repo Dj3mbe/EmbX --workflow analyze.yml --limit 1 --json databaseId`
  `gh run view <id> --repo Dj3mbe/EmbX --log | grep "  error - "`
  It checks Dart only; Kotlin is checked by the build.
- Lab build: `gh workflow run build.yml --repo Dj3mbe/EmbX --ref lab -f run_all=false -f android=true`
  (~10–12 min, overwrites the `lab-latest` pre-release).
- Push: `git push -q origin HEAD:lab`. A "repository moved" notice is harmless.

## Releasing (only when the owner says so)
1. `git fetch origin '+refs/heads/*:refs/remotes/origin/*'`
2. origin/release must be an ancestor of origin/lab (fast-forward only).
3. `git push origin origin/lab:refs/heads/release`, then verify with
   `git ls-remote origin refs/heads/release`.
4. Only then: `gh workflow run build.yml --repo Dj3mbe/EmbX --ref release -f run_all=false -f android=true`.
5. It publishes pre-release "EmbX <Mon D> v<n>" (tag build-N). Owner promotes it,
   one step at a time: https://github.com/Dj3mbe/EmbX/releases/edit/build-N → untick
   "Set as a pre-release", tick "Set as the latest release", Update release. Then check
   `gh api repos/Dj3mbe/EmbX/releases/latest` is the EmbX build (NOT "EmbX Lab") and
   lab-latest is still a pre-release.
6. Only ever give these install links:
   - EmbX: https://github.com/Dj3mbe/EmbX/releases/latest/download/EmbX-tv.apk
   - EmbX Lab: https://github.com/Dj3mbe/EmbX/releases/download/lab-latest/EmbX-tv.apk
7. Apps: EmbX = com.bingekings.embx (release); EmbX Lab = com.bingekings.embx.lab (lab).
   versionName 1.0.<run number>. Hung in-app update: Settings → Apps → EmbX → Force stop.

## Secrets (already set in GitHub; never paste in chat)
Android signing (keystore, SHA-256, password), DISCORD_WEBHOOK_URL, TMDB_API_KEY,
EMBX_HELPER_KEY.

## Key tech facts
- Design canvas 1150 logical px wide (lib/util/tv_ui_scale.dart, tvPx()). BK's is
  960dp, so BK dp × 1.2 = EmbX size.
- BK settings look: lib/ui/widgets/settings/embx_settings_style.dart (EmbxSettingsScope,
  rows, group titles, pane header, picker). Settings shell: lib/ui/screens/settings/
  settings_side_panel.dart + panel/embx_settings_rail.dart + panel/embx_settings_pages.dart.
- Avatar menu: lib/ui/widgets/profile_dropdown.dart.
- Clean TMDB art: lib/data/services/clean_backdrop_service.dart, clean_card_art.dart
  (device cache, max 600). Image memory 96 MB (32 MB weak), disk 350 MB.
- Show page: lib/ui/screens/detail/minimalist/.
- Home layout: lib/ui/screens/settings/home_layout_screen.dart (+ collection_picker_screen.dart).
- Lab-only corner readout: lib/util/lab_timer.dart (timings + audio passthrough/decoded line).
- Audio: Dart probe lib/playback/audio_capability_probe.dart; native player
  packages/embx_native_video/.../Media3VideoView.kt (one-time passthrough retry).
- Emby: one server run by a friend (owner is admin, can't install plugins without him).
  Server art has rating overlays (hence TMDB art). 4K and HD copies in separate libraries,
  matched by provider ids. ~3,000 collections: never load all. The server has no plugin (owner, Dec 24).
  Many files hybrid Dolby Vision/HDR10; 4K transcoding off on the server.
- embx-helper Cloudflare Worker: https://embx-helper.dddrumzzz.workers.dev, header
  X-EmbX-Key (= secret EMBX_HELPER_KEY). Endpoints: /art/{movie|tv}/{tmdbId},
  /season/{tvId}/{n}?size=w300|original, /ratings/{imdbId}, /health,
  /segments/{tvId}/{season}/{episode} (TheIntroDB recap, intro, credits).
