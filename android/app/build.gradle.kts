import java.io.File

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Env var, or [fallback] when unset/empty (GitHub Actions sets missing secrets to "").
fun env(name: String, fallback: String) =
    System.getenv(name)?.takeIf { it.isNotEmpty() } ?: fallback

android {
    namespace = "com.example.expense_tracker"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.expense_tracker"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        getByName("debug") {
            // CI restores the shared keystore and points COSTLY_KEYSTORE at it so every
            // release is signed with the same key (Google Sign-In SHA-1 + in-app updates).
            // Locally the default ~/.android/debug.keystore is used.
            // The "android" defaults only fit the stock debug keystore: for a real release
            // key set COSTLY_STORE_PASSWORD / COSTLY_KEY_ALIAS / COSTLY_KEY_PASSWORD.
            System.getenv("COSTLY_KEYSTORE")?.let {
                storeFile = file(it)
                storePassword = env("COSTLY_STORE_PASSWORD", "android")
                keyAlias = env("COSTLY_KEY_ALIAS", "androiddebugkey")
                keyPassword = env("COSTLY_KEY_PASSWORD", "android")
            }
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }

    applicationVariants.all {
        outputs.all {
            val output = this as com.android.build.gradle.internal.api.BaseVariantOutputImpl
            // Names the APK in Gradle’s package output (see apk/release below).
            output.outputFileName = "Costly.apk"
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}

// Flutter’s Gradle plugin always copies the release APK into
// `build/app/outputs/flutter-apk/` and renames it to `app-release.apk` (see FlutterPlugin.kt).
// Duplicate it as `Costly.apk` there so the Flutter output path matches your app name.
afterEvaluate {
    tasks.named("assembleRelease").configure {
        doLast {
            val flutterApkDir = layout.buildDirectory.dir("outputs/flutter-apk").get().asFile
            val appRelease = File(flutterApkDir, "app-release.apk")
            val costly = File(flutterApkDir, "Costly.apk")
            if (appRelease.exists()) {
                appRelease.copyTo(costly, overwrite = true)
            }
        }
    }
}
