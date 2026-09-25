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
    namespace = "com.sakithasamarathunga.costly"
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
        // Fixed for life: Play ties the listing to this id after the first upload.
        applicationId = "com.sakithasamarathunga.costly"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        getByName("debug") {
            // CI restores the shared keystore and points COSTLY_KEYSTORE at it so every
            // release is signed with the same key (Google Sign-In SHA-1; Play upload key).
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
