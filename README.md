# Memoir

A personal password manager built with Flutter. Memoir stores your credentials locally on-device in an encrypted SQLite vault, protected by a master password and optional biometric lock.

## Features

- **Master Password Protection** — Vault access is gated behind a strong master password (enforces length, casing, digits, and special characters).
- **AES-256 Encryption** — All stored passwords are encrypted at rest using AES-CBC with a key derived from your master password via Argon2id.
- **Biometric Authentication** — Optional device-level lock (fingerprint / PIN / pattern) via the `local_auth` plugin.
- **Privacy Screen** — Automatic app-switcher blurring via `secure_app_switcher` so passwords never leak in the task manager.
- **Random Password Generator** — Built-in generator with configurable length, character sets (letters, uppercase, numbers, special chars), and real-time strength indicator.
- **Encrypted Backup & Restore** — Export your vault to an RSA-encrypted `.bin` file and import it on the same or another device. Public keys can be shared via QR code or clipboard.
- **Material 3 Theming** — Light, dark, and system-following themes with an amber accent color scheme and the RobotoMono font family.
- **Developer Mode** — Hidden option (7-tap easter egg) that exposes key export and advanced restore options.

## Architecture

```
lib/
├── main.dart               # Entry point, initialization pipeline
├── extensions.dart         # BuildContext convenience extensions
├── app/
│   ├── app.dart            # MaterialApp with routes and theme wiring
│   └── theme.dart          # Light & dark ThemeData definitions
├── classes/
│   ├── assets.dart         # Static asset path constants
│   ├── container.dart      # Password entry data model
│   ├── database.dart       # SQLite wrapper (CRUD for containers)
│   ├── encryptor.dart      # AES + RSA encryption/decryption logic
│   ├── local_authenticator.dart  # Biometric auth wrapper
│   ├── local_storage.dart  # SharedPreferences + encrypted storage
│   ├── password_generator.dart   # Random password generation + strength
│   ├── routes.dart         # Named route constants
│   ├── storage_keys.dart   # Preference key constants
│   └── user_preferences.dart     # Central user settings (theme, security, etc.)
├── screens/
│   ├── splash_screen.dart  # Splash → biometric check → route decision
│   ├── setup.dart          # First-run master password creation
│   ├── authentication.dart # Master password login
│   ├── error.dart          # Global error widget with restart
│   ├── qr_scanner.dart     # QR code scanner for public key import
│   ├── vault/
│   │   ├── vault.dart      # Main vault list page
│   │   └── widgets/        # ContainersBuilder, ContainersList, EmptyVault
│   └── settings/
│       ├── settings.dart   # Settings hub (appearance, security, backup, etc.)
│       ├── appearance.dart # Theme mode selector
│       ├── security.dart   # App lock, fingerprint toggle, public key QR
│       ├── password_generation.dart  # Generator defaults
│       ├── backup_restore.dart       # Export/import with override policies
│       ├── developer.dart  # Key export, prompt-private-key toggle
│       └── widgets/        # ExpansionListTile
└── sheets/
    ├── confirm_action.dart       # Generic yes/no bottom sheet
    ├── container.dart            # View container details (show/hide password)
    ├── edit_container.dart       # Edit name/password of existing entry
    ├── new_container.dart        # Add a new container
    ├── password_preferences.dart # Temporary overrides for random generation
    ├── private_key.dart          # Choose private key source for restore
    ├── public_key_scanner.dart   # QR / clipboard public key input
    └── widgets/
        ├── password_tools.dart   # Generate + preferences toolbar
        └── sheet.dart            # Base bottom sheet wrapper
```

## Tech Stack

| Layer | Technology |
|---|---|
| Framework | Flutter (Material 3) |
| Language | Dart ≥ 3.4.1 |
| Local DB | SQLite (`sqflite`) |
| Encryption | AES-CBC (`encrypt`), Argon2id (`cryptography`), RSA (`rsa_encrypt`) |
| Secure Storage | `encrypt_shared_preferences`, `shared_preferences` |
| Biometrics | `local_auth` |
| QR Code | `qr_flutter` (display), `qr_code_scanner` (scan) |
| Icons | `font_awesome_flutter` |
| Privacy | `secure_app_switcher` |

## Getting Started

### Prerequisites

- Flutter SDK ≥ 3.4.1
- Android SDK (currently Android-only, uses `android_path_provider`)

### Setup

```bash
# Clone the repository
git clone https://github.com/NotTheAmmar/memoir.git
cd memoir

# Create the required .env file with your shared preferences encryption key
echo 'SHARED_PREFERENCES_ENCRYPTION_KEY=your-32-char-key-here' > .env

# Fetch dependencies
flutter pub get

# Run on a connected device or emulator
flutter run
```

> **Note:** The `.env` file is git-ignored and must contain a `SHARED_PREFERENCES_ENCRYPTION_KEY` value used by `encrypt_shared_preferences`.

## Security Model

1. **Key Derivation** — The master password is run through Argon2id (4 threads, 32 MB memory, 3 iterations) to produce a 256-bit AES key.
2. **Password Storage** — Each password is AES-CBC encrypted with a unique random IV prepended to the ciphertext, then base64-encoded into SQLite.
3. **Backup Encryption** — Export creates a JSON dump of all containers, encrypts it with a random AES key, then wraps that key with the recipient's RSA public key. The result is a self-contained `.bin` file.
4. **Restore Decryption** — The `.bin` file is decrypted using the matching RSA private key (either from the current device or pasted from clipboard).

## Version

**2.1.0** — by Ammar Rangwala
