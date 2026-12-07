# 2. Tech stack

## Decision: a mobile app, built with Flutter

**Why a mobile app:** the photos are already on the phone. A web or desktop app
would make users transfer hundreds of photos first, which defeats the purpose.

**Why Flutter:**

| Need | Flutter answer |
|---|---|
| Android + iOS from one codebase | Yes, one Dart codebase |
| Read the gallery fast (albums, date filters, thumbnails) | `photo_manager`, mature and widely used |
| On-device face detection (eyes open, smile) | `google_mlkit_face_detection` (Google ML Kit) |
| Custom on-device AI models later | `tflite_flutter` (TensorFlow Lite) |
| Heavy pixel math without freezing the UI | Dart isolates (`compute` / `Isolate.run`) |
| Smooth photo grids | Flutter renders its own UI at 60–120 fps |

### Alternatives considered

| Option | Why not (for now) |
|---|---|
| React Native (Expo) | Good, but on-device ML needs native modules and a custom dev client; the ML ecosystem is thinner |
| Native Kotlin + Swift | Best performance and access to Apple Vision's aesthetic scores, but two codebases to build and maintain |
| Web app / PWA | No real gallery access, and slow image processing in the browser |

Moving a hot path to native later is possible through Flutter platform channels:
for example Apple's Vision framework image-aesthetics API on iOS.

## Packages

| Package | Use |
|---|---|
| `photo_manager` | Permissions, albums, assets, thumbnails |
| `photo_manager_image_provider` | Display assets in grids efficiently |
| `image` | Decode thumbnails and access pixels (pure Dart, works in isolates) |
| `google_mlkit_face_detection` | Faces, eye-open and smile probabilities |
| `path_provider` | Temp folder for the face detector's input file |
| `tflite_flutter` (Phase 2) | Aesthetic model (NIMA-style) |

## AI split

| Layer | Where | Cost | When |
|---|---|---|---|
| Classic computer vision (blur, exposure, color, duplicates) | On-device, Dart | Free | Every photo |
| ML Kit face model | On-device | Free | Every photo |
| Aesthetic model (TFLite) | On-device | Free | Every photo (Phase 2) |
| Vision AI model | Cloud, through our own backend | Paid per call | Shortlist only, opt-in (Phase 2) |

The cloud model is never called from the app directly: API keys must stay on a
small backend (for example a serverless function), which also enforces quotas.

## Requirements
- Flutter 3.24+ (Dart 3.4+)
- Android: minSdk 21+, Android Studio and an Android SDK
- iOS: Xcode on a Mac (iOS builds can't be made on Windows)
