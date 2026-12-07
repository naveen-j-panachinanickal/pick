# 1. Product vision

## The problem

People who travel take hundreds of photos per trip: bursts, the same view ten
times, shots with someone blinking, shaky night photos. Afterwards, picking the
few good ones to post, set as a wallpaper, or print and frame takes hours of
scrolling and comparing near-identical photos.

The gap is small but real. Every phone gallery stores photos, and none of them
answers the question "which of these 600 are the good ones?" well.

## Who it is for

| User | Need |
|---|---|
| **Traveller** (primary) | Post the best 10–20 trip photos quickly |
| **Casual creator** | Keep a consistent, high-quality feed without editing for hours |
| **Family memory keeper** | Choose photos to print, frame or put in an album |
| **Wallpaper lover** | Find the landscapes that work as phone or desktop wallpapers |

## Core promise

> Point Pick at a trip, and in a few minutes get the photos worth keeping, ranked,
> with duplicates and bad shots already removed.

## Features

### MVP (Phase 1), runs fully on the device
1. **Choose a trip**: pick an album or a date range from the gallery.
2. **Quality analysis** of every photo:
   - sharpness / blur (including subject-in-focus with a blurred background)
   - exposure (too dark, too bright, clipped highlights)
   - contrast and colorfulness
   - faces: eyes open, smiling
3. **Duplicate and burst grouping**: similar shots taken close together form one
   group, and only the best of each group is suggested.
4. **Ranked results** in tabs: *Best*, *Social*, *Wallpaper*, *Print/Frame*, *Rejected*.
5. **Photo detail**: a score breakdown that explains *why* a photo ranked where it did,
   plus the similar shots it beat.

Phases here describe features. The order they ship in, with quality bars,
is in [the roadmap](05-roadmap.md).

### Phase 2: smarter AI
- Aesthetic scoring model (composition, subject, "wow") with an on-device TFLite model
- A cloud vision AI model for the shortlist only: captions, hashtags,
  "why this one", smart crop suggestions
- Learn the user's taste from which suggestions they keep or skip

### Phase 3: create
- Auto-crop for Instagram (4:5, 1:1), stories (9:16) and wallpapers (phone/desktop)
- Frames, borders and collage templates
- Export or share straight to social apps, and save to a "Pick: <trip>" album

## Non-goals (for now)
- A full photo editor (filters, retouching)
- Cloud backup or storage of user photos
- Social network features

## Success metrics
- Time from "open app" to "have my shortlist" **< 3 minutes** for 500 photos
- At least **60%** of suggested top picks get kept or shared
- Users who come back for their next trip

## Privacy principles
- Core analysis is 100% on-device. No upload, no account needed.
- Cloud AI features are opt-in, and only send downscaled versions of the shortlist.
- Pick never modifies or deletes the original photos without an explicit action.

## Go-to-market: free first, monetize later (decided December 2026)

Competing apps (Picker AI, curator, HotShot and the cleaner apps) charge early,
with paywalls and subscriptions, and their reviews are full of complaints about it.
Pick takes the opposite route:

1. **Launch free**, with no ads and no paywall, on **Android first**, where the
   competing picker apps have only 100+ downloads each.
2. **Make it perfect**: the picks must be right, it must be fast, and it must make finished results.
3. **Monetize only after users love it** and come back for their next trip.

This is affordable because analysis runs on the phone: a free user costs nothing to serve.

### Monetization ideas (for later, see the roadmap's Phase 7)
| Model | Notes |
|---|---|
| Pro add-ons | Cloud AI captions/hashtags, premium frames and collages, unlimited history; the core picking stays free forever |
| One-time unlock | Simple and liked by users, but no recurring revenue |
| Low-cost yearly plan | Fits the cloud AI cost; priced in local currency |
| Print partnerships | Commission on prints and frames ordered from the app |

Rules that hold whatever the model: no ads in the user's photos, no paywall in
the middle of a task, no surprise subscriptions.
