# 8. App Store and Play Store research (December 2026)

> Follow-up to [07-competitors.md](07-competitors.md), focused on what it takes
> to launch on Google Play and the App Store. Store pages were read on 6 Dec 2026
> where possible; the App Store started refusing requests (HTTP 429) part-way,
> so some iPhone figures come from search results. Download and rating numbers
> change quickly: re-check before using them in a pitch.

## Key findings

1. **Android is wide open.** The "AI photo picker" apps on Google Play have
   tiny numbers: Picker AI **100+ downloads**, HotShot **100+ downloads**.
   The serious competitors (curator, PostCheck, Picker AI's main app) are iPhone-first.
2. **curator is the competitor to watch.** It does almost exactly what Pick plans:
   groups photos by moment, drops duplicates, blur and blinks, scores sharpness,
   light and faces, crops for Instagram, explains its picks, and learns your taste.
   It is **iPhone only**.
3. **Nobody targets wallpapers or prints/frames.** Every picker app is about
   social media, dating or profile photos.
4. **Users hate the business model of this category**: aggressive paywalls,
   pop-up subscription offers, early rating requests, and cleaners deleting
   photos users wanted. Pick can win trust just by not doing these things.
5. **Launching on Play needs time planned in**: a photo-permission declaration
   and, for a new personal account, a 14-day closed test with 12 testers.

## Store-level competitor details

### Google Play

| App | Downloads | Model | What it does | Notes |
|---|---|---|---|---|
| [Picker AI](https://play.google.com/store/apps/details?id=com.lionary.pickerai&hl=en) (Lionary) | 100+ | Free + in-app purchases | You choose photos and a purpose (Instagram, dating…), it ranks them | Port of a bigger iPhone app |
| [HotShot: AI Best Photo Picker](https://play.google.com/store/apps/details?id=com.hotshot.app&hl=en_US) (Nazar Tech) | 100+ | Ads + in-app purchases; free daily comparisons | Compare **2–12** photos side by side; picks a winner and says in one sentence why others lost (closed eyes, messy background, blur); purposes: general / social / professional; captions; premium AI fixes | Strong "why" explanations, but manual selection of a few photos, not a whole trip |
| Tidy (gallery cleaner) | Unclear (an aggregator shows ~150k, unverified) | Freemium | On-device blur/duplicate cleaning, "Best Shot" | Cleaning, not picking |

**Observation:** nobody on Play does *"whole trip → best photos"* automatically.
HotShot and Picker AI need the user to hand-pick 2–12 candidates first, which is
exactly the step Pick removes.

### App Store (iPhone)

| App | Rating | What it does | Notes |
|---|---|---|---|
| [curator](https://curator.so/) | n/a (not read) | Syncs the camera roll, clusters the trip by moment, culls, scores, crops, sequences a carousel and posts it to Instagram/Facebook; explains picks; learns taste; one-time album or always-on | Closest competitor. Pitch: "Apple & Google Memories: 0 posts. curator: a ready carousel." |
| [Picker AI](https://apps.apple.com/us/app/picker-ai-best-photo-picker/id6448671716) | **4.4** (257 ratings) | Rank photos for Instagram, dating, LinkedIn; "Max" mode explains picks from several "expert" views | A review complains there's no history of past rankings and it doesn't fit the photos → app → social workflow |
| [PostCheck](https://apps.apple.com/us/app/postcheck-ai-photo-dump-maker/id6764472664) | n/a (page blocked) | Picks photos, orders a "photo dump" carousel, captions and a song | Limited free posts |
| Tidy | **4.8** (~424 ratings) | On-device cleaner, "Best Shot" | Cleaning |
| Clear Pick, Selects, PicPicks, Curate, GalleryGrade… | — | Many small new "AI photo picker" apps | Crowded and noisy on iPhone |

## What users complain about (from reviews)

| Complaint | Seen in | What Pick does instead |
|---|---|---|
| Paywall appears in the middle of a task (e.g. at delete) | Cleaner apps (PX) | Free core; never paywall a result you've already been shown |
| Constant pop-ups for ~$100/yr subscriptions | Swipewipe | One clear upgrade screen, prices in local currency |
| Deleted photos the user wanted / bad pre-selection | Cleaner Kit, others | Pick **never deletes**; it suggests only |
| Asks for a rating before you've used it | Picker AI | Ask only after a successful result, once |
| No history of past results; doesn't fit the workflow | Picker AI | Save every trip's picks; "save to album" and "share" built in |
| Crashes with many photos | Picker AI | Performance target: 2,000 photos without crashing |

## Store keywords (ASO)

Competitor titles show what people search for:

- "AI photo picker", "best photo picker", "photo dump maker", "best photos",
  "photo selector", "rate my photo"

Pick can own the keywords nobody else uses:

- **"trip photos"**, "travel photos", "best photos from trip", "vacation photos"
- **"wallpaper from my photos"**, "photo to wallpaper"
- "print photos", "photo frame", "best photos to print"
- "blurry photo", "eyes closed photo"

**Suggested Play listing title (30 characters max):**
`Pick: Best Trip Photos AI` (25)

**Short description (80 characters max):**
`Best trip photos for Instagram, wallpapers & prints. Private, on-device AI.` (75)

## Launch requirements

### Google Play
| Requirement | Details |
|---|---|
| Developer account | One-time **$25** registration (check the current fee in Play Console) |
| **Closed testing** (new personal accounts) | **12 testers opted in continuously for 14 days** before applying for production; then a review (reported ≤ 7 days). Organisation accounts (with a D-U-N-S number) are exempt. Plan for **3–4 weeks** before going public |
| **Photo & Video Permissions policy** | Apps using `READ_MEDIA_IMAGES` must either use the system photo picker or submit a **declaration** that broad photo access is core functionality (includes a demo video). Photo-management apps like Pick are the typical approved case, so we keep the permission and submit the declaration |
| Data safety form | Declare that photos are processed on-device and not collected |
| Privacy policy URL | Required, because the app reads photos |
| Target API level | Must target a recent Android API level (Flutter's default usually meets it) |

### Apple App Store
| Requirement | Details |
|---|---|
| Apple Developer Program | **$99/year** (local price shown in the Apple Developer app; Indian developers report about ₹8,700). Enrolment in India is through the Apple Developer app, and some developers report payment problems |
| A Mac, or a cloud Mac | iOS builds need macOS. **Codemagic** can build, sign and upload from Windows, but testing on a real iPhone or the simulator still needs a Mac |
| Photo usage text | `NSPhotoLibraryUsageDescription` (already added) |
| Privacy "nutrition label" | Declare on-device processing, no data collected |
| App Review | Review guidelines; cleaner/AI apps with aggressive subscriptions get extra scrutiny |

## Recommended launch path

1. **Android first** (cheaper, the market gap is there, and Pick is developed on Windows).
   - Week 1–2: MVP running on real phones; calibrate on real trips.
   - Start a **closed test with 12+ friends and travellers** as soon as it's
     usable; the 14-day clock is the longest wait, so start it early.
   - Prepare the permission declaration, data safety form, privacy policy,
     screenshots, and a short demo video.
2. **iPhone second**, once Android shows people come back: join the Apple
   Developer Program and build with Codemagic.
3. **Positioning in the listing**: *"The best photos from your trip, ready for
   Instagram, wallpapers and prints. Private: photos never leave your phone."*

## Sources
- [Picker AI on Google Play](https://play.google.com/store/apps/details?id=com.lionary.pickerai&hl=en) · [Picker AI on the App Store](https://apps.apple.com/us/app/picker-ai-best-photo-picker/id6448671716)
- [HotShot on Google Play](https://play.google.com/store/apps/details?id=com.hotshot.app&hl=en_US)
- [curator](https://curator.so/)
- [Best AI photo selector apps 2026 (Topit)](https://mytopit.com/ai-photo-selector)
- [Tidy on the App Store](https://apps.apple.com/us/app/-/id1330584027) · [Chrome-Stats entry for Tidy](https://chrome-stats.com/d/id1330584027)
- [Swipewipe reviews](https://justuseapp.com/en/app/1583884012/swipewipe/reviews) · [PX reviews](https://justuseapp.com/en/app/6501970852/px-clean-up-iphone-storage/reviews)
- [Play Console: Photo & Video Permissions policy](https://support.google.com/googleplay/android-developer/answer/15800983?hl=en) · [Android: declare data use](https://developer.android.com/privacy-and-security/declare-data-use) · [Picker or declaration (ptkd)](https://ptkd.com/journal/google-play-photo-video-permissions-policy)
- [12 testers, 14 days (DEV Community)](https://dev.to/stacklyn_labs/google-plays-closed-test-rule-12-testers-14-days-no-gaps-335d) · [Closed testing requirements 2026](https://www.testerscommunity.com/blog/google-play-closed-testing-requirements-2026) · [20 → 12 testers change](https://primetestlab.com/blog/google-play-changed-20-to-12-testers)
- [Apple Developer enrolment](https://developer.apple.com/support/enrollment/) · [Codemagic: iOS apps without a Mac](https://blog.codemagic.io/how-to-build-and-distribute-ios-apps-without-mac-with-flutter-codemagic/)
