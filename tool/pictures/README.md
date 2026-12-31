# Picture check

Runs the real app in an Android emulator against a made-up Emby server, saves a
picture of each phone and TV screen, and compares two versions of the code.
Nothing here is part of the app: `prepare.py` adds the driver to a copy that is
built for the emulator and thrown away.

    gh workflow run analyze.yml --repo Dj3mbe/EmbX --ref lab -f pictures=true -f against=release

- `against`: the version to compare with, a branch or a full commit id.
- `keep_on`: optional, an existing side branch to save the pictures on, under
  `pictures/`. Never lab or release. They are always kept as downloads on the run.
- `only`: optional, comma separated, the groups to take besides the TV: `pages`,
  `home`, `library`, `title`,
  `settings`, `previews`, `small`, `kept`, `player`, `selected`.
  `starts` alone takes no pictures: it opens TV Home 160 times on each version, half
  of them without title artwork, and counts the starts that hang (`STARTS` in the
  log). What a hung app's threads were doing is in the run's downloads.

The run's summary lists every screen that changed. It fails if a TV screen did.
Player screens move, so only what is on them is compared, not the picture.
It can't show speed, sound or how the remote moves.

`plan.py` is the list of screens, `titles.py` the made-up library.
