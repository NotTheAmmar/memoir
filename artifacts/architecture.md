# Memoir — Architecture

## High-Level Structure

Memoir is structured into four layers under `lib/`:

- `lib/models/` — Data models (`Container`, `ContainerCategories`), route constants (`Routes`), asset paths (`Assets`), and storage keys (`StorageKey`).
- `lib/services/` — Platform & storage wrappers:
  - `LocalStorage` (`SharedPreferences` + `EncryptedSharedPreferences` keyed from `.env`).
  - `UserPreferences` (typed getters/setters including categories, autofill blocklist, appearance customization, vault salt/verifier hash, and `themeNotifier` for reactive theme updates).
  - `LocalAuthenticator` (`local_auth` biometric/device-lock wrapper).
  - `InstalledAppsCache` (two-phase in-memory cache of installed Android apps and per-package icons for `AppPickerSheet`, `AppIconWidget`, and linked-app pills).
- `lib/controllers/` — Business logic:
  - `SQLite` (`sqflite` v5 database with `category` column, AES field encryption on write/read, lazy CBC -> GCM migration, domain & linked-site matching).
  - `Encryptor` (Argon2id key derivation with random 16-byte salt & verifier hash, authenticated `v2:` AES-256-GCM per-field encryption with CBC read fallback, passphrase v2 `.bin` backup crypto, and transitional legacy RSA v1 backup support).
  - `PasswordGenerator` (configurable random password generation & strength scoring).
  - `AutofillHandler` (bridges `flutter_autofill_service` with `SQLite` and `UserPreferences`, enforcing blocklists and site normalization).
- `lib/app/` & `lib/views/` — UI shells (`App`, `AutofillCoordinatorApp`, `theme.dart` tokens/presets), retro-minimal screens, full-screen create/edit pages, modal bottom sheets, and shared chrome/motion widgets (`RetroBackdrop`, `MemoirLogoMark`, `RetroSquareIconButton`, `RetroCopyButton`, `StaggeredReveal`, `RetroSectionHeader`).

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
     - `/autofill`: `AutofillHandler.handleCurrentFillRequest()` resolves direct URL matches first, then `linkedSites` matches (`<Name> (Linked)`), or returns empty datasets when unmatched. For password fields on signup/unknown screens, `FillResponse` adds a direct **"Generate password"** option alongside **"Choose another credential"**.
     - `/autofill_generate`: Opens `GeneratePasswordSheet` directly with a freshly generated password (with Preferences / Regenerate / Copy and single-tap **"Fill Password"**) -> `resultWithDataset` (`EXTRA_AUTHENTICATION_RESULT`), skipping the credential picker completely.
     - `/autofill_select`: Switches `AutofillCoordinatorApp` to `PickCredentialSheet` (searchable vault picker with optional *"Link to \<site\>"* toggle) -> `resultWithDataset` (`EXTRA_AUTHENTICATION_RESULT`).
     - `/autofill_save`: Switches `AutofillCoordinatorApp` to `SaveCredentialSheet` (supports saving new credentials with auto-suggested categories, updating an existing matching container, or adding the site/app to the autofill blocklist via *"Never ask"*) -> `onSaveComplete`. Skips prompting if no non-empty password was captured or the target is blocked.
     - `/autofill_never`: Invoked directly by Android's `SaveInfo.NEGATIVE_BUTTON_STYLE_NEVER` action button before saving, adding the target site/package to `UserPreferences.autofillBlockedTargets` and finishing silently via `cancelOrFinish()`.
   - Wrapped in `try/catch` with `AutofillHandler.cancelOrFinish()` so `AutofillActivity` always finishes cleanly.

## Vendored Autofill Plugin

`packages/flutter_autofill_service` is vendored from `flutter_autofill_service` 0.21.0 with Android fixes:
- Web HTML heuristics in `FlutterAutofillService.kt` (`type="email"`, `autocomplete`, `id`, `name`, `placeholder`, `new-password`, blocking non-text/search inputs, tightened `passwordHints`, and exact `InputType` variation matching), Soul Browser support + URL-bar host fallback + `FillContext.getFocusedId()` + signup/login classifier in `AssistStructureParser.kt`, field-bucketed *"Choose another credential"* datasets (password vs. identifier) so WebView virtual fields preserve exact password-field focus, and `resultWithDataset` returning under `EXTRA_AUTHENTICATION_RESULT` with focused-field priority across Android 12+.
- System-themed native autofill dropdown layouts (`multidataset_service_entry_item.xml`, `multidataset_service_list_item.xml`) using OS popup surface/text colors with `monospace` subtitles and adaptive tangerine vectors (`ic_person_24dp.xml`).
- Safe `onSaveRequest` text extraction, fallback field lookup, blank-password save suppression (preventing false-positive save prompts on non-password inputs), native `SaveInfo.NEGATIVE_BUTTON_STYLE_NEVER` (`neverIntentSender` -> `fillRequestedNever`), and native `AutofillPreferenceStore.blockedTargets` enforcement on fill/save.
- Fixed swapped `usernameId`/`passwordId` destructuring, `SaveInfo` gating (`allowDelayedUserOnly` only when a sign-in username/email field is detected), `resultWithDataset` skipping empty fields so password-only generation preserves already-typed usernames/emails, `onSaveComplete` finishing the activity, and `cancelAutofill` / null-structure activity teardown in `FlutterAutofillPlugin.kt`.

## Key Conventions

- Utility/service classes (`SQLite`, `Encryptor`, `AutofillHandler`, `UserPreferences`, `ContainerCategories`, etc.) are `abstract final` classes with `static` members.
- `Container` is aliased as `import 'package:memoir/models/container.dart' as my;` wherever Flutter's `Container` widget is in scope.
- Hybrid navigation: quick-view (`ContainerSheet`), autofill overlays (`PickCredentialSheet`, `SaveCredentialSheet`), pickers, and confirmations use modal bottom sheets (`Sheet` wrapper), while multi-field container forms (`NewContainerSheet`, `EditContainerSheet`) push full-screen `Scaffold` routes with `SingleChildScrollView` so all `FormField`s remain mounted while typing or scrolling.
