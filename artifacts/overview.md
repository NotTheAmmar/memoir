# Memoir — Project Overview

Memoir is a personal, offline-first password manager for **Android** built with Flutter (Dart >= 3.4.1). It stores credentials locally in an AES-encrypted SQLite database protected by a master password and optional device biometrics, and integrates with Android's system Autofill Framework.

## Current State (`v3.0.0` shipped; active dev branch `3.5.0`)

- **Core Vault:** Master-password setup + first-time random password defaults onboarding (`PasswordSetupPage`), biometric/device-lock authentication (`local_auth`), CRUD for password containers, password strength/random generator, RSA + AES encrypted `.bin` backup & restore, and task-switcher privacy blur (`secure_app_switcher`).
- **Android Autofill:** Integrated via a vendored and patched local copy of `flutter_autofill_service` (`packages/flutter_autofill_service`). Supports:
  - Headless automatic matching (`/autofill`) via a dedicated translucent `AutofillActivity`
  - Manual credential picking (`/autofill_select`) via `PickCredentialSheet`
  - Direct credential saving/updating (`/autofill_save`) via `SaveCredentialSheet`
  - Web form detection (`type="email"`, `autocomplete="username"`, `id`/`name`/`placeholder` heuristics) and bidirectional subdomain matching
- **Linked Apps & Sites ("Used On"):** Containers keep their primary `URL / Website` first (also used to pull site favicons), can link installed Android apps via a cached `AppPickerSheet` (rendered as pills with each app's real launcher icon and name), and can optionally add extra website domains (for multi-domain logins or OAuth/SSO). All linked entries are searchable in the vault and used automatically during autofill.
- **Verification:** Unit & widget tests (`test/domain_matching_test.dart`, `test/linked_sites_editor_test.dart`), static analysis (`flutter analyze`), and release APK build (`flutter build apk --release`) pass.
