# 4. AI pipeline

Each photo is analysed on a thumbnail (longest side 720 px). Pixel metrics use a
further downscale to a longest side of 256 px. All scores are 0–1, where higher is better.

The numbers below are **starting values**. They need calibrating on real trip
photos (see "Calibration" at the end).

## 1. Raw metrics (`quality_analyzer.dart`)

| Metric | How | Meaning |
|---|---|---|
| Luma | `0.299R + 0.587G + 0.114B`, 0–1 | brightness per pixel |
| `lapVarGlobal` | variance of the Laplacian over the whole image (×255²) | overall sharpness |
| `lapVarMaxTile` | same, per tile on a 4×4 grid; the highest tile | is *something* in focus (handles a blurred background) |
| `meanLuma`, `stdLuma` | mean and standard deviation of luma | exposure and contrast |
| `highlightClip` | share of pixels with luma > 0.97 | blown-out highlights |
| `shadowClip` | share of pixels with luma < 0.03 | crushed shadows |
| `colorfulness` | Hasler & Süsstrunk (2003): `σ_rgyb + 0.3·μ_rgyb` in 0–255 space | how vivid the colors are |
| `dHash` | 64-bit difference hash on a 9×8 grayscale | perceptual fingerprint for duplicates |

## 2. Faces (`face_analyzer.dart`)

Google ML Kit, fast mode, classification on. Faces smaller than 25% of the
largest face's area are ignored, because they are usually strangers in the background.

- `eyesOpen` = the **lowest** average eye-open probability among the faces that matter.
  One person blinking ruins a group shot.
- `smile` = the average smile probability.
- `faceScore = 0.65·eyesOpen + 0.35·smile`

## 3. Scores (`photo_scorer.dart`)

```
sharpness  = 0.6·m(lapVarMaxTile) + 0.4·m(lapVarGlobal)
             m(v) = clamp((log10(v+1) − 1.3) / 1.4)      # v≈20 → 0, v≈500 → 1
exposure   = 1 − 2.2·max(0, |meanLuma − 0.48| − 0.08)
               − 3·highlightClip − 2·shadowClip
contrast   = clamp(stdLuma / 0.2), minus 2·(stdLuma − 0.32) when above 0.32
colorful   = clamp(colorfulness / 70)
```

**Overall** is a weighted average:

| Part | Weight with faces | Weight without faces |
|---|---|---|
| sharpness | 0.35 | 0.44 |
| exposure | 0.25 | 0.31 |
| contrast | 0.10 | 0.125 |
| colorful | 0.10 | 0.125 |
| faces | 0.20 | n/a |

Then penalties are applied: closed eyes ×0.6, and very blurry ×0.7.

### Flags (shown to the user, and used for the Rejected tab)
| Flag | Rule |
|---|---|
| `blurry` | sharpness < 0.25 |
| `tooDark` | meanLuma < 0.18 |
| `overexposed` | highlightClip > 0.15 or meanLuma > 0.85 |
| `eyesClosed` | faces present and eyesOpen < 0.4 |

## 4. Duplicates and bursts (`duplicate_grouper.dart`)

Photos are sorted by capture time. A photo joins the current group when **both** of these hold:
- it was taken within **90 s** of the previous photo in the group, and
- the Hamming distance between its dHash and the group's first photo is **≤ 12** (out of 64)

Within each group the highest *overall* score is the **best**. The other photos are
"similar" and are hidden from the suggestion tabs (they still show in the detail view).

## 5. Use cases

| Use case | Formula | Notes |
|---|---|---|
| **Social** | `0.7·overall + 0.15·colorful + 0.15·(faceScore or 0.6)` | Feeds reward vivid, sharp, people-happy shots |
| **Wallpaper** | `(0.5·overall + 0.2·colorful + 0.2·portraitFit + 0.1·res) × facePenalty` | portraitFit: h/w ≥ 1.3 → 1, ≥ 1.0 → 0.6, else 0.35; res = shortSide/1080; ×0.7 if faces present |
| **Print / Frame** | `0.4·sharpness + 0.25·exposure + 0.2·clamp(MP/12) + 0.15·overall` | Prints need resolution and real sharpness |

Each tab shows only group-best photos that are not `blurry` or `eyesClosed`,
sorted by that use case's score. Everything else goes to the **Skipped** tab.
`tooDark` and `overexposed` photos stay ranked (just lower), because night and
sunset shots can be intentional.

## Calibration (next step once it runs on a phone)

1. Take 3–5 real trips (about 1,500 photos).
2. Export the raw metrics (a debug "export CSV" button).
3. Hand-label around 200 photos as keep, reject or best.
4. Tune the thresholds, or fit a small logistic regression on the raw metrics.
   That learned model can then replace the hand-written weights.

## Phase 2: more AI

| Addition | Model | Gives |
|---|---|---|
| Aesthetic score | NIMA (MobileNet) TFLite, ~10 MB | composition and "beauty", which pixel math can't see |
| Scene tags | ML Kit image labeling | "beach", "mountain", "food": filters and wallpaper hints |
| Horizon tilt | Hough lines on the edge map | flag crooked horizons, suggest a rotation |
| Shortlist review | Vision AI model via our backend | captions, hashtags, smart crops, a plain-language "why" |
| Personal taste | On-device logistic regression on keep/skip history | rankings that adapt to each user |
