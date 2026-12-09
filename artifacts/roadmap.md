# Memoir — Roadmap

## Completed

- Core password vault (Master Password, Argon2id + AES-CBC encryption, biometric unlock, password generator).
- RSA + AES-CBC `.bin` backup & restore.
- Android Autofill service integration (automatic fill, interactive picker, save/update credential prompt).
- Dedicated translucent `AutofillActivity` and `autofillEntryPoint` to eliminate black screens and ANRs.
- Vendored `flutter_autofill_service` with web username/email heuristics, `SaveInfo` fixes, and custom Memoir prompt/dropdown `RemoteViews` UI (`ic_memoir_lock`, `ic_memoir_pick`, two-line entry layout with username subtitle).
- Linked Apps & Websites ("Used On") tracking on containers: primary `URL / Website` stays first for web domains/favicons, Android apps are picked strictly from cached `AppPickerSheet` (with real app icons in pill chips), and additional website domains can be added optionally — integrated into vault search and autofill matching.
- Bidirectional subdomain & package-name matching (`SQLite.normalizeHost`, `SQLite.domainMatches`) and app-package heuristics (`InstalledAppsCache.looksLikePackageName`) with unit and widget tests.
- Release build & real-device polish: `android/app/proguard-rules.pro` (keeping `org.tinylog.*` and `DynamicLevelLoggingProvider` for R8), `MANAGE_EXTERNAL_STORAGE` handling for Android 11+ backups, `INTERNET` manifest permission for release favicons, and `MainActivity` autofill exclusion.

- Shipped `v3.0.0` release APK (legacy `v1.1.1`, `v2.0.0`, `v2.1.0`, and `v3.0.0` released).

## Current Target (`v3.5.0` — Locked In)

1. **Tooling & Package Upgrades:** Update Flutter/Dart dependencies (`pubspec.yaml`) and Android build tooling (AGP, Kotlin, Gradle, desugar_jdk_libs as compatible).
2. **Encryption Hardening (SQLite v5 + Storage):**
   - Replace `AES-CBC` with authenticated **AES-256-GCM** using existing `cryptography` / `cryptography_flutter` (and drop `encrypt` once migration is complete).
   - Use a real random 16-byte salt (`nonce`) in `Argon2id` key derivation (replacing `nonce: []`).
   - Stop persisting plaintext `masterPassword` in `EncryptedSharedPreferences`; verify Master Password via an Argon2id verifier hash instead, while keeping `aesKey` for biometric unlock.
   - Transparently re-encrypt existing v4 rows during the v5 SQLite migration.
3. **Categories & Auto-Categorization:**
   - Add `category` to `Container` (SQLite v5 column + backup JSON, defaulting to `'Uncategorized'` / `''` for older backups).
   - Support user-selectable/customizable categories plus optional offline keyword/domain auto-categorization suggestions during creation/import/autofill save.
4. **Transitional Backup & Restore (`.bin`):**
   - **New default (RSA-free):** Encrypt `.bin` backups with **Argon2id (random 16-byte salt) + AES-256-GCM** using a user-entered passphrase / Master Password (`format_version: 2`), eliminating QR/key copy-paste for personal backups.
   - **Legacy compatibility:** Continue supporting **legacy RSA + AES-CBC `.bin` import/export** during `v3.5.0` as a transitional bridge; drop RSA backup support in `v4.0.0`.
5. **Autofill UX & Bug Fixes:**
   - Keep `url` and `linked_sites` on containers for cross-platform desktop support later.
   - Allow generating a random password directly inside the Android autofill flow (`/autofill_select` / `PickCredentialSheet` and/or inline signup dataset) so users don't have to leave an app/browser to create a container first; let `SaveCredentialSheet` capture the full credential + URL/package on submit.
   - Fix false-positive save prompts on non-password inputs (e.g., Duolingo typing exercises triggering `SaveInfo` without a real password field).
   - Add a **"Never ask for this app/site"** autofill blocklist action on `SaveCredentialSheet` plus a management UI in `AutofillSettings` to view and revert excluded sites/apps.
6. **Complete UI / Design Overhaul:**
   - Redesign theme (`lib/app/theme.dart`), Vault screen, category filtering, Container detail/edit/new sheets, Autofill sheets, Authentication/Setup screens, and Settings pages with a cohesive modern visual language.

---

## Future Features (Planned for `v4.0.0+`)

### 1. MFA / TOTP Codes (RFC 6238)
- **Schema:** Add encrypted `totp_secret` column (`otpauth://totp/...` URI or Base32 secret) to `Container` and include in `.bin` backup `toJson()` / restore.
- **TOTP Generator:** Pure Dart HMAC-SHA1/SHA256/SHA512 implementation producing 6/8-digit codes with a 30-second countdown timer.
- **QR & Manual Entry:** Reuse `QRScannerPage` (`qr_code_scanner`) in `NewContainerSheet` / `EditContainerSheet` to scan 2FA QR codes, plus manual Base32 input.
- **Vault UI:** Display live TOTP code, countdown progress indicator, and one-tap copy in `ContainerSheet`.
- **Autofill Integration:** Extend `PwDataset` in `packages/flutter_autofill_service` with a `totp` field so `AutofillInputType.TOTP` fills live 2FA codes automatically (instead of `""`).
- **Ente Auth Import:** Optional importer for Ente Auth `otpauth://` export files.

### 2. Passkeys (Android 14+ Credential Manager)
- **Native Service:** Implement Android `CredentialProviderService` (`androidx.credentials`, `BIND_CREDENTIAL_PROVIDER_SERVICE` in `AndroidManifest.xml`), separate from `AutofillService`.
- **Vault Storage:** Store WebAuthn keypairs (ECDSA / Ed25519), `credentialId`, `rpId`, and `userHandle` encrypted in the vault.
- **Credential Flows:** Handle `CreatePublicKeyCredentialRequest` (registration) and `GetPublicKeyCredentialOption` (assertion signing) gated by biometric/master-password verification.

### 3. Desktop Support (Linux & Windows) & Offline LAN Sync
- **Scope:** Support **Linux** and **Windows** desktop clients with **no cloud or central server**.
- **LAN P2P Sync:** Local-network discovery (mDNS `_memoir._tcp`), one-time QR/fingerprint pairing, and encrypted delta sync (adding stable `uuid` + `updated_at` + tombstones when sync is built).
- **Architecture Decision:** Pure Dart + `cryptography_flutter` only (no Rust / `flutter_rust_bridge` FFI layer).

### 4. Drop Legacy RSA Backups (`v4.0.0`)
- Remove RSA keypair generation/prompts and legacy RSA `.bin` export/import once users have migrated via `v3.5.0`.

### 5. Build & Tooling Maintenance
- Migrate `:app` and local plugins to Built-in Kotlin once third-party plugins (`android_path_provider`, `cryptography_flutter`, `flutter_exit_app`, `qr_code_scanner`, `secure_app_switcher`) support it.
