# Used by release builds (isMinifyEnabled / isShrinkResources are on).
# Flutter's engine and most plugins ship their own consumer rules; these cover the
# parts that rely on reflection or are referenced only from the manifest.

# Flutter embedding
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-dontwarn io.flutter.embedding.**
# Deferred components reference Play Core, which the app does not bundle.
-dontwarn com.google.android.play.core.**

# Firebase (Auth, Firestore) and Google Sign-In / Play services
-keep class com.google.firebase.** { *; }
-dontwarn com.google.firebase.**
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.android.gms.**

# flutter_local_notifications: Gson-serialises its scheduled-notification models
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keepattributes Signature
-keepattributes *Annotation*

# home_widget + our widget provider (named in the manifest, built by reflection)
-keep class es.antonborri.home_widget.** { *; }
-keep class com.sakithasamarathunga.costly.CostlyWidgetProvider { *; }
-keep class com.sakithasamarathunga.costly.MainActivity { *; }

# local_auth (BiometricPrompt via AndroidX)
-keep class io.flutter.plugins.localauth.** { *; }
-keep class androidx.biometric.** { *; }
-keep class androidx.fragment.app.** { *; }
