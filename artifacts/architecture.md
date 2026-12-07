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
     - `/autofill`: `AutofillHandler.handleCurrentFillRequest()` resolves direct URL matches first, then `linkedSites` matches (`<Name> (Linked)`), then up to 10 fallback containers (`LIMIT 10`), and finishes the activity.
     - `/autofill_select`: Switches `AutofillCoordinatorApp` to `PickCredentialSheet` (with optional *"Link to \<site\>"* toggle) -> `resultWithDataset`.
     - `/autofill_save`: Switches `AutofillCoordinatorApp` to `SaveCredentialSheet` (supports saving new credentials or updating an existing matching container) -> `onSaveComplete`.
   - Wrapped in `try/catch` with `AutofillHandler.cancelOrFinish()` so `AutofillActivity` always finishes cleanly.

## Vendored Autofill Plugin

`packages/flutter_autofill_service` is vendored from `flutter_autofill_service` 0.21.0 with Android fixes:
- Web HTML heuristics in `FlutterAutofillService.kt` (`type="email"`, `autocomplete`, `id`, `name`, `placeholder`, and blocking non-text/search inputs).
- Safe `onSaveRequest` text extraction and fallback field lookup.
- Fixed swapped `usernameId`/`passwordId` destructuring, `SaveInfo` preservation when 0 matches exist, `onSaveComplete` finishing the activity, and `cancelAutofill` / null-structure activity teardown in `FlutterAutofillPlugin.kt`.

## Key Conventions

- Utility/service classes (`SQLite`, `Encryptor`, `AutofillHandler`, `UserPreferences`, etc.) are `abstract final` classes with `static` members.
- `Container` is aliased as `import 'package:memoir/models/container.dart' as my;` wherever Flutter's `Container` widget is in scope.
- All CRUD and confirmation dialogs use modal bottom sheets (`Sheet` wrapper).
