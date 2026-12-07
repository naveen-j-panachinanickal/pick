plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.pickapp.pick"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    buildFeatures {
        resValues = true // for the per-version app name below
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.pickapp.pick"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = maxOf(flutter.minSdkVersion, 23) // ML Kit face detection
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // Test builds: every version installs as its own app ("Pick 1.1.0",
        // com.pickapp.pick.v1_1_0), so older versions stay on the phone for
        // comparison. The store build passes `--android-project-arg store=true`
        // and gets the plain "Pick" / com.pickapp.pick.
        if (project.findProperty("store") == "true") {
            resValue("string", "app_name", "Pick")
        } else {
            val version = flutter.versionName ?: "dev"
            applicationIdSuffix = ".v" + version.replace('.', '_')
            resValue("string", "app_name", "Pick $version")
            // Test builds only need the 64-bit ARM code of modern phones; this
            // drops ONNX Runtime's other chip types (141 MB -> much smaller).
            // The store build is an app bundle, which Play splits per phone.
            ndk { abiFilters += listOf("arm64-v8a") }
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
            // R8 code shrinking broke ML Kit face detection in 1.1.0 (every call
            // failed with a NullPointerException in obfuscated code). Off until
            // proper keep rules are written and tested; speed is unaffected.
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
