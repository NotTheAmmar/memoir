/// Contains Keys for storing various data in [SharedPreferences]
abstract final class StorageKey {
  /// Theme Mode Key
  static const String themeMode = "themeMode";

  /// Selected fixed accent color preset
  static const String accentColor = "accentColor";

  /// Selected subtle background pattern effect
  static const String backgroundEffect = "backgroundEffect";

  /// Whether the background texture effect gently animates
  static const String animateBackground = "animateBackground";

  /// Whether vault rows use compact vertical spacing
  static const String compactVault = "compactVault";

  /// Authentication Key
  static const String appLock = "appLock";

  /// Fingerprint only Authentication Key
  static const String fingerprintOnly = "fingerprintOnly";

  /// Legacy Master Password Key (v3.0.0 migration only)
  static const String masterPassword = "masterPassword";

  /// Random 16-byte Argon2id salt (base64)
  static const String vaultSalt = "vaultSalt";

  /// HMAC-SHA256 verifier hash of the derived vault key (base64)
  static const String masterPasswordHash = "masterPasswordHash";

  /// AES Key
  static const String aesKey = "AESKey";

  /// RSA Private Key
  static const String privateKey = "privateKey";

  /// RSA Public  Key
  static const String publicKey = "publicKey";

  /// Use Letters Key
  static const String useLetters = "useLetters";

  /// Include Uppercase Key
  static const String includeUppercase = "includeUppercase";

  /// Include Numbers Key
  static const String includeNumbers = "includeNumbers";

  /// Include Special Characters Key
  static const String includeSpecialChars = "includeSpecialChars";

  /// Password Length Range Key for `start`
  static const String passwordLenRangeStart = "passwordLenRangeStart";

  /// Password Length Range Key for `end`
  static const String passwordLenRangeEnd = "passwordLenRangeEnd";

  /// Password Length Key
  static const String passwordLen = "passwordLen";

  /// Override Choice Key
  static const String showOverrideChoice = "showOverrideChoice";

  /// Password Keep Key
  static const String keepNewPassword = "keepNewPassword";

  /// Is Developer Key
  static const String isDeveloper = "isDeveloper";

  /// Prompt for Private key
  static const String promptPrivateKey = "promptPrivateKey";

  /// Saved user category names (seeded with default presets on first launch)
  static const String customCategories = "customCategories";

  /// Whether default category presets have already been seeded into [customCategories]
  static const String categoriesSeeded = "categoriesSeeded";

  /// Normalized website domains / Android package names excluded from autofill prompts
  static const String autofillBlockedTargets = "autofillBlockedTargets";
}
