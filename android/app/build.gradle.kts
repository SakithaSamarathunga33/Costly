import java.io.File

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Required env var: fails the build when unset or empty (GitHub Actions sets missing
// secrets to ""), so a release is never signed with a default password.
fun env(name: String): String =
    System.getenv(name)?.takeIf { it.isNotEmpty() }
        ?: throw GradleException("$name is not set (needed to sign the release build)")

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

    // github: the sideloaded APK on GitHub Releases, which may read bank SMS
    // (READ_SMS in src/github/AndroidManifest.xml). play: the Play Store
    // bundle, with no SMS permission until Play approves the declaration.
    // Same applicationId, so either can replace the other after an uninstall.
    // Run with `flutter run --flavor github` (or play); Dart reads `appFlavor`.
    flavorDimensions += "store"
    productFlavors {
        create("github") { dimension = "store" }
        create("play") { dimension = "store" }
    }

    signingConfigs {
        // CI (CI=true) restores the keystore and points COSTLY_KEYSTORE at it; all three
        // passwords/alias come from secrets and there are NO defaults, so a missing
        // secret fails the build instead of signing with a guessable key.
        // Locally, with COSTLY_KEYSTORE unset, release builds fall back to the debug
        // key (fine for testing, never publish that build).
        create("release") {
            val ks = System.getenv("COSTLY_KEYSTORE")
            if (ks != null) {
                storeFile = file(ks)
                storePassword = env("COSTLY_STORE_PASSWORD")
                keyAlias = env("COSTLY_KEY_ALIAS")
                keyPassword = env("COSTLY_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            val ci = System.getenv("CI") == "true"
            if (System.getenv("COSTLY_KEYSTORE") == null && ci) {
                throw GradleException("COSTLY_KEYSTORE is not set: refusing a CI release build signed with the debug key")
            }
            signingConfig = if (System.getenv("COSTLY_KEYSTORE") != null)
                signingConfigs.getByName("release") else signingConfigs.getByName("debug")
            isMinifyEnabled = true
            isShrinkResources = true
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
