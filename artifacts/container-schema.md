# Container Schema

This document defines the `Container` credential model, its SQLite storage schema (`vault` / `containers`, version 5), encryption-at-rest rules, backup JSON format, and autofill domain-matching behavior.

Source of truth:
- Model: `lib/models/container.dart`
- Persistence & migrations: `lib/controllers/database.dart`
- Encryption: `lib/controllers/encryptor.dart`
- Backup/restore: `lib/views/screens/settings/backup_restore.dart`

---

## SQLite Table (`containers`, Schema v5)

| Column | SQLite Type | Constraints / Default | Storage Format | Purpose |
|---|---|---|---|---|
| `id` | `INTEGER` | `PRIMARY KEY AUTOINCREMENT` | Plaintext | Unique row identifier |
| `name` | `TEXT` | `NOT NULL UNIQUE` | Plaintext | Display label (e.g. `"Google"`, `"GitHub"`) |
| `username` | `TEXT` | `NOT NULL DEFAULT ''` | **Encrypted** (when non-empty) | Account username / handle |
| `email` | `TEXT` | `NOT NULL DEFAULT ''` | **Encrypted** (when non-empty) | Account email address |
| `phone` | `TEXT` | `NOT NULL DEFAULT ''` | **Encrypted** (when non-empty) | Account phone number |
| `password` | `TEXT` | `NOT NULL` | **Encrypted** | Account password |
| `url` | `TEXT` | `NOT NULL DEFAULT ''` | Plaintext | Primary website domain or Android package name |
| `notes` | `TEXT` | `NOT NULL DEFAULT ''` | **Encrypted** (when non-empty) | Free-form notes (recovery codes, etc.) |
| `favicon_url` | `TEXT` | `NOT NULL DEFAULT ''` | Plaintext | Favicon URL derived from `url` |
| `linked_sites` | `TEXT` | `NOT NULL DEFAULT '[]'` | Plaintext JSON array | Websites/package names where this account is used to sign in |
| `category` | `TEXT` | `NOT NULL DEFAULT ''` | Plaintext | Category label or JSON array (`''` = uncategorized; e.g. `"Dev"` or `["Dev","Apps"]`) |

### Encryption-at-Rest Details
- **Key derivation:** Master password -> Argon2id (`parallelism: 4`, `memory: 32 MiB`, `iterations: 3`, `hashLength: 32`, random 16-byte `vaultSalt`) -> 256-bit AES key stored in `EncryptedSharedPreferences`.
- **Field encryption (`Encryptor.encryptPassword`):** Authenticated AES-256-GCM with a fresh 12-byte random nonce and 16-byte MAC tag per write (`'v2:' + base64(nonce + ciphertext + mac)`), with read fallback for legacy `AES-CBC` rows.
- **Plaintext index columns:** `url`, `linked_sites`, and `category` are stored in plaintext so `SQLite.findMatchingContainers` and vault category filters operate without decrypting unrelated rows.

---

## Schema Migration History

- **v1:** `(id, name, password)`
- **v2 (`oldVersion < 2`):** Added `username`, `url`, `notes`, and `favicon_url` (`TEXT NOT NULL DEFAULT ''`).
- **v3 (`oldVersion < 3`):** Added `linked_sites` (`TEXT NOT NULL DEFAULT '[]'`).
- **v4 (`oldVersion < 4`):** Added `email` and `phone` (`TEXT NOT NULL DEFAULT ''`).
- **v5 (`oldVersion < 5`):** Added `category` (`TEXT NOT NULL DEFAULT ''`).

---

## Dart Model (`Container`)

`lib/models/container.dart` exposes:
- `int id`
- `String name`
- `String username` (default `''`)
- `String email` (default `''`)
- `String phone` (default `''`)
- `String password`
- `String url` (default `''`)
- `String notes` (default `''`)
- `String faviconUrl` (default `''`)
- `List<String> linkedSites` (unmodifiable, default `const []`)
- `List<String> categories` (unmodifiable, default `const []`, encoded into SQLite `category` column via `ContainerCategories.encode` / `decode`)
- `String category` (convenience getter returning `categories.first` or `''`)

---

## Backup JSON Format (`toJson()`)

Exported backups serialize a JSON array of decrypted `Container` objects (excluding `id`), then wrap the JSON payload with encryption in a `.bin` file:

```json
{
  "name": "Google",
  "username": "ammar_dev",
  "email": "user@gmail.com",
  "phone": "+15551234567",
  "password": "secret",
  "url": "google.com",
  "notes": "",
  "favicon_url": "https://www.google.com/s2/favicons?domain=google.com&sz=64",
  "linked_sites": ["figma.com", "com.spotify.music"],
  "categories": ["Email", "Websites"],
  "category": "Email"
}
```

Restore (`backup_restore.dart`) defaults missing optional fields (`username`, `email`, `phone`, `url`, `notes`, `favicon_url`, `linked_sites`) and auto-suggests `categories` via `ContainerCategories.suggestList` when importing older v1–v4 backups that lack `categories`/`category` keys.

---

## Domain & Linked-Site Matching Rules

1. **Normalization (`SQLite.normalizeHost`):** Trims whitespace, lowercases, strips `http://` / `https://`, strips path/query/fragment (`/...`, `?`, `#`), strips port (`:port`), and strips leading `www.`.
2. **Matching (`SQLite.domainMatches`):** Returns `true` if normalized strings are equal, or if one is a strict subdomain of the other (`b.endsWith('.$a') || a.endsWith('.$b')`).
3. **Autofill Priority (`SQLite.findMatchingContainers`):**
   - **Direct matches:** `url` matches any `webDomains` or `packageNames`.
   - **Linked matches:** Any entry in `linked_sites` matches (`PwDataset` labeled `<name> (Linked)`).
   - **No-match behavior:** If neither direct nor linked matches exist, returns no credential datasets so Android displays only **"Choose another credential"** (opening `PickCredentialSheet`).
4. **Field Fill Mapping:** `Email` fields receive `email` (fallback `username`), `Phone` fields receive `phone` (fallback `username`), and `UserName` fields receive `username` (fallback `email`, then `phone`).
