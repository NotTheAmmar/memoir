# Memoir — Setup & Development

## Prerequisites

- **Flutter SDK:** `/home/ammar/Flutter/sdk` (Flutter 3.50.2 / Dart >= 3.7.0)
- **Java / Gradle / AGP:**
  - JDK 25 (`25.0.4` / `25.0.5`)
  - Gradle `9.5.0` (`android/gradle/wrapper/gradle-wrapper.properties`)
  - Android Gradle Plugin `9.3.1` (`android/settings.gradle`)
  - Kotlin Gradle Plugin `2.4.20` (`android/settings.gradle`)
  - Non-`app` plugin subprojects targeting `< 34` are bumped to `compileSdk = 34` in `android/build.gradle` (app targets `compileSdk = 37`).
- **Environment File:** Copy `.env.example` to `.env` at the repo root and set a 32-character secret:
  ```env
  SHARED_PREFERENCES_ENCRYPTION_KEY=<32-char-key>
  ```
  Never commit `.env`.

## Common Commands

```bash
flutter pub get              # Install dependencies (including local packages/flutter_autofill_service)
flutter analyze              # Run Dart static analyzer
flutter test                 # Run unit tests (test/)
flutter build apk --debug    # Build debug APK (runs Gradle assembleDebug)
flutter build apk --release  # Build minified release APK (uses android/app/proguard-rules.pro)
flutter run                  # Run on connected Android device or emulator
```

## Enabling Android Autofill on Device/Emulator

1. Run the app and complete initial Master Password setup.
2. Open **Settings -> Autofill** inside Memoir and tap **Enable Memoir Autofill**.
3. Select **Memoir** in Android's system Autofill service settings.
4. Add website domains (e.g. `instagram.com`) or app package names to containers, or save credentials directly when logging in on Chrome/apps.

## Notes

- Memoir is an **app** (not a library), so `pubspec.lock` is committed.
- If `packages/flutter_autofill_service` KSP caches become stale after path/build changes, clear `build/flutter_autofill_service` before rebuilding.
