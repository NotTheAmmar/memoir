# Container Schema

This document defines the `Container` credential model, its SQLite storage schema (`vault` / `containers`, version 4), encryption-at-rest rules, backup JSON format, and autofill domain-matching behavior.

Source of truth:
- Model: `lib/models/container.dart`
- Persistence & migrations: `lib/controllers/database.dart`
- Encryption: `lib/controllers/encryptor.dart`
- Backup/restore: `lib/views/screens/settings/backup_restore.dart`

---

## SQLite Table (`containers`, Schema v4)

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

### Encryption-at-Rest Details
- **Key derivation:** Master password -> Argon2id (`parallelism: 4`, `memory: 32 MiB`, `iterations: 3`, `hashLength: 32`) -> 256-bit AES key stored in `EncryptedSharedPreferences`.
- **Field encryption (`Encryptor.encryptPassword`):** AES-CBC with a fresh 16-byte secure-random IV per write. Stored as `base64(iv + ciphertext)`.
- **Plaintext index columns:** `url` and `linked_sites` are stored in plaintext so `SQLite.findMatchingContainers` can filter matching rows by domain/package name before decrypting only the matched credentials.

---

## Schema Migration History

- **v1:** `(id, name, password)`
- **v2 (`oldVersion < 2`):** Added `username`, `url`, `notes`, and `favicon_url` (`TEXT NOT NULL DEFAULT ''`).
- **v3 (`oldVersion < 3`):** Added `linked_sites` (`TEXT NOT NULL DEFAULT '[]'`).
- **v4 (`oldVersion < 4`):** Added `email` and `phone` (`TEXT NOT NULL DEFAULT ''`).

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

---

## Backup JSON Format (`toJson()`)

Exported backups serialize a JSON array of decrypted `Container` objects (excluding `id`), then wrap the JSON payload with AES-CBC + RSA public-key encryption in a `.bin` file:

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
  "linked_sites": ["figma.com", "com.spotify.music"]
}
```

Restore (`backup_restore.dart`) defaults missing optional fields (`username`, `email`, `phone`, `url`, `notes`, `favicon_url`, `linked_sites`) so older v1/v2/v3 backups import cleanly into v4.

---

## Domain & Linked-Site Matching Rules

1. **Normalization (`SQLite.normalizeHost`):** Trims whitespace, lowercases, strips `http://` / `https://`, strips path/query/fragment (`/...`, `?`, `#`), strips port (`:port`), and strips leading `www.`.
2. **Matching (`SQLite.domainMatches`):** Returns `true` if normalized strings are equal, or if one is a strict subdomain of the other (`b.endsWith('.$a') || a.endsWith('.$b')`).
3. **Autofill Priority (`SQLite.findMatchingContainers`):**
   - **Direct matches:** `url` matches any `webDomains` or `packageNames`.
   - **Linked matches:** Any entry in `linked_sites` matches (`PwDataset` labeled `<name> (Linked)`).
   - **Fallback:** Up to 10 containers (`LIMIT 10`) if no direct or linked match exists.
4. **Field Fill Mapping:** `Email` fields receive `email` (fallback `username`), `Phone` fields receive `phone` (fallback `username`), and `UserName` fields receive `username` (fallback `email`, then `phone`).
