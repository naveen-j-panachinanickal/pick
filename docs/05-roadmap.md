# 5. Roadmap

## Strategy (decided December 2026)

**Get into the market first, monetize later. Make it perfect before charging.**

- **Free.** Competitors (Picker AI, curator, HotShot, the cleaner apps) put their
  best features behind paywalls and subscriptions, and users complain about it.
  Pick launches **fully free, with no ads and no paywall**, to win users and trust.
- **Android first.** The Android "AI photo picker" apps have only 100+ downloads
  each, and the strongest competitor (curator) is iPhone-only.
- **Different angle.** Not "rank the 5 photos I chose" but **"give me my trip,
  get back finished results"**: posts, wallpapers and prints, with every pick explained.
- **Quality before growth.** Each phase has a quality bar that must be met before
  moving on. A free app that picks the wrong photos still loses users.

The on-device design is what makes free possible: analysing photos costs nothing
per user, so there are no server bills to pay while growing.

See [07-competitors.md](07-competitors.md) and [08-app-store-research.md](08-app-store-research.md).

---

## Phase 0: Foundations ✅
- [x] Product vision, tech stack, architecture, AI pipeline docs
- [x] Flutter project with on-device scoring pipeline and core screens
- [x] 26 unit tests passing, analyzer clean
- [x] Competitor and app store research

## Phase 1: Make it work on a real phone (now)
- [x] Android SDK + phone set up; first run of Pick (v1.0.0: 525 photos in ~3 min, no crashes)
- [ ] Fix whatever breaks on a real device
- [ ] Test on 3–5 of your own real trips
- [ ] Cache analysis per photo (SQLite/Drift) so re-opening a trip is instant
- [ ] Show the best photos **while** the rest are still analysing

**Quality bar:** 500 photos analysed in under 2 minutes on a mid-range phone, 2,000 photos without crashing.

## Phase 2: Make the picks *right* (the most important phase)
- [ ] Debug "export scores" to compare Pick's choices with yours
- [ ] Hand-label ~200 photos from real trips (keep / skip / best)
- [ ] Calibrate thresholds; fit a small learned model on the raw metrics
- [ ] On-device aesthetic model (NIMA-style TFLite) for composition and "wow"
- [ ] Scene labels (beach, mountain, food, people) and horizon-tilt detection
- [x] Swipe left/right to browse photos in the photo view (v1.1.0)
- [ ] Keep/skip review mode, which feeds "learn my taste" (later; browsing comes first, by choice)

**Quality bar:** at least 7 of Pick's top 10 are photos you would have chosen yourself.

## Phase 2b: People filter, "photos of Ram, of Sree, or both"
Runs **after** the analysis, on demand, so the main analysis stays fast.

- [ ] Choose a face-recognition model whose **licence allows commercial use**, for both
      the weights and their training data. Many free face models are research-only.
      Checked in [09-licences.md](09-licences.md): **SFace (Apache 2.0)** chosen, dlib backup.
- [x] "Find people" step (v1.2.0): crop each main face (ML Kit already finds them), turn it into a
      face fingerprint (embedding) with the model, and group similar faces into people
- [x] People row on the results screen (v1.2.0): a face circle per person; tap to name ("Ram", "Sree")
- [x] Filters (v1.2.0): **Ram alone** (Ram is the only main person), **Sree alone**, **Ram + Sree
      together**, and "includes Ram" as an extra option
- [ ] Merge two groups that are the same person; remove a wrong face from a group
- [ ] Privacy: face fingerprints and names stay on the phone, are never uploaded, and can
      be deleted in one tap. Declare it in the privacy policy and Play's data safety form
      (face data is sensitive biometric data)

**Quality bar:** on a real trip, at least 9 of 10 photos under "Ram alone" really are Ram alone.
## Phase 3: Finished results, the differentiator
- [ ] Smart crops: Instagram 4:5 and 1:1, stories 9:16, phone wallpaper, desktop wallpaper
- [ ] **Set as wallpaper** directly (Android)
- [ ] Frames and borders for printing, plus simple collage templates
- [ ] Save picks to a "Pick: <trip>" album; share straight to Instagram/WhatsApp
- [ ] Trip history: every past trip and its picks are kept

**Quality bar:** from opening the app to a posted photo or set wallpaper in under 3 minutes.

## Phase 4: Polish and closed test
- [ ] Onboarding (one screen: "pick your trip"), app icon, name and branding
- [ ] Privacy policy; Play data-safety form ("photos are processed on-device, nothing collected")
- [ ] Play **photo permission declaration** with demo video
- [ ] Crash reporting
- [ ] **Closed test: 12+ testers for 14 days** (Google's rule for new accounts), chosen from travellers
- [ ] Collect feedback; fix the top issues

**Quality bar:** no crashes in the closed test; testers would recommend it.

## Phase 5: Launch on Google Play (free)
- [ ] Store listing built on the open keywords: "best trip photos", "travel photos",
      "wallpaper from my photos", "photos to print"
- [ ] Screenshots and a short video showing trip in, finished results out
- [ ] Launch to travel communities (Instagram, Reddit, YouTube travel creators)
- [ ] **Post-trip reminder**: "You took 340 photos in Goa. Want your top 20?"
- [ ] Optional, removable "made with Pick" mark on frames and collages, for sharing

**Measure:** installs, % of users who finish a trip, % who come back for a second trip, store rating.

## Phase 6: iPhone
- [ ] Apple Developer Program; build with Codemagic (no Mac needed to build)
- [ ] Test on real iPhones; App Store launch

## Phase 7: Monetize, only once Pick has users who love it
Start only once retention is proven (users come back for their next trip).
Principles:
- The core (picking the best photos) **stays free forever**.
- No ads inside the user's photos, no paywall in the middle of a task, no surprise subscriptions.
- Prices in local currency (rupees for India).

Options to test then (see [01-product-vision.md](01-product-vision.md)):
- Pro add-ons: cloud AI captions/hashtags, premium frames and collage packs, unlimited trip history
- Print partnerships: order prints and frames of your picks
- One-time unlock vs. a low-cost yearly plan
