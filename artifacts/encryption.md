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

When the user sets their Master Password on `SetupPage`, `Encryptor.initializeKeys()` runs once:

1. **AES Vault Key (`_deriveKey`):**
   -Skipped if `UserPreferences.aesKey` is already non-empty.
   - Derives a 32-byte (256-bit) key from `UserPreferences.masterPassword` using **Argon2id**:
     - `parallelism`: `4`
     - `memory`: `32 * 1024` (32 MiB)
     - `iterations`: `3`
     - `hashLength`: `32`
     - `nonce`: `[]`
   - Stored as base64 in `UserPreferences.aesKey`.
2. **RSA Key Pair (`_generateKeyPair`):**
   - Skipped if `UserPreferences.privateKey` is already non-empty.
   - Generates a random RSA key pair via `rsa_encrypt` (`RsaKeyHelper.computeRSAKeyPair`).
   - Encodes both keys as PKCS#1 PEM, UTF-8 encodes them, and stores them as base64 in `UserPreferences.publicKey` and `UserPreferences.privateKey`.

### Encrypted Preferences (`LocalStorage`)
- Non-sensitive settings (`themeMode`, `appLock`, password generator options, etc.) use standard `SharedPreferences`.
- Sensitive values (`masterPassword`, `aesKey`, `publicKey`, `privateKey`) use `EncryptedSharedPreferences`.
- `LocalStorage.initialize()` reads `SHARED_PREFERENCES_ENCRYPTION_KEY` from `.env` and normalizes it to 16 characters (truncating if longer, right-padding with `_` if shorter) for `EncryptedSharedPreferences`'s `AESEncryptor`.

---

## 2. Vault Credential Encryption (`SQLite`)

### Encrypted vs. Plaintext Fields
- **Encrypted:** `username`, `email`, `phone`, `notes` (each when non-empty), and `password`.
- **Plaintext:** `id`, `name`, `url`, `favicon_url`, `linked_sites` (kept in plaintext so `SQLite.findMatchingContainers` can match domains/package names without decrypting unrelated rows).

### Per-Field AES-CBC Format (`Encryptor.encryptPassword` / `decryptPassword`)
- **Algorithm:** AES-256-CBC using `UserPreferences.aesKey`.
- **IV:** A fresh 16-byte `IV.fromSecureRandom(16)` is generated on every encryption call.
- **Stored format:** `base64(ivBytes + encryptedBytes)`.
- **Decryption:** Base64-decodes the string, splits the first 16 bytes as the IV and the remaining bytes as ciphertext, and decrypts with AES-CBC.

---

## 3. Backup & Restore (`.bin` Hybrid Encryption)

Memoir uses hybrid **AES-CBC + RSA** encryption for backups because RSA cannot directly encrypt arbitrarily large JSON payloads.

### Export / Backup (`BackupRestoreSettings._exportContainers` + `Encryptor.encryptFile`)
1. Reads and decrypts all containers via `SQLite.getContainers()`.
2. Encodes the list as JSON (`jsonEncode(containers)` -> array of `Container.toJson()` objects, excluding `id`).
3. Prompts the user for the recipient's **RSA public key** via QR scanner or clipboard (`PublicKeyScannerSheet`).
4. Inside `Encryptor.encryptFile(jsonData, publicKey)`:
   - Generates a random 32-byte AES key and a random 16-byte IV.
   - Encrypts `jsonData` with AES-256-CBC (`encrypted.base64`).
   - Encrypts the base64 AES key with the provided RSA public key (`rsa.encrypt`).
   - Wraps `{ "key": <rsaEncryptedAesKey>, "iv": <ivBase64>, "data": <aesEncryptedBase64> }` as JSON, UTF-8 encodes it, and base64-encodes the envelope.
5. Writes the result to `Documents/Memoir/Backup <YYYY-MM-DD>.bin` (requires storage permissions via `checkPermissions()`).

### Import / Restore (`BackupRestoreSettings._importContainers` + `Encryptor.decryptFile`)
1. Prompts the user to pick a `.bin` file (`FilePicker`).
2. If `UserPreferences.promptPrivateKey` is enabled, prompts for a custom RSA private key (`PrivateKeySheet`); otherwise uses `UserPreferences.privateKey`.
3. Inside `Encryptor.decryptFile(encryptedData, privateKey)`:
   - Base64-decodes and UTF-8-decodes the envelope JSON (`key`, `iv`, `data`).
   - RSA-decrypts `key` using the private key to recover the base64 AES key.
   - AES-CBC decrypts `data` using the recovered AES key and `iv` back into the container JSON array.
4. Iterates through each container entry:
   - **New name:** Inserts via `SQLite.addContainer(...)` (re-encrypting `username`, `password`, and `notes` with the current device's `UserPreferences.aesKey`). Missing optional fields (`username`, `url`, `notes`, `favicon_url`, `linked_sites`) default to empty for backward compatibility with older backups.
   - **Duplicate name:** Resolves according to user preferences (`showOverrideChoice` -> prompt via `ConfirmActionSheet`, or `keepNewPassword` -> `SQLite.overridePassword`).

---

## 4. Standalone Disaster Recovery (Without the App)

A `.bin` backup does **not** depend on `.env`, `EncryptedSharedPreferences`, or your Master Password. With only:
1. The `Backup YYYY-MM-DD.bin` file, and
2. Your exported **Private Key** (`base64(utf8(pemPKCS1))` from `UserPreferences.privateKey`),

all credentials can be recovered offline using a standalone script (Dart or Python):
1. Base64-decode the `.bin` file and parse the JSON envelope (`key`, `iv`, `data`).
2. Base64-decode your Private Key string to get the PKCS#1 RSA PEM (`-----BEGIN RSA PRIVATE KEY-----...`).
3. RSA-decrypt `key` with the private key to recover the base64-encoded 32-byte AES key.
4. AES-256-CBC decrypt `data` using that AES key and base64-decoded `iv` to obtain the full plaintext JSON array of containers (`name`, `username`, `password`, `url`, `notes`, `favicon_url`, `linked_sites`).
