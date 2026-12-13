# EmbX Moon

A lightweight Emby client for Android TV and Fire TV, built for fast, smooth
browsing on TV boxes and streaming sticks.

## Origin and licence

EmbX Moon is a modified version of [Moonfin](https://github.com/Moonfin-Client/Moonfin-Core),
copyright the Moonfin contributors. Like Moonfin, it is free software under the
[GNU General Public License v3.0](LICENSE). The original copyright and licence
notices are kept in the source.

Main changes from Moonfin:

- Android TV and Fire TV only; Emby servers only
- Playback through Media3 only; libmpv is not bundled
- Removed Live TV, books, games, downloads, casting, Seerr, Watch Parties,
  trailers, theme music, Firebase and the non-Android platforms
- Sharp backdrops instead of blurred ones
- EmbX branding

## Building

GitHub Actions builds the signed APK on the `lab` branch and publishes it as the
`lab` pre-release. The workflow checks the signing keystore against its expected
SHA-256 before it builds.
