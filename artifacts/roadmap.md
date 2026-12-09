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

### `v3.5.0` (Completed on branch `3.5.0`)

1. **Tooling & Package Upgrades:** Upgraded to Flutter `3.50.2` / Dart `3.14.2`, `material_ui`, updated `pubspec.yaml` dependencies, AGP `9.3.1`, Kotlin `2.4.20`, and `compileSdk = 37`.
2. **Encryption Hardening (SQLite v5 + Storage):**
   - Upgraded per-field encryption to authenticated **AES-256-GCM** (`v2:` payload prefix) via `cryptography` while keeping a read-only `AES-CBC` decoder and migrating legacy `v3.0.0` rows lazily/on upgrade.
   - Added a random 16-byte `vaultSalt` in `Argon2id` key derivation (`StorageKey.vaultSalt`) and stopped persisting plaintext `masterPassword` in storage (replaced with `StorageKey.masterPasswordHash` verifier).
3. **Categories & Auto-Categorization:**
   - Added `category` column in SQLite v5 + backup JSON (defaulting empty for older backups).
   - Built curated categories (`Apps`, `Websites`, `Email`, `Social`, `Finance`, `Work`, `Gaming`, `Shopping`, `Dev`, `Other`) + custom user categories, offline keyword/domain auto-suggestions (`ContainerCategories`), and interactive category filter chips in Vault search.
4. **Transitional Backup & Restore (`.bin`):**
   - Added **passphrase-based v2 `.bin` backups** (`Argon2id` + `AES-256-GCM` keyed from Master Password or custom passphrase) as the default export format.
   - Preserved **legacy RSA v1 `.bin` export & restore** (auto-detected on import, marked deprecated for removal in `v4.0.0`).
5. **Autofill "Generate Password", Save Bug Fix & Blocklist:**
   - Fixed non-password inputs triggering `SaveInfo` / `SaveCredentialSheet` (ensuring a non-empty captured password is required).
   - Added `"Never ask for <site/app>"` blocklist action on `SaveCredentialSheet` plus an **Excluded Sites & Apps** management UI in `AutofillSettings` (and native enforcement in `AutofillPreferenceStore`).
   - Added inline **"Generate & Fill Password"** directly inside `PickCredentialSheet` (filling only password datasets cleanly so existing usernames remain untouched).
6. **Complete UI / Design Overhaul:**
   - Implemented Memoir's **Modern-Minimal Retro** design system (`MemoirTokens`, fixed Warm Paper light & Matte Charcoal dark palettes without wallpaper tinting, `RobotoMono` metadata, `RetroBackdrop`, `MemoirLogoMark`, `RetroSquareIconButton`, `RetroSectionHeader`).
   - Replaced `assets/images/memoir.png` with the unified rotary-dial logo and regenerated Android launcher icons.
   - Built full Appearance customization in `AppearanceSettings` (Theme Mode, 6 retro Accent Color presets, 4 subtle Background Textures, Compact Vault density, and live preview).
   - Upgraded `NewContainerSheet` / `EditContainerSheet` to full-screen pages while retaining bottom sheets for quick views and autofill overlays.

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
