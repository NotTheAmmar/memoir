# Memoir

A personal, offline-first password manager for **Android** built with Flutter. Memoir stores your credentials locally on-device in an AES-256 encrypted SQLite vault, protected by a master password and optional biometric lock, and integrates directly with Android's system Autofill Framework.

Latest APK downloads are available on [GitHub Releases](https://github.com/NotTheAmmar/memoir/releases).

## Features

- **Master Password & First-Run Onboarding** — Vault access is gated behind a strong master password (enforcing length, casing, digits, and special characters), followed by an onboarding step to choose your default random password settings.
- **AES-256 Encryption** — Stored credentials (`username`, `email`, `phone`, `password`, and `notes`) are AES-CBC encrypted at rest with a key derived from your master password via Argon2id.
- **Android System Autofill** — Works across Android browsers and native apps via a vendored, customized `flutter_autofill_service` plugin and a dedicated translucent `AutofillActivity`:
  - **Automatic Match & Fill** (`/autofill`) for primary URLs, linked apps/domains, and multi-step sign-in flows.
  - **Interactive Credential Picker** (`/autofill_select`) with search and one-tap *"Also link to this site/app"* support.
  - **Save & Update Prompt** (`/autofill_save`) when signing up or signing in with new credentials.
- **Multi-Identifier Containers** — Store independent `Username`, `Email`, `Phone`, `Password`, `URL / Website`, and `Notes` fields on every container, with automatic favicon loading from the primary URL.
- **Linked Apps & Additional Websites** — Link installed Android apps from a cached, lazily-rendered picker (displayed as pills with each app's real launcher icon and name) and optionally attach extra website domains for multi-domain or OAuth/SSO logins.
- **Biometric Authentication** — Optional device-level lock (fingerprint / PIN / pattern) via `local_auth`.
- **Privacy Screen** — Automatic app-switcher blurring via `secure_app_switcher`, plus autofill suppression on Memoir's own screens so passwords never leak into Android's autofill framework or task switcher.
- **Random Password Generator** — Configurable default length and character sets (lowercase, uppercase, numbers, special characters) with live strength feedback.
- **Encrypted Backup & Restore** — Export your vault to an RSA + AES-encrypted `.bin` file (`Documents/Memoir`) and import on the same or another device with configurable duplicate-handling policies.
- **Material 3 Theming** — Light, dark, and system-following themes with an amber accent color scheme and `RobotoMono` typography.
- **Developer Mode** — Hidden option (7-tap easter egg on the Settings title) for exporting RSA keypairs and toggling private-key prompts during restore.

## Architecture

```text
lib/
├── main.dart                         # App & cached autofill entrypoints, storage permission helper
├── extensions.dart                   # BuildContext convenience extensions
├── app/
│   ├── app.dart                      # Main MaterialApp with routes and reactive theme wiring
│   ├── autofill_coordinator_app.dart # Dedicated UI shell for /autofill, /autofill_select, /autofill_save
│   └── theme.dart                    # Light & dark ThemeData definitions
├── models/
│   ├── assets.dart                   # Static asset path constants
│   ├── container.dart                # Container data model (multi-identifier + linkedSites)
│   ├── routes.dart                   # Named route constants
│   └── storage_keys.dart             # Preference key constants
├── controllers/
│   ├── autofill_handler.dart         # Bridges flutter_autofill_service with SQLite & UserPreferences
│   ├── database.dart                 # SQLite v4 wrapper, AES field crypto, domain/package matching
│   ├── encryptor.dart                # Argon2id key derivation, AES-CBC, RSA + AES backup crypto
│   └── password_generator.dart       # Random password generation + strength scoring
├── services/
│   ├── installed_apps_cache.dart     # Two-phase in-memory app list & icon cache + package heuristics
│   ├── local_authenticator.dart      # Biometric/device-lock wrapper (local_auth)
│   ├── local_storage.dart            # SharedPreferences + EncryptedSharedPreferences (.env keyed)
│   └── user_preferences.dart         # Central settings & key storage
└── views/
    ├── screens/
    │   ├── splash_screen.dart        # Splash → setup / biometric / vault routing
    │   ├── setup.dart                # First-run master password creation
    │   ├── password_setup.dart       # First-run default random password preferences
    │   ├── authentication.dart       # Master password login
    │   ├── error.dart                # Global error widget with restart
    │   ├── qr_scanner.dart           # QR code scanner for public key import
    │   ├── vault/
    │   │   ├── vault.dart            # Main vault page
    │   │   └── widgets/              # ContainersBuilder, ContainersList, EmptyVault
    │   └── settings/
    │       ├── settings.dart         # Settings hub
    │       ├── autofill_settings.dart    # Enable Memoir as Android Autofill service
    │       ├── appearance.dart       # Theme mode selector
    │       ├── security.dart         # App lock, fingerprint toggle, public key QR
    │       ├── password_generation.dart  # Generator defaults
    │       ├── backup_restore.dart   # Export/import with duplicate policies
    │       ├── developer.dart        # RSA keypair export, prompt-private-key toggle
    │       └── widgets/              # ExpansionListTile
    ├── sheets/
    │   ├── app_picker.dart           # Cached, searchable installed-app picker sheet
    │   ├── confirm_action.dart       # Generic yes/no bottom sheet
    │   ├── container.dart            # Read-only container view with expandable Used On & Notes
    │   ├── edit_container.dart       # Edit container fields, linked apps, and extra websites
    │   ├── new_container.dart        # Create new container
    │   ├── password_preferences.dart # Temporary overrides for random password generation
    │   ├── pick_credential.dart      # Interactive autofill credential selector
    │   ├── private_key.dart          # Choose private key source for restore
    │   ├── public_key_scanner.dart   # QR / clipboard public key input
    │   ├── save_credential.dart      # Autofill save / update credential sheet
    │   └── widgets/                  # LinkedSitesEditor, PasswordTools, Sheet
    └── widgets/
        ├── app_icon_widget.dart      # AppIconWidget & AppPillLabel (real app icon + name pills)
        └── favicon_widget.dart       # Cached domain favicon with globe fallback

android/app/src/main/kotlin/com/example/memoir/
├── MainActivity.kt                   # FlutterFragmentActivity with autofill exclusion inside Memoir
└── AutofillActivity.kt               # Translucent FlutterActivity backed by cached autofill_engine

packages/
└── flutter_autofill_service/         # Vendored & patched Android Autofill plugin
```

## Tech Stack

| Layer | Technology |
|---|---|
| Framework | Flutter (Material 3) |
| Language | Dart ≥ 3.4.1 |
| Local DB | SQLite (`sqflite` v4 schema) |
| Encryption | AES-CBC (`encrypt`), Argon2id (`cryptography`), RSA (`rsa_encrypt`) |
| Android Autofill | Vendored `flutter_autofill_service` (`AutofillService` + cached `FlutterEngine`) |
| Secure Storage | `encrypt_shared_preferences`, `shared_preferences`, `flutter_dotenv` |
| Biometrics | `local_auth` |
| App & Icon Discovery | `installed_apps` + `InstalledAppsCache`, `cached_network_image` |
| Storage Permissions | `permission_handler` (`MANAGE_EXTERNAL_STORAGE` on Android 11+), `file_picker`, `android_path_provider` |
| QR Code | `qr_flutter` (display), `qr_code_scanner` (scan) |
| Icons & Privacy | `font_awesome_flutter`, `secure_app_switcher` |

## Getting Started

### Prerequisites

- Flutter SDK ≥ 3.4.1
- Java 21+ / Android SDK (AGP `9.1.1`, Gradle `9.5.0`, `minSdkVersion` `29`)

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

1. **Key Derivation** — The master password is run through Argon2id (4 threads, 32 MB memory, 3 iterations) to produce a 256-bit AES key.
2. **Field Encryption** — `username`, `email`, `phone`, `password`, and `notes` are AES-CBC encrypted with a unique random IV prepended to the ciphertext and stored base64-encoded in SQLite. Metadata (`name`, `url`, `favicon_url`, `linked_sites`) stays indexed locally so autofill domain/package matching only decrypts matching entries.
3. **Backup Encryption** — Export creates a JSON dump of all containers, encrypts it with a random 256-bit AES key, and wraps that key with the recipient's RSA public key into a `.bin` file.
4. **Restore Decryption** — The `.bin` file is decrypted using the matching RSA private key (from the current device or pasted from clipboard).
5. **In-App Autofill & Task-Switcher Protection** — `MainActivity` recursively marks Memoir's view tree as `IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS`, and `SecureAppSwitcher` blurs app previews in the recent-apps switcher.

## Version

**3.0.0** — by Ammar Rangwala
