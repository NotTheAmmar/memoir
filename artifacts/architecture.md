# Memoir — Architecture

## High-Level Structure

Memoir is structured into four layers under `lib/`:

- `lib/models/` — Data models (`Container`), route constants (`Routes`), asset paths (`Assets`), and storage keys (`StorageKey`).
- `lib/services/` — Platform & storage wrappers:
  - `LocalStorage` (`SharedPreferences` + `EncryptedSharedPreferences` keyed from `.env`).
  - `UserPreferences` (typed getters/setters and `themeNotifier` for reactive theme updates).
  - `LocalAuthenticator` (`local_auth` biometric/device-lock wrapper).
  - `InstalledAppsCache` (two-phase in-memory cache of installed Android apps and per-package icons for `AppPickerSheet`, `AppIconWidget`, and linked-app pills).
- `lib/controllers/` — Business logic:
  - `SQLite` (`sqflite` v4 database, AES field encryption on write/read, domain & linked-site matching).
  - `Encryptor` (Argon2id key derivation, AES-CBC per-field encryption, RSA + AES-CBC `.bin` backup encryption).
  - `PasswordGenerator` (configurable random password generation & strength scoring).
  - `AutofillHandler` (bridges `flutter_autofill_service` with `SQLite` and `UserPreferences`).
- `lib/app/` & `lib/views/` — UI shells, screens, modal bottom sheets, and reusable widgets.

## Dual Entrypoints (Normal App vs. Android Autofill)

Memoir separates normal app launches from Android Autofill overlays to avoid black screens, activity stacking, and ANRs:

1. **Normal Launch (`MainActivity` -> `main()`):**
   - Extends `FlutterFragmentActivity` with `LaunchTheme` / `NormalTheme` and recursively marks `window.decorView` (including `FlutterView`) as `View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS` so Android's autofill framework never prompts inside Memoir's own screens.
   - Initializes `.env`, `SQLite`, `UserPreferences`, `LocalAuthenticator`, `SecureAppSwitcher`, and `AutofillHandler`.
   - Launches `App` (`SplashScreen` -> `SetupPage` -> `PasswordSetupPage` or `AuthenticationPage` -> `VaultPage`).
2. **Autofill Launch (`AutofillActivity` -> `autofillEntryPoint()`):**
   - Extends `FlutterActivity` with `AutofillTheme` (`Theme.Translucent.NoTitleBar`), `BackgroundMode.transparent`, `launchMode="standard"`, and `excludeFromRecents="true"`.
   - Reuses a cached `FlutterEngine` (`autofill_engine` via `FlutterEngineCache`) and notifies Dart of subsequent intents over `com.vaultasic.memoir/autofill_host` so repeated autofill triggers avoid cold-start lag.
   - Initializes only `.env`, `SQLite`, and `UserPreferences` once, mounting `AutofillCoordinatorApp` (`SizedBox.shrink()` when idle):
     - `/autofill`: `AutofillHandler.handleCurrentFillRequest()` resolves direct URL matches first, then `linkedSites` matches (`<Name> (Linked)`), then up to 10 fallback containers (`LIMIT 10`), and finishes the activity (skipping any target in `UserPreferences.autofillBlockedTargets`).
     - `/autofill_select`: Switches `AutofillCoordinatorApp` to `PickCredentialSheet` (with optional *"Link to \<site\>"* toggle and inline **"Generate & Fill Password"** generator) -> `resultWithDataset`.
     - `/autofill_save`: Switches `AutofillCoordinatorApp` to `SaveCredentialSheet` (supports saving new credentials with auto-suggested category, updating an existing matching container, or adding the site/app to the autofill blocklist via *"Never ask"*) -> `onSaveComplete`. Skips prompting if no non-empty password was captured or the target is blocked.
   - Wrapped in `try/catch` with `AutofillHandler.cancelOrFinish()` so `AutofillActivity` always finishes cleanly.

## Vendored Autofill Plugin

`packages/flutter_autofill_service` is vendored from `flutter_autofill_service` 0.21.0 with Android fixes:
- Web HTML heuristics in `FlutterAutofillService.kt` (`type="email"`, `autocomplete`, `id`, `name`, `placeholder`, blocking non-text/search inputs, tightened `passwordHints`, and exact `InputType` variation matching).
- Safe `onSaveRequest` text extraction, fallback field lookup, blank-password save suppression (preventing false-positive save prompts on non-password inputs), and native `AutofillPreferenceStore.blockedTargets` enforcement on fill/save.
- Fixed swapped `usernameId`/`passwordId` destructuring, `SaveInfo` gating (`allowDelayedUserOnly` only when a sign-in username/email field is detected), `resultWithDataset` skipping empty fields so password-only generation preserves already-typed usernames/emails, `onSaveComplete` finishing the activity, and `cancelAutofill` / null-structure activity teardown in `FlutterAutofillPlugin.kt`.

## Key Conventions

- Utility/service classes (`SQLite`, `Encryptor`, `AutofillHandler`, `UserPreferences`, etc.) are `abstract final` classes with `static` members.
- `Container` is aliased as `import 'package:memoir/models/container.dart' as my;` wherever Flutter's `Container` widget is in scope.
- All CRUD and confirmation dialogs use modal bottom sheets (`Sheet` wrapper).
