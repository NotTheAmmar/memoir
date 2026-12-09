# Memoir

A personal, offline-first password manager for **Android** built with Flutter. Memoir stores your credentials locally on-device in an authenticated AES-256-GCM encrypted SQLite vault, protected by a master password and optional biometric lock, and integrates directly with Android's system Autofill Framework.

Latest APK downloads are available on [GitHub Releases](https://github.com/NotTheAmmar/memoir/releases).

## Features

- **Master Password & Verifier Authentication** — Vault access is gated behind a strong master password (enforcing length, casing, digits, and special characters), verified via an Argon2id verifier hash (no plaintext master password stored on disk), followed by onboarding defaults for random password generation.
- **Authenticated AES-256-GCM Encryption** — Stored credentials (`username`, `email`, `phone`, `password`, and `notes`) are AES-256-GCM encrypted at rest using a key derived from your master password and a random 16-byte salt via Argon2id (with automatic migration from `v3.0.0` AES-CBC vaults).
- **Multi-Categories & Auto-Categorization** — Assign multiple categories to any container using built-in presets (`Apps`, `Websites`, `Email`, `Social`, `Finance`, `Work`, `Gaming`, `Shopping`, `Dev`, `Other`) or custom categories, with offline keyword/domain auto-suggestions, interactive Vault filter chips, and an **"Auto-Categorize Entries"** tool in Settings for existing uncategorized entries.
- **Android System Autofill** — Works across Android browsers (including Soul Browser, Chrome, Firefox, Brave, etc.) and native apps via a vendored, customized `flutter_autofill_service` plugin and a dedicated translucent `AutofillActivity`:
  - **Automatic Match & Fill** (`/autofill`) for primary URLs, linked apps/domains, and multi-step sign-in flows (showing only *"Choose another credential"* when unmatched).
  - **Direct Password Generation** (`/autofill_generate`) shown directly in Android's autofill popup on password fields during registration/new-password entry, pre-generating a strong password for one-tap filling before Android prompts to save once on submit.
  - **Interactive Credential Picker** (`/autofill_select`) with search, one-tap *"Also link to this site/app"*, and a subtle new-account fallback on login screens.
  - **Save, Update & Immediate Blocklist** (`/autofill_save`, `/autofill_never`) with false-positive non-password suppression, a native Android Save bar **"Never"** action, and one-tap **"Never ask for this site/app"** exclusions managed in Settings.
- **Multi-Identifier Containers** — Store independent `Username`, `Email`, `Phone`, `Password`, `URL / Website`, and `Notes` fields on every container, with automatic favicon loading from the primary URL.
- **Linked Apps & Additional Websites** — Link installed Android apps from a cached, lazily-rendered picker (displayed as pills with each app's real launcher icon and name) and optionally attach extra website domains for multi-domain or OAuth/SSO logins.
- **Biometric App Lock + Master Password** — Optional device-level lock (fingerprint / PIN / pattern) on launch via `local_auth` as an outer layer before the always-required Master Password unlock screen.
- **Privacy Screen** — Automatic app-switcher blurring via `secure_app_switcher`, plus autofill suppression on Memoir's own screens so passwords never leak into Android's autofill framework or task switcher.
- **Random Password Generator** — Configurable default length and character sets (lowercase, uppercase, numbers, special characters) with live strength feedback.
- **Encrypted Backup & Restore** — Export your vault to an **Argon2id + AES-256-GCM passphrase-protected `.bin` file** (`Documents/Memoir`, using your Master Password or a custom passphrase), plus transitional compatibility for legacy RSA `.bin` backups (deprecated, removed in `v4.0.0`).
- **Modern-Minimal Retro Design** — Fixed Warm Paper light and Matte Charcoal dark palettes unaffected by wallpaper colors, `RobotoMono` metadata, theme-accent-aware vector logo mark + launcher icon, restyled native autofill popup UI, smooth screen & sheet animations, full-screen editors paired with quick-view/autofill bottom sheets, and Appearance settings for Theme Mode, Accent Color presets, animated/static Background Textures, and Compact Vault density.
- **Developer Mode** — Hidden option (7-tap easter egg on the Version row in Settings) for exporting legacy RSA keypairs and toggling private-key prompts during restore.

## Architecture

```text
lib/
├── main.dart                         # App & cached autofill entrypoints, storage permission helper
├── extensions.dart                   # BuildContext convenience extensions
├── app/
│   ├── app.dart                      # Main MaterialApp with routes and reactive theme wiring
│   ├── autofill_coordinator_app.dart # Dedicated UI shell for /autofill, /autofill_select, /autofill_save
│   ├── theme.dart                    # Fixed retro-minimal palettes, accents, background effects, tokens
├── models/
│   ├── assets.dart                   # Static asset path constants
│   ├── category.dart                 # Built-in categories + offline domain/name suggester
│   ├── container.dart                # Container data model (multi-identifier, category, linkedSites)
│   ├── routes.dart                   # Named route constants
│   └── storage_keys.dart             # Preference key constants
├── controllers/
│   ├── autofill_handler.dart         # Bridges flutter_autofill_service with SQLite & UserPreferences
│   ├── database.dart                 # SQLite v5 wrapper, field crypto, CBC->GCM migration, domain matching
│   ├── encryptor.dart                # Argon2id KDF, AES-256-GCM field/backup crypto, legacy RSA fallback
│   └── password_generator.dart       # Random password generation + strength scoring
├── services/
│   ├── installed_apps_cache.dart     # Two-phase in-memory app list & icon cache + package heuristics
│   ├── local_authenticator.dart      # Biometric/device-lock wrapper (local_auth)
│   ├── local_storage.dart            # SharedPreferences + EncryptedSharedPreferences (.env keyed)
│   └── user_preferences.dart         # Central settings, appearance preferences, blocklist & key storage
└── views/
    ├── screens/
    │   ├── splash_screen.dart        # Splash → setup / biometric / vault routing
    │   ├── setup.dart                # First-run master password creation
    │   ├── password_setup.dart       # First-run default random password preferences
    │   ├── authentication.dart       # Master password login
    │   ├── error.dart                # Global error widget with restart
    │   ├── qr_scanner.dart           # QR code scanner for legacy public key import
    │   ├── vault/
    │   │   ├── vault.dart            # Main vault page
    │   │   └── widgets/              # ContainersBuilder, ContainersList, EmptyVault
    │   └── settings/
    │       ├── settings.dart         # Settings hub
    │       ├── autofill_settings.dart    # Android Autofill status & excluded sites/apps manager
    │       ├── appearance.dart       # Theme, accent, texture, and compact density customization
    │       ├── security.dart         # App lock, fingerprint toggle, legacy public key QR
    │       ├── password_generation.dart  # Generator defaults
    │       ├── backup_restore.dart   # Passphrase v2 & legacy RSA export/import with duplicate policies
    │       ├── developer.dart        # Legacy RSA keypair export, prompt-private-key toggle
    │       └── widgets/              # ExpansionListTile
    ├── sheets/
    │   ├── app_picker.dart           # Cached, searchable installed-app picker sheet
    │   ├── backup_passphrase.dart    # Master Password / custom passphrase backup sheet
    │   ├── confirm_action.dart       # Generic yes/no bottom sheet
    │   ├── container.dart            # Read-only container view with expandable Used On & Notes
    │   ├── edit_container.dart       # Full-screen edit container page
    │   ├── new_container.dart        # Full-screen create container page
    │   ├── password_preferences.dart # Temporary overrides for random password generation
    │   ├── pick_credential.dart      # Interactive autofill credential selector & password generator
    │   ├── private_key.dart          # Choose private key source for legacy RSA restore
    │   ├── public_key_scanner.dart   # QR / clipboard public key input for legacy RSA export
    │   ├── save_credential.dart      # Autofill save / update / blocklist credential sheet
    │   └── widgets/                  # LinkedSitesEditor, PasswordTools, Sheet
    └── widgets/
        ├── app_icon_widget.dart      # AppIconWidget & AppPillLabel (real app icon + name pills)
        ├── category_picker.dart      # Built-in + custom category selector chips
        ├── favicon_widget.dart       # Cached domain favicon with subtle border & globe fallback
        └── retro_chrome.dart         # RetroBackdrop, MemoirLogoMark, RetroSquareIconButton, RetroSectionHeader

android/app/src/main/kotlin/com/example/memoir/
├── MainActivity.kt                   # FlutterFragmentActivity with autofill exclusion inside Memoir
└── AutofillActivity.kt               # Translucent FlutterActivity backed by cached autofill_engine

packages/
└── flutter_autofill_service/         # Vendored & patched Android Autofill plugin
```

## Tech Stack

| Layer | Technology |
|---|---|
| Framework | Flutter (`material_ui` 1.13+) |
| Language | Dart ≥ 3.7.0 |
| Local DB | SQLite (`sqflite` v5 schema) |
| Encryption | AES-256-GCM & Argon2id (`cryptography` / `cryptography_flutter`), legacy RSA (`rsa_encrypt`) & AES-CBC (`encrypt`) fallback |
| Android Autofill | Vendored `flutter_autofill_service` (`AutofillService` + cached `FlutterEngine`) |
| Secure Storage | `encrypt_shared_preferences`, `shared_preferences`, `flutter_dotenv` |
| Biometrics | `local_auth` |
| App & Icon Discovery | `installed_apps` + `InstalledAppsCache`, `cached_network_image` |
| Storage Permissions | `permission_handler` (`MANAGE_EXTERNAL_STORAGE` on Android 11+), `file_picker`, `android_path_provider` |
| QR Code | `qr_flutter` (display), `qr_code_scanner` (scan) |
| Icons & Privacy | `font_awesome_flutter`, `secure_app_switcher` |

## Getting Started

### Prerequisites

- Flutter SDK ≥ 3.50.2 (Dart ≥ 3.7.0)
- JDK 25 / Android SDK (AGP `9.3.1`, Kotlin `2.4.20`, Gradle `9.5.0`, `minSdkVersion` `29`, `compileSdk` `37`)

### Setup

```bash
# Clone the repository
git clone https://github.com/NotTheAmmar/memoir.git
cd memoir

# Create .env from the template and generate a 32-character secret key
cp .env.example .env
# Example: replace the placeholder value with output from: openssl rand -hex 16

# Fetch dependencies (including local packages/flutter_autofill_service)
flutter pub get

# Run tests
flutter test

# Run on a connected Android device or emulator
flutter run

# Build minified release APK (outputs build/app/outputs/flutter-apk/app-release.apk)
flutter build apk --release
```

> **Note:** The `.env` file is git-ignored and must define `SHARED_PREFERENCES_ENCRYPTION_KEY` (see [.env.example](.env.example)).

## Security Model

1. **Key Derivation** — The master password and a random 16-byte `vaultSalt` are run through Argon2id (4 threads, 32 MB memory, 3 iterations) to produce a 256-bit AES key; master-password verification checks against a derived verifier hash rather than storing plaintext.
2. **Field Encryption** — `username`, `email`, `phone`, `password`, and `notes` are AES-256-GCM encrypted (`v2:` prefix with fresh 12-byte nonce and 16-byte MAC tag) and stored in SQLite (with automatic migration from `v3.0.0` AES-CBC rows). Metadata (`name`, `url`, `favicon_url`, `linked_sites`, `category`) stays indexed locally so search and autofill matching only decrypt relevant entries.
3. **Backup Encryption** — Default `v2` export creates a JSON dump encrypted with Argon2id (random 16-byte salt) + AES-256-GCM using your Master Password or a custom passphrase. Transitional legacy `v1` RSA-wrapped backups remain supported for import/export until `v4.0.0`.
4. **Restore Decryption** — Auto-detects `v2` passphrase backups or legacy `v1` RSA `.bin` files.
5. **In-App Autofill & Task-Switcher Protection** — `MainActivity` recursively marks Memoir's view tree as `IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS`, and `SecureAppSwitcher` blurs app previews in the recent-apps switcher.

## Version

**3.5.0** — by Ammar Rangwala
