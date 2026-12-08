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

The engineering docs live here, next to the code:

| Doc | What's in it |
|---|---|
| [Tech stack](docs/02-tech-stack.md) | Why Flutter, and what else was considered |
| [Architecture](docs/03-architecture.md) | Modules, data flow, folder layout |
| [AI pipeline](docs/04-ai-pipeline.md) | How each photo is scored, formulas and thresholds |
| [Setup](docs/06-setup.md) | Install Flutter, generate platforms, run the app |
| [Licences](docs/09-licences.md) | Free-for-commercial-use check of every AI model |

Product, research and business documents (vision, roadmap, competitor and
store research, working principles) are kept outside this repo.

## Quick start

See [docs/06-setup.md](docs/06-setup.md). In short:

```powershell
flutter create . --project-name pick --org com.pickapp --platforms android,ios
flutter pub get
flutter test
flutter run
```

## Status

Version 1.4.0 is built and waiting for its phone test. [CHANGELOG.md](CHANGELOG.md)
lists what each version added. Tested APKs are kept in `releases/`, outside git.

Next: validating the idea with real users before adding more features.
