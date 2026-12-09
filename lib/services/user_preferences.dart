import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/models/category.dart';
import 'package:memoir/services/local_storage.dart';
import 'package:memoir/models/storage_keys.dart';

/// Manages the user preferences
///
/// Call [initializeStorage] before accessing data
abstract final class UserPreferences extends ChangeNotifier {
  /// [Listener], notifies after an [ThemeMode] change
  static ChangeNotifier themeNotifier = ChangeNotifier();

  /// For Storing Data on Disk
  static final LocalStorage _storage = LocalStorage();

  /// Initializes storage object
  static Future<void> initializeStorage() => _storage.initialize();

  /// ThemeMode of Application
  ///
  /// Default: `ThemeMode.system`
  ///
  /// Notifies any [Listener]s after change
  static ThemeMode get themeMode {
    String value = _storage.getString(
      StorageKey.themeMode,
      defaultValue: ThemeMode.system.name,
    );

    switch (value) {
      case "light":
        return ThemeMode.light;
      case "dark":
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static set themeMode(ThemeMode value) {
    _storage.setString(StorageKey.themeMode, value.name);

    themeNotifier.notifyListeners();
  }

  /// Selected fixed accent color preset (never wallpaper-tinted)
  static MemoirAccent get accentColor {
    final String raw = _storage.getString(
      StorageKey.accentColor,
      defaultValue: MemoirAccent.tangerine.name,
    );
    return MemoirAccent.values.firstWhere(
      (a) => a.name == raw,
      orElse: () => MemoirAccent.tangerine,
    );
  }

  static set accentColor(MemoirAccent value) {
    _storage.setString(StorageKey.accentColor, value.name);
    themeNotifier.notifyListeners();
  }

  /// Selected minimal background texture effect
  static MemoirBackgroundEffect get backgroundEffect {
    final String raw = _storage.getString(
      StorageKey.backgroundEffect,
      defaultValue: MemoirBackgroundEffect.dots.name,
    );
    return MemoirBackgroundEffect.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => MemoirBackgroundEffect.dots,
    );
  }

  static set backgroundEffect(MemoirBackgroundEffect value) {
    _storage.setString(StorageKey.backgroundEffect, value.name);
    themeNotifier.notifyListeners();
  }

  /// Whether textured backgrounds use subtle ambient animation
  static bool get animateBackground {
    return _storage.getBool(StorageKey.animateBackground, defaultValue: true);
  }

  static set animateBackground(bool value) {
    _storage.setBool(StorageKey.animateBackground, value);
    themeNotifier.notifyListeners();
  }

  /// Whether vault entry cards use compact density
  static bool get compactVault {
    return _storage.getBool(StorageKey.compactVault);
  }

  static set compactVault(bool value) {
    _storage.setBool(StorageKey.compactVault, value);
    themeNotifier.notifyListeners();
  }

  /// Whether to require authentication at launch
  ///
  /// Sets [fingerprintOnly] to `false` when it is set to `false`
  ///
  /// Default: `false`
  static bool get appLock => _storage.getBool(StorageKey.appLock);
  static set appLock(bool value) {
    _storage.setBool(StorageKey.appLock, value);

    if (!appLock) {
      fingerprintOnly = false;
    }
  }

  /// Whether to use only fingerprint authentication
  ///
  /// It should not used without [appLock], thus it is set to `false` when [appLock] is set to `false`
  ///
  /// Default: `false`
  static bool get fingerprintOnly {
    return _storage.getBool(StorageKey.fingerprintOnly);
  }

  static set fingerprintOnly(bool value) {
    _storage.setBool(StorageKey.fingerprintOnly, value);
  }

  /// Legacy Master Password value from v3.0.0 (cleared after migration)
  static String get masterPassword {
    return _storage.getSecureValue(StorageKey.masterPassword);
  }

  static set masterPassword(String value) {
    _storage.setSecureValue(StorageKey.masterPassword, value);
  }

  /// Random 16-byte salt used for Argon2id vault key derivation (base64)
  ///
  /// Empty only for unmigrated v3.0.0 vaults.
  static String get vaultSalt {
    return _storage.getSecureValue(StorageKey.vaultSalt);
  }

  static set vaultSalt(String value) {
    _storage.setSecureValue(StorageKey.vaultSalt, value);
  }

  /// Verifier hash for validating the Master Password without storing it
  ///
  /// Stored in `base64`
  static String get masterPasswordHash {
    return _storage.getSecureValue(StorageKey.masterPasswordHash);
  }

  static set masterPasswordHash(String value) {
    _storage.setSecureValue(StorageKey.masterPasswordHash, value);
  }

  /// Whether a vault Master Password / key has been configured on this device
  static bool get isVaultConfigured => aesKey.isNotEmpty;

  /// AES Key
  ///
  /// Stored in `base64`
  ///
  /// Default: Empty
  static String get aesKey => _storage.getSecureValue(StorageKey.aesKey);
  static set aesKey(String value) {
    _storage.setSecureValue(StorageKey.aesKey, value);
  }

  /// RSA Public Key
  ///
  /// Stored in `base64`
  ///
  /// Default: Empty
  static String get publicKey => _storage.getSecureValue(StorageKey.publicKey);
  static set publicKey(String value) {
    _storage.setSecureValue(StorageKey.publicKey, value);
  }

  /// RSA Private Key
  ///
  /// Stored in `base64`
  ///
  /// Default: Empty
  static String get privateKey {
    return _storage.getSecureValue(StorageKey.privateKey);
  }

  static set privateKey(String value) {
    _storage.setSecureValue(StorageKey.privateKey, value);
  }

  /// Whether a random generated password contains Letters
  ///
  /// Default: `true`
  static bool get useLetters {
    return _storage.getBool(StorageKey.useLetters, defaultValue: true);
  }

  static set useLetters(bool value) {
    _storage.setBool(StorageKey.useLetters, value);
  }

  /// Whether a random generated password contains Uppercase Letters
  ///
  /// Default: `false`
  static bool get includeUppercase {
    return _storage.getBool(StorageKey.includeUppercase);
  }

  static set includeUppercase(bool value) {
    _storage.setBool(StorageKey.includeUppercase, value);
  }

  /// Whether a random generated password contains Numbers
  ///
  /// Default: `false`
  static bool get includeNumbers => _storage.getBool(StorageKey.includeNumbers);
  static set includeNumbers(bool value) {
    _storage.setBool(StorageKey.includeNumbers, value);
  }

  /// Whether a random generated password contains Special Characters
  ///
  /// Default: `false`
  static bool get includeSpecialChars {
    return _storage.getBool(StorageKey.includeSpecialChars);
  }

  static set includeSpecialChars(bool value) {
    _storage.setBool(StorageKey.includeSpecialChars, value);
  }

  /// Specifies the range in which the user can chose the password length for generating random password
  ///
  /// Default: `(Start: 1, End: 256)`
  static RangeValues get passwordLenRange {
    return RangeValues(
      _storage.getDouble(StorageKey.passwordLenRangeStart, defaultValue: 1),
      _storage.getDouble(StorageKey.passwordLenRangeEnd, defaultValue: 256),
    );
  }

  static set passwordLenRange(RangeValues values) {
    _storage.setDouble(StorageKey.passwordLenRangeStart, values.start);
    _storage.setDouble(StorageKey.passwordLenRangeEnd, values.end);
  }

  /// Length of a random generated password
  ///
  /// Default: `8`
  static double get passwordLen {
    return _storage.getDouble(StorageKey.passwordLen, defaultValue: 8);
  }

  static set passwordLen(double value) {
    _storage.setDouble(StorageKey.passwordLen, value);
  }

  /// Whether to give a override choice when importing a duplicate container
  ///
  /// Default: `true`
  static bool get showOverrideChoice {
    return _storage.getBool(StorageKey.showOverrideChoice, defaultValue: true);
  }

  static set showOverrideChoice(bool value) {
    _storage.setBool(StorageKey.showOverrideChoice, value);
  }

  /// Whether to keep the current container password or
  /// replace it with the new password when importing a duplicate container
  ///
  /// Used when [showOverrideChoice] is `false`
  ///
  /// Default: `false`
  static bool get keepNewPassword {
    return _storage.getBool(StorageKey.keepNewPassword);
  }

  static set keepNewPassword(bool value) {
    _storage.setBool(StorageKey.keepNewPassword, value);
  }

  /// If Developer, unlocks the developer settings in the [Settings] page
  ///
  /// Default: `false`
  static bool get isDeveloper => _storage.getBool(StorageKey.isDeveloper);

  static set isDeveloper(bool value) {
    _storage.setBool(StorageKey.isDeveloper, value);
  }

  /// Whether to ask for a different private key
  /// or use the device private key,
  /// when restoring containers from file
  ///
  /// Default: `false`
  static bool get promptPrivateKey =>
      _storage.getBool(StorageKey.promptPrivateKey);

  static set promptPrivateKey(bool value) {
    _storage.setBool(StorageKey.promptPrivateKey, value);
  }

  /// User-defined custom category names
  static List<String> get customCategories {
    return _storage.getStringList(StorageKey.customCategories);
  }

  static set customCategories(List<String> value) {
    _storage.setStringList(StorageKey.customCategories, value);
  }

  /// Built-in default category names hidden/deleted by the user
  static List<String> get hiddenBuiltInCategories {
    return _storage.getStringList(StorageKey.hiddenBuiltInCategories);
  }

  static set hiddenBuiltInCategories(List<String> value) {
    _storage.setStringList(StorageKey.hiddenBuiltInCategories, value);
  }

  /// Built-in categories currently active (not deleted by the user)
  static List<String> get activeBuiltInCategories {
    final Set<String> hidden =
        hiddenBuiltInCategories.map((c) => c.toLowerCase()).toSet();
    return ContainerCategories.builtIn
        .where((c) => !hidden.contains(c.toLowerCase()))
        .toList();
  }

  /// All currently active categories (active built-ins + custom categories)
  static List<String> get allActiveCategories {
    return ContainerCategories.availableCategories(
      builtInCategories: activeBuiltInCategories,
      customCategories: customCategories,
    );
  }

  /// Adds [rawCategory] to [customCategories] (or un-hides a deleted built-in)
  /// if non-empty and not already present (case-insensitive). Returns the normalized name.
  static String addCustomCategory(String rawCategory) {
    final String normalized = ContainerCategories.normalize(rawCategory);
    if (normalized.isEmpty) return '';

    final String lower = normalized.toLowerCase();
    final String? builtInMatch =
        ContainerCategories.builtIn
            .where((c) => c.toLowerCase() == lower)
            .firstOrNull;
    if (builtInMatch != null) {
      final List<String> hidden = List<String>.of(hiddenBuiltInCategories);
      final int before = hidden.length;
      hidden.removeWhere((c) => c.toLowerCase() == lower);
      if (hidden.length != before) {
        hiddenBuiltInCategories = hidden;
      }
      return builtInMatch;
    }

    final List<String> existing = List<String>.of(customCategories);
    for (final String entry in existing) {
      if (entry.toLowerCase() == lower) {
        return entry;
      }
    }
    existing.add(normalized);
    customCategories = existing;
    return normalized;
  }

  /// Removes [rawCategory] (case-insensitive) from [customCategories].
  ///
  /// Returns `true` if a custom category entry was removed.
  static bool removeCustomCategory(String rawCategory) {
    final String target =
        ContainerCategories.normalize(rawCategory).toLowerCase();
    if (target.isEmpty) return false;

    final List<String> existing = List<String>.of(customCategories);
    final int before = existing.length;
    existing.removeWhere((c) => c.toLowerCase() == target);
    if (existing.length == before) return false;

    customCategories = existing;
    return true;
  }

  /// Deletes either a custom category or a built-in default category.
  ///
  /// Built-in defaults are recorded in [hiddenBuiltInCategories] so they stay
  /// removed across restarts and auto-suggestions until restored.
  static bool removeCategory(String rawCategory) {
    final String normalized = ContainerCategories.normalize(rawCategory);
    if (normalized.isEmpty) return false;

    final String lower = normalized.toLowerCase();
    final String? builtInMatch =
        ContainerCategories.builtIn
            .where((c) => c.toLowerCase() == lower)
            .firstOrNull;
    if (builtInMatch != null) {
      final List<String> hidden = List<String>.of(hiddenBuiltInCategories);
      if (hidden.any((c) => c.toLowerCase() == lower)) return false;
      hidden.add(builtInMatch);
      hiddenBuiltInCategories = hidden;
      return true;
    }

    return removeCustomCategory(normalized);
  }

  /// Normalized website domains / Android package names excluded from autofill
  static List<String> get autofillBlockedTargets {
    return _storage.getStringList(StorageKey.autofillBlockedTargets);
  }

  static set autofillBlockedTargets(List<String> value) {
    _storage.setStringList(StorageKey.autofillBlockedTargets, value);
  }

  /// Normalizes a domain, URL, or Android package name for blocklist matching.
  static String normalizeAutofillTarget(String raw) {
    String value = raw.trim().toLowerCase();
    if (value.isEmpty) return '';

    value = value.replaceFirst(RegExp(r'^https?://'), '');
    value = value.split(RegExp(r'[/?#]')).first;
    if (!value.startsWith('[') && value.contains(':')) {
      value = value.split(':').first;
    }
    if (value.startsWith('www.')) {
      value = value.substring(4);
    }
    return value;
  }

  /// Adds [rawTarget] to [autofillBlockedTargets] if non-empty and not already present.
  static bool blockAutofillTarget(String rawTarget) {
    final String normalized = normalizeAutofillTarget(rawTarget);
    if (normalized.isEmpty) return false;

    final List<String> current = List<String>.of(autofillBlockedTargets);
    if (current.any((t) => normalizeAutofillTarget(t) == normalized)) {
      return false;
    }
    current.add(normalized);
    autofillBlockedTargets = current;
    return true;
  }

  /// Removes [rawTarget] from [autofillBlockedTargets].
  static bool unblockAutofillTarget(String rawTarget) {
    final String normalized = normalizeAutofillTarget(rawTarget);
    if (normalized.isEmpty) return false;

    final List<String> current = List<String>.of(autofillBlockedTargets);
    final int before = current.length;
    current.removeWhere((t) => normalizeAutofillTarget(t) == normalized);
    if (current.length == before) return false;

    autofillBlockedTargets = current;
    return true;
  }

  /// Returns `true` if [rawTarget] matches any entry in [autofillBlockedTargets].
  static bool isAutofillTargetBlocked(String rawTarget) {
    final String query = normalizeAutofillTarget(rawTarget);
    if (query.isEmpty) return false;

    for (final String entry in autofillBlockedTargets) {
      final String blocked = normalizeAutofillTarget(entry);
      if (blocked.isEmpty) continue;
      if (query == blocked ||
          query.endsWith('.$blocked') ||
          blocked.endsWith('.$query')) {
        return true;
      }
    }
    return false;
  }
}
