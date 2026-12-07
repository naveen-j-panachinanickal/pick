# Pick — AI photo picker for travellers

You come back from a trip with 800 photos. Pick finds the 20 worth posting.

Pick is a mobile app (Android + iOS) that scans the photos from a trip and uses
on-device AI to:

- throw out blurry, badly exposed and eyes-closed shots
- collapse bursts and near-duplicates into one best shot
- rank what is left by quality
- suggest the best photos for **social posts**, **phone wallpapers** and **prints/frames**

Photos never leave the phone for the core features: the analysis runs on the device.

## Docs

| Doc | What's in it |
|---|---|
| [Product vision](docs/01-product-vision.md) | Problem, users, features, MVP scope, monetization ideas |
| [Tech stack](docs/02-tech-stack.md) | Why Flutter, and what else was considered |
| [Architecture](docs/03-architecture.md) | Modules, data flow, folder layout |
| [AI pipeline](docs/04-ai-pipeline.md) | How each photo is scored, formulas and thresholds |
| [Roadmap](docs/05-roadmap.md) | Phases from MVP to a product |
| [Setup](docs/06-setup.md) | Install Flutter, generate platforms, run the app |
| [Competitors](docs/07-competitors.md) | Existing apps, gaps, and where Pick can win |
| [App store research](docs/08-app-store-research.md) | Store competitors, user complaints, keywords, launch requirements |
| [Licences](docs/09-licences.md) | Free-for-commercial-use check of every AI model |

## Quick start

See [docs/06-setup.md](docs/06-setup.md). In short:

```powershell
flutter create . --project-name pick --org com.pickapp --platforms android,ios
flutter pub get
flutter test
flutter run
```

## Status

**v1.0.0 (base app, 7 December 2026).** The on-device scoring pipeline and the core
screens work on a real phone (Galaxy S23): 525 photos analysed in about 3 minutes
(debug build), with no crashes. `flutter analyze` is clean and all 26 unit tests pass
(Flutter 3.50.2). The APK is kept in `releases/pick-1.0.0-debug.apk`.

Next: speed (target under 2 minutes for 500 photos), then the improvements in
[the roadmap](docs/05-roadmap.md).
