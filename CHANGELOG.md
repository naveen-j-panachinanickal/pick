# Changelog

Every version of Pick, newest first. Version numbers follow `MAJOR.MINOR.PATCH`:

- **PATCH** (1.0.1): bug fixes only, no new features
- **MINOR** (1.1.0): new features or clear improvements, such as speed
- **MAJOR** (2.0.0): a big change, such as a redesign or the public store launch

Each version is a git tag (`v1.0.0`), and its tested APK is kept in `releases/`.

From 1.1.0, each test version installs as **its own app** ("Pick 1.1.0", app ID
`com.pickapp.pick.v1_1_0`), so older versions stay on the phone for side-by-side
comparison. The store build (`--android-project-arg store=true`) is plain "Pick".

## [1.1.0] - not yet tested on the phone

- Faster analysis: quality checks read a small thumbnail made by the phone,
  3 photos are analysed at once, and face checks are skipped on blurry photos
- Release build (compiled ahead of time): 45 MB instead of 185 MB
- Swipe left/right in the photo view to browse photos in grid order
- Timing summary in the log after each analysis
- Installs next to older versions as "Pick 1.1.0"

## [1.0.0] - 2026-12-07

The base app, first tested on a real phone (Galaxy S23).

- Choose a trip by album and date range from the gallery
- On-device analysis of every photo: sharpness, exposure, contrast, colour, faces
  (eyes open, smiling)
- Groups duplicate and burst shots and suggests the best of each group
- Ranked results in Best, Social, Wallpaper and Print/Frame tabs, plus Skipped
- Photo detail with a score breakdown and similar shots
- Tested: 525 photos in about 3 minutes (debug build), no crashes
