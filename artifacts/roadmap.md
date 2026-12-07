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

## Next

- Ship `v3.0.0` release APK and upload legacy (`v1.1.1`, `v2.0.0`, `v2.1.0`) + `v3.0.0` APKs to GitHub Releases.

---

## Future Features (Planned)

### 1. MFA / TOTP Codes (RFC 6238)
- **Schema (SQLite v5):** Add encrypted `totp_secret` column (`otpauth://totp/...` URI or Base32 secret) to `Container` and include in `.bin` backup `toJson()` / restore.
- **TOTP Generator:** Pure Dart HMAC-SHA1/SHA256/SHA512 implementation producing 6/8-digit codes with a 30-second countdown timer.
- **QR & Manual Entry:** Reuse `QRScannerPage` (`qr_code_scanner`) in `NewContainerSheet` / `EditContainerSheet` to scan 2FA QR codes, plus manual Base32 input.
- **Vault UI:** Display live TOTP code, countdown progress indicator, and one-tap copy in `ContainerSheet`.
- **Autofill Integration:** Extend `PwDataset` in `packages/flutter_autofill_service` with a `totp` field so `AutofillInputType.TOTP` fills live 2FA codes automatically (instead of `""`).
- **Ente Auth Import:** Optional importer for Ente Auth `otpauth://` export files.

### 2. Passkeys (Android 14+ Credential Manager)
- **Native Service:** Implement Android `CredentialProviderService` (`androidx.credentials`, `BIND_CREDENTIAL_PROVIDER_SERVICE` in `AndroidManifest.xml`), separate from `AutofillService`.
- **Vault Storage:** Store WebAuthn keypairs (ECDSA / Ed25519), `credentialId`, `rpId`, and `userHandle` encrypted in the vault.
- **Credential Flows:** Handle `CreatePublicKeyCredentialRequest` (registration) and `GetPublicKeyCredentialOption` (assertion signing) gated by biometric/master-password verification.

### 3. Linux Desktop Compatibility & Sync
- Companion Linux client / browser-extension integration sharing `.bin` backup or encrypted sync so desktop credentials don't require manual copy/paste from Android.

### 4. Build & Tooling Maintenance
- Upgrade AGP to >= 9.3.1, Kotlin to >= 2.4.20, and migrate to Built-in Kotlin once all plugins support it.
