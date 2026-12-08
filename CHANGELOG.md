# Changelog

Every version of Pick, newest first. Version numbers follow `MAJOR.MINOR.PATCH`:

- **PATCH** (1.0.1): bug fixes only, no new features
- **MINOR** (1.1.0): new features or clear improvements, such as speed
- **MAJOR** (2.0.0): a big change, such as a redesign or the public store launch

Each version is a git tag (`v1.0.0`), and its tested APK is kept in `releases/`.

From 1.1.0, each test version installs as **its own app** ("Pick 1.1.0", app ID
`com.pickapp.pick.v1_1_0`), so older versions stay on the phone for side-by-side
comparison. The store build (`--android-project-arg store=true`) is plain "Pick".

## [2.1.0] - in progress, not yet tested on the phone

Theme: finished results.

- **Set as wallpaper:** a wallpaper button in the photo view opens Android's
  own wallpaper screen, to move and zoom the photo and choose home and/or
  lock screen. No extra library and no new permission
- **Save to an album:** a button on the results screen copies the top 20
  photos of the open tab (people filter included) into a new album,
  "Pick - <trip>". The originals stay where they are

## [2.0.0] - in progress, not yet tested on the phone

Theme: trips you keep.

- **Remembers analysed photos:** each photo's measurements are saved on the
  phone, so opening a trip again is almost instant. A photo edited since is
  measured again. Only measurements and face boxes are saved, never scores,
  face fingerprints or names
- **Your trips:** every analysed trip is listed on the home screen with its
  best photo, album, dates and photo count. Tap to open it again (only new or
  edited photos are analysed). "Forget this trip" removes it and what Pick
  found in its photos; the photos stay in the gallery
- **Best so far:** while a trip is analysed, the six best photos found so far
  appear under the progress bar (no blurry, eyes-closed or near-identical
  shots), so the good ones show within seconds

## [1.4.0] - not yet tested on the phone

1.3.0 was never released; its features ship here together with sharing.

- **Share:** a share button in the photo view sends the original photo, and
  "Share" in the editor sends the edited version (without saving it), through
  Android's share sheet: WhatsApp, Instagram, Bluetooth, anything. Pick itself
  still has no internet access; the app you share to does the sending
- **Straighten:** Pick measures tilted horizons (sea, skyline, table) during
  the pick and suggests a rotation ("Straighten -2.5°"). In the editor it's a
  checkbox, ticked when a tilt was found, with a slider (±10°) to fine-tune or
  turn by hand. Photos with no long straight line get no suggestion
- **Crop:** choices in the editor: Original, 4:5 Instagram, 9:16 Story,
  1:1 Square, 4×6 Print. The crop is placed so the faces stay in the frame.
  "Crop or edit" is offered even when a photo needs no fixes

- **Make it great:** in the photo view, scroll down to see what would make the
  photo better, with values: "Contrast +12", "Warmth -8", "Highlights -30".
  If a similar shot is better (eyes open, sharper), it says so and opens it
- **Suggestion pop-up:** when a photo opens, a small pop-up says "3 ways to make
  this better" and slides away after 4 seconds. Tap it to see the suggestions.
  Nothing is changed unless you ask
- **Create edit:** opens an editor with the suggested values already set.
  Sliders for brightness, contrast, highlights, shadows, saturation, warmth and
  sharpen; hold the photo to see the original; Reset goes back to the
  suggestions. "Save copy" adds a new photo to the gallery; the original is
  never changed. All done on the phone, offline

## [1.2.1] - not yet tested on the phone

- **No internet access:** the app no longer has internet permission, so Android
  blocks every network call. Google ML Kit's usage statistics can't be sent;
  photos, faces and names can't leave the phone. Everything works offline

## [1.2.0] - 2026-12-07

- **People filter:** starts by itself, silently, when the results open. Pick
  groups the faces into people; tap faces to filter, long-press to name them
  ("Ram"). "Only them" = Ram alone, or Ram and Sree with nobody else;
  "Includes" = every photo with them
- **Face badges:** in the photo view, small faces in the top-right corner show
  who is in the photo; tap one to see all their photos (or only those alone)
- Face fingerprints come from the SFace model (OpenCV, Apache 2.0), run on the
  phone. Faces and names stay in memory only: never uploaded, never saved
- Known limits: names are forgotten when you leave the results; no merging of
  two groups of one person yet; blurry photos have no face data

## [1.1.0] - 2026-12-07

- Faster analysis: 547 photos in 19 s instead of about 3 min. 3 photos are
  analysed at once, each photo is fetched once, and face checks are skipped on
  blurry photos. Blur is measured exactly as in 1.0.0 (side-by-side check pending)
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
