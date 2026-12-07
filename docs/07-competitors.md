# 7. Competitor research (December 2026)

> Based on web searches on 6 Dec 2026. Most sources are the vendors' own sites
> or affiliate-style reviews, so features and prices are **as claimed** and need
> checking in the App Store / Play Store before relying on them.

## Summary

The idea is **not new**, and the space is more crowded than "a small gap"
suggests. There are four kinds of competitor:

1. **Camera-roll cleaners**: delete duplicates, blurry shots and screenshots to free up storage.
2. **"What should I post" pickers**: newer AI apps that choose and arrange photos for Instagram.
3. **Pro culling software**: desktop tools that help wedding and event photographers cull thousands of RAW files.
4. **Built into the gallery app**: Google Photos and Apple Photos already do part of this, for free.

Nobody clearly owns **"trip → best photos for each use (post, wallpaper, print/frame)"
on Android, private and on-device, with explained scores**. That is where Pick
can stand out, not "AI finds your best photos" in general.

## 1. Camera-roll cleaners

| App | Platforms | What it does | Price (claimed) |
|---|---|---|---|
| [Tidy](https://tidy.gallery/) | iOS, Android | On-device AI flags blurry and duplicate photos; "Best Shot" picks the sharpest frame of a burst; nothing leaves the device | Not stated in sources |
| CleanMy®Phone (MacPaw) | iOS | Finds duplicates and similar shots, helps choose the best one | Free with in-app purchases; a $59.99/yr licence was reported |
| Gemini Photos (MacPaw) | iOS | Near-duplicates, blurry shots, screenshots; swipe to delete | Subscription; reviewers call it pricey |
| Clever Cleaner (CleverFiles) | iOS | Duplicate and similar photos; unlimited swipe mode | Reported as free |
| Slidebox | iOS, Android | Manual "Tinder for your camera roll" swiping | Freemium |

**What they are about:** *free up storage*, *delete junk*. Their success
measure is how much gets deleted, not how good the result looks.

**What Pick learns:** users already understand "best shot of a burst" and
"swipe to keep/skip". Tidy is the closest technical match (on-device, best shot).

## 2. "What should I post" pickers (closest competitors)

| App | Platforms | What it does |
|---|---|---|
| [curator](https://curator.so/) | iPhone | Sorts the camera roll by day and place, keeps the best frame of each burst, picks the shots worth posting, crops for Instagram, drafts a caption |
| [PostCheck](https://apps.apple.com/us/app/postcheck-ai-photo-dump-maker/id6764472664) | iPhone | Picks the best photos, orders the carousel ("photo dump"), suggests captions and a song; limited free posts |
| [makemypost](https://www.makemypost.app/) | — | Scans the camera roll for the best shots, with "vibe" filters (food, landscape, group) |
| [Laurelia](https://laurelia.app/) | — | Scores each photo 0–100 on composition, lighting, colour and platform fit |
| [Topit](https://mytopit.com/) | — | Ranks uploaded photos for Instagram, LinkedIn and dating profiles (single profile photos, not trips) |

**These are Pick's direct competitors.** curator in particular is very close
to the Phase 1 + Phase 2 plan. Important gaps they appear to leave:

- **iPhone-first.** curator and PostCheck are iOS apps. Android is under-served.
- **Social-only.** None of them target **wallpapers** or **prints/frames**.
- **Little explanation.** Laurelia gives a score, but few show *why* (blur, eyes closed, exposure).

## 3. Pro culling software (desktop)

| Tool | Approach | Price (claimed, varies by source) |
|---|---|---|
| Aftershoot | Most automated; offline; learns your selection style | Select ~$120/yr; Select + Edit from ~$40/mo |
| Narrative Select | Assisted: speeds up your decisions, never decides for you | ~$15–20/mo |
| FilterPixel | Budget option; you assign star ratings | ~$9/mo |
| Imagen | Culling + editing + cloud, pay per photo | ~$0.05/photo, $7/mo minimum |

**Not direct competitors.** They target professionals with RAW files on a
desktop. But they prove **people pay for culling**, and two useful ideas come
from them: **learning the user's taste** (Aftershoot) and **"assist, don't
decide"** (Narrative), which builds trust.

## 4. Built-in gallery apps (the biggest threat)

| App | What it already does |
|---|---|
| **Google Photos** | *Photo Stacks* group similar shots and pick a top one; automatic trip albums drop duplicates; **Ask Photos** (Gemini, since 2024) answers "best photos from my trip" and can draft a caption |
| **Apple Photos** | "Intelligent curation" highlights best shots; hides similar photos, screenshots and receipts; Duplicates album; highlight reels |

These are free and already installed. If Google improves Ask Photos, plain
"show me my best trip photos" becomes a free feature. **Pick must do something
the gallery won't**: create outputs, explain its choices, and serve specific uses.

## Where Pick can win

| Pick's angle | Who else does it | Why it matters |
|---|---|---|
| **Use-case picks**: Social, **Wallpaper**, **Print/Frame** | Nobody found for wallpaper and print | Clear, different promise |
| **Android first** | curator and PostCheck are iPhone | Huge, under-served market (especially in India) |
| **Explains every score** (sharpness, light, eyes, duplicates) | Rare | Trust; users learn to take better photos |
| **100% on-device, free core** | Tidy (for cleaning) | Privacy; no server cost, so a generous free tier |
| **Creates the result**: crops for 4:5 / 9:16 / phone wallpaper, frames, collages | curator crops for Instagram only | Turns "picking" into a finished output |
| **Trip-first flow** (dates/album → results) | curator (by day and place) | Matches the real use case |

## What this changes in the plan

1. **Move Phase 3 "Create" earlier**: wallpaper crops and frames are the clearest
   differentiator, so build them right after the MVP works on a phone.
2. **Keep the "why" screen central.** It's already built (photo detail) and it's rare among competitors.
3. **Add swipe keep/skip** on results. Users know it from the cleaner apps,
   and it provides the feedback needed for "learn my taste".
4. **Lead with Android** for the first release.
5. **Don't compete on deleting/storage**: the cleaners and the gallery apps own that.
6. **Try curator and PostCheck** (on an iPhone if available) and Google Photos'
   Ask Photos on a real trip, to see the bar Pick has to beat.

## Sources
- [Tidy – AI Photo Gallery Cleaner](https://tidy.gallery/)
- [Camera roll cleaner apps for iPhone (Pixtide)](https://pixtide.com/guides/camera-roll-cleaner-apps)
- [Best apps for photo stacks and duplicates on Android (Unstore)](https://unstore.io/discover/best-apps-for-photo-stacks-and-duplicates-android/)
- [Boing Boing on CleanMyPhone](https://boingboing.net/2026/07/12/your-camera-roll-is-a-disaster-this-app-fixes-it-for-60.html)
- [Gemini Photos review (iMore)](https://imore.com/gemini-photos-iphone-clears-out-clutter)
- [Best duplicate photo finder (Shotkit)](https://shotkit.com/best-duplicate-photo-finder/)
- [curator](https://curator.so/) · [PostCheck](https://apps.apple.com/us/app/postcheck-ai-photo-dump-maker/id6764472664) · [makemypost](https://www.makemypost.app/) · [Laurelia](https://laurelia.app/) · [Topit](https://mytopit.com/)
- [Best AI culling software 2026 (PhotoWorkout)](https://www.photoworkout.com/?p=223718)
- [Aftershoot vs Narrative (Shotkit)](https://shotkit.com/aftershoot-vs-narrative/)
- [Aftershoot vs Narrative (Narrative)](https://narrative.so/compare/aftershoot-vs-narrative)
- [Best AI photo culling software 2026 (Imagen)](https://imagen-ai.com/valuable-tips/best-ai-photo-culling-software-2026/)
- [Google Photos Photo Stacks (TechCrunch)](https://techcrunch.com/2023/11/15/google-photos-turns-to-ai-to-organize-and-categorize-your-photos-for-you)
- [Ask Photos (Google blog)](https://blog.google/products/photos/ask-photos-google-io-2024/)
- [Ask Photos rollout (MacRumors)](https://www.macrumors.com/2024/09/05/google-ask-photos-search/)
- [Apple Photos](https://www.apple.com/uk/ios/photos/)
