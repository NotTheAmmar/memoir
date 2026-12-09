# Encryption & Backup/Restore

This document describes how Memoir derives keys, encrypts stored credentials and preferences, and handles encrypted backup/restore.

Source of truth:
- Key derivation, AES, and RSA helpers: `lib/controllers/encryptor.dart`
- Encrypted preferences: `lib/services/local_storage.dart`, `lib/services/user_preferences.dart`
- Database field encryption: `lib/controllers/database.dart`
- Backup & restore UI/flow: `lib/views/screens/settings/backup_restore.dart`
- Initial key setup: `lib/views/screens/setup.dart`

---

## 1. Key Initialization & Storage

When the user sets their Master Password on `SetupPage`, `Encryptor.initializeKeys(masterPassword)` runs once:

1. **Random Vault Salt & AES Vault Key:**
   - Skipped if `UserPreferences.aesKey` is already non-empty.
   - Generates a random 16-byte `vaultSalt` stored as base64 in `UserPreferences.vaultSalt`.
   - Derives a 32-byte (256-bit) key from the trimmed Master Password and `vaultSalt` using **Argon2id**:
     - `parallelism`: `4`
     - `memory`: `32 * 1024` (32 MiB)
     - `iterations`: `3`
     - `hashLength`: `32`
     - `nonce`: `vaultSalt` (16 random bytes)
   - Stored as base64 in `UserPreferences.aesKey`.
2. **Master Password Verifier (`masterPasswordHash`):**
   - Plaintext `masterPassword` is **never** stored.
   - Computes an HMAC-SHA256 verifier tag over a fixed domain-separation context using the derived key and stores it as base64 in `UserPreferences.masterPasswordHash`.
   - `AuthenticationPage` validates user input via `Encryptor.verifyMasterPassword(...)` (re-deriving the key with `vaultSalt` and comparing verifier tags in constant time).
3. **RSA Key Pair (`_generateKeyPair`):**
   - Skipped if `UserPreferences.privateKey` is already non-empty.
   - Generates a random RSA key pair via `rsa_encrypt` (`RsaKeyHelper.computeRSAKeyPair`).
   - Encodes both keys as PKCS#1 PEM, UTF-8 encodes them, and stores them as base64 in `UserPreferences.publicKey` and `UserPreferences.privateKey` (retained during `v3.5.0` for legacy backup compatibility; scheduled for removal in `v4.0.0`).
4. **Legacy `v3.0.0` Upgrade (`SQLite.migrateLegacyEncryptionIfNeeded`):**
   - On startup (`main` and `autofillEntryPoint`), any unmigrated `v3.0.0` vault (`masterPasswordHash` empty or legacy `masterPassword` still present) generates a new 16-byte `vaultSalt`, derives a fresh key, re-encrypts all SQLite rows from legacy `AES-CBC` to `v2:` `AES-256-GCM` inside a single SQLite transaction, stores the verifier hash, and clears plaintext `masterPassword`.

### Encrypted Preferences (`LocalStorage`)
- Non-sensitive settings (`themeMode`, `appLock`, password generator options, etc.) use standard `SharedPreferences`.
- Sensitive values (`aesKey`, `vaultSalt`, `masterPasswordHash`, `publicKey`, `privateKey`) use `EncryptedSharedPreferences`.
- `LocalStorage.initialize()` reads `SHARED_PREFERENCES_ENCRYPTION_KEY` from `.env` and normalizes it to 16 characters (truncating if longer, right-padding with `_` if shorter) for `EncryptedSharedPreferences`'s `AESEncryptor`.

---

## 2. Vault Credential Encryption (`SQLite`)

### Encrypted vs. Plaintext Fields
- **Encrypted:** `username`, `email`, `phone`, `notes` (each when non-empty), and `password`.
- **Plaintext:** `id`, `name`, `url`, `favicon_url`, `linked_sites`, `category` (kept in plaintext so `SQLite.findMatchingContainers` and vault category filters operate without decrypting unrelated rows).

