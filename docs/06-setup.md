# 6. Setup

## 1. Install the tools (Windows)

1. **Git**: https://git-scm.com/download/win
2. **Flutter SDK**: follow https://docs.flutter.dev/get-started/install/windows/mobile
   (unzip it to e.g. `C:\dev\flutter` and add `C:\dev\flutter\bin` to PATH)
3. **Android Studio**: install it, then in SDK Manager install the Android SDK,
   Command-line Tools and an emulator image
4. Check that everything is set up:

```powershell
flutter doctor
```

Fix anything `flutter doctor` marks with ✗ (usually Android licenses:
`flutter doctor --android-licenses`).

## 2. Generate the platform folders

The repository holds only the Dart code. Generate the Android/iOS shells in this
folder. Existing files such as `lib/` and `pubspec.yaml` are kept.

```powershell
flutter create . --project-name pick --org com.pickapp --platforms android,ios
```

```powershell
flutter pub get
```

If `pub get` reports version conflicts, run:

```powershell
flutter pub upgrade --major-versions
```

## 3. Permissions

> Already done in this repository: the Android permissions, `minSdk` 23 and the
> iOS photo-library description are added. On a Mac, still set
> `platform :ios, '15.5'` in `ios/Podfile` after the first `pod install` creates it.

### Android: `android/app/src/main/AndroidManifest.xml`
Add these inside `<manifest>`, above `<application>`:

```xml
<uses-permission android:name="android.permission.READ_MEDIA_IMAGES" />
<uses-permission android:name="android.permission.READ_MEDIA_VISUAL_USER_SELECTED" />
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32" />
```

### Android: `android/app/build.gradle` (or `build.gradle.kts`)
ML Kit needs `minSdk` 21 or higher. Set `minSdk = 23` in `defaultConfig` to be safe.

### iOS: `ios/Runner/Info.plist`
```xml
<key>NSPhotoLibraryUsageDescription</key>
<string>Pick analyses your trip photos on this device to find the best ones.</string>
```
In `ios/Podfile`, set `platform :ios, '15.5'` (required by ML Kit).

## 4. Run

```powershell
flutter test
```

Connect an Android phone with USB debugging on, or start an emulator, then:

```powershell
flutter run
```

Tip: an emulator has no photos. Use a real phone, or drag some photos into the
emulator window first.
