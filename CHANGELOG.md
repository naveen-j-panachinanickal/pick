# Changelog

Every version of Pick, newest first. Version numbers follow `MAJOR.MINOR.PATCH`:

- **PATCH** (1.0.1): bug fixes only, no new features
- **MINOR** (1.1.0): new features or clear improvements, such as speed
- **MAJOR** (2.0.0): a big change, such as a redesign or the public store launch

Each version is a git tag (`v1.0.0`), and its tested APK is kept in `releases/`.

## [1.0.0] - 2026-12-07

The base app, first tested on a real phone (Galaxy S23).

- Choose a trip by album and date range from the gallery
- On-device analysis of every photo: sharpness, exposure, contrast, colour, faces
  (eyes open, smiling)
- Groups duplicate and burst shots and suggests the best of each group
- Ranked results in Best, Social, Wallpaper and Print/Frame tabs, plus Skipped
- Photo detail with a score breakdown and similar shots
- Tested: 525 photos in about 3 minutes (debug build), no crashes