### Per-Field AES-256-GCM Format (`Encryptor.encryptPassword` / `decryptPassword`)
- **Algorithm:** Authenticated **AES-256-GCM** (`cryptography` / `cryptography_flutter`) using `UserPreferences.aesKey`.
- **Nonce & Tag:** A fresh 12-byte random nonce and 16-byte MAC tag are generated on every write.
- **Stored format:** `'v2:' + base64(nonce[12] + ciphertext + mac[16])`.
- **Decryption:** `v2:` values are authenticated and decrypted via `AesGcm.with256bits()`; any tampering throws `SecretBoxAuthenticationError`. Unprefixed legacy `v3.0.0` values fall back to `AES-256-CBC` (`base64(iv[16] + ciphertext)`) until migrated.

---

## 3. Backup & Restore (Transitional v2 Passphrase + Legacy v1 RSA)

During `v3.5.0`, Memoir defaults to **RSA-free passphrase backups (v2)** while retaining **legacy RSA backups (v1)** for smooth migration (RSA support is scheduled for removal in `v4.0.0`).

### Format v2 — Passphrase Backup (Default)
1. **Export (`BackupRestoreSettings._onBackupTapped` + `Encryptor.encryptBackupWithPassphrase`):**
   - Prompts via `BackupPassphraseSheet` for either the verified **Master Password** or a **custom passphrase**.
   - Generates a random 16-byte `salt`, derives a 256-bit key with **Argon2id** (`parallelism: 4`, `memory: 32 MiB`, `iterations: 3`, `hashLength: 32`), and encrypts the container JSON with **AES-256-GCM** (12-byte random `nonce`, 16-byte MAC tag appended to ciphertext).
   - Wraps `{ "v": 2, "kdf": "argon2id", "salt": <b64>, "nonce": <b64>, "cipher": "aes-256-gcm", "data": <b64(ct+mac)> }` as UTF-8 JSON and base64-encodes the envelope into `Documents/Memoir/Backup <YYYY-MM-DD>.bin`.

### Format v1 — Legacy RSA Hybrid Backup (Deprecated)
- Still available via **"Legacy RSA Backup (Deprecated)"** in `BackupRestoreSettings`.
- Generates a random 32-byte AES key + 16-byte IV, encrypts JSON with AES-256-CBC, encrypts the base64 AES key with the recipient RSA public key (`PublicKeyScannerSheet`), and wraps `{ "key", "iv", "data" }` base64-encoded.

### Import / Restore (`BackupRestoreSettings._onRestoreTapped`)
1. Prompts the user to pick a `.bin` file (`FilePicker.pickFile`).
2. `Encryptor.detectBackupFormat` inspects the decoded envelope (`v: 2` -> `passphraseV2`, `{key, iv, data}` -> `legacyRsaV1`) and prompts for either the passphrase (`BackupPassphraseSheet`) or RSA private key (`PrivateKeySheet` / device key).
3. Iterates through each container entry:
   - **New name:** Inserts via `SQLite.addContainer(...)` (re-encrypting `username`, `email`, `phone`, `password`, and `notes` with the current device's `UserPreferences.aesKey`). Missing optional fields default to empty, and legacy v1–v4 entries without a `category` key are auto-categorized via `ContainerCategories.suggest`.
   - **Duplicate name:** Resolves according to user preferences (`showOverrideChoice` -> prompt via `ConfirmActionSheet`, or `keepNewPassword` -> `SQLite.overridePassword`).

---

## 4. Standalone Disaster Recovery (Without the App)

A `.bin` backup does **not** depend on `.env`, `EncryptedSharedPreferences`, or device hardware:
- **For v2 Passphrase Backups:** With the `Backup YYYY-MM-DD.bin` file and your passphrase/Master Password, base64-decode the JSON envelope, derive the 32-byte key via Argon2id (`p=4, m=32768 KiB, t=3`, `salt`), and AES-256-GCM decrypt `data` (last 16 bytes = MAC tag) using `nonce`.
- **For Legacy v1 RSA Backups:** With the `.bin` file and exported RSA Private Key (`base64(utf8(pemPKCS1))`), base64-decode the envelope, RSA-decrypt `key`, and AES-256-CBC decrypt `data` using `iv`.
