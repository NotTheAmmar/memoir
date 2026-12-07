import 'package:flutter/foundation.dart';
import 'package:installed_apps/app_info.dart';
import 'package:installed_apps/installed_apps.dart';

/// In-memory cache for user-installed Android apps used by [AppPickerSheet],
/// [AppIconWidget], and linked-app pills.
///
/// Querying Android's `PackageManager` with app icons is slow and allocates
/// significant memory on devices with many apps. This cache:
/// 1. Loads package names/labels without icons first (~50 ms) so the picker is
///    usable immediately.
/// 2. Fetches icons once in the background and caches the sorted list in memory
///    for the lifetime of the app session (with explicit refresh support).
/// 3. Resolves individual package icons/names on demand when displaying linked
///    app pills before the full picker has been opened.
abstract final class InstalledAppsCache {
  static List<AppInfo>? _cachedApps;
  static bool _hasIcons = false;
  static Future<List<AppInfo>>? _inFlightNoIcons;
  static Future<List<AppInfo>>? _inFlightWithIcons;
  static final Map<String, AppInfo?> _perPackageCache = {};
  static final Map<String, Future<AppInfo?>> _inFlightPackage = {};

  static const Set<String> _reverseDnsRoots = {
    'com',
    'org',
    'net',
    'edu',
    'gov',
    'mil',
  };

  static const Set<String> _countryOrShortPrefixes = {
    'in',
    'io',
    'app',
    'dev',
    'me',
    'tv',
    'co',
    'de',
    'uk',
    'jp',
    'fr',
    'br',
    'au',
    'ca',
    'us',
    'ru',
    'it',
    'es',
    'nl',
    'ch',
    'pl',
    'se',
    'no',
    'fi',
  };

  static const Set<String> _countrySecondLevelSuffixes = {
    'au',
    'uk',
    'br',
    'cn',
    'mx',
    'tr',
    'pk',
    'sg',
    'my',
    'nz',
    'za',
    'ar',
    'hk',
    'tw',
  };

  static const Set<String> _webTlds = {
    'com',
    'org',
    'net',
    'edu',
    'gov',
    'mil',
    'io',
    'co',
    'in',
    'uk',
    'de',
    'fr',
    'jp',
    'au',
    'ca',
    'us',
    'ru',
    'br',
    'it',
    'es',
    'nl',
    'ch',
    'pl',
    'me',
    'ai',
    'dev',
    'info',
    'biz',
    'xyz',
    'site',
    'online',
    'store',
    'tech',
    'cloud',
  };

  static final RegExp _packageSegmentPattern = RegExp(r'^[a-z0-9_]+$');

  /// Returns the currently cached app list, or `null` if not yet loaded.
  static List<AppInfo>? get cachedApps => _cachedApps;

  /// Whether [cachedApps] already includes decoded launcher icons.
  static bool get hasIcons => _hasIcons;

  /// Returns `true` if [entry] matches an already-cached installed app or
  /// follows Android reverse-DNS package naming (e.g. `com.reddit.frontpage`
  /// or `in.amazon.mShop.android.shopping`) rather than a website domain.
  static bool looksLikePackageName(String entry) {
    final String value = entry.trim().toLowerCase();
    if (value.isEmpty ||
        value.contains('/') ||
        value.contains(':') ||
        value.contains(' ')) {
      return false;
    }
    if (findCachedApp(value) != null) return true;

    final List<String> parts = value.split('.');
    if (parts.length < 2) return false;
    if (!parts.every((p) => _packageSegmentPattern.hasMatch(p))) return false;

    final String first = parts.first;
    final String last = parts.last;

    if (_reverseDnsRoots.contains(first)) {
      if (parts.length == 2) {
        return !_countrySecondLevelSuffixes.contains(last);
      }
      return true;
    }

    if (_countryOrShortPrefixes.contains(first) && parts.length >= 3) {
      return !_webTlds.contains(last);
    }

    return false;
  }

  /// Synchronously looks up [packageName] in memory (case-insensitive).
  static AppInfo? findCachedApp(String packageName) {
    final String key = packageName.trim().toLowerCase();
    if (key.isEmpty) return null;

    if (_perPackageCache.containsKey(key)) {
      return _perPackageCache[key];
    }

    final List<AppInfo>? apps = _cachedApps;
    if (apps == null) return null;
    for (final AppInfo app in apps) {
      if (app.packageName.toLowerCase() == key) {
        return app;
      }
    }
    return null;
  }

  /// Resolves [AppInfo] (including launcher icon) for [packageName], using
  /// in-memory caches first and falling back to a single-package query.
  static Future<AppInfo?> resolveApp(String packageName) async {
    final String trimmed = packageName.trim();
    if (trimmed.isEmpty) return null;
    final String key = trimmed.toLowerCase();

    final AppInfo? cached = findCachedApp(trimmed);
    if (cached != null && cached.icon != null && cached.icon!.isNotEmpty) {
      return cached;
    }
    if (_perPackageCache.containsKey(key)) {
      return _perPackageCache[key];
    }

    return _inFlightPackage[key] ??= _resolveSingleApp(trimmed, key).whenComplete(
      () => _inFlightPackage.remove(key),
    );
  }

  static Future<AppInfo?> _resolveSingleApp(String raw, String key) async {
    try {
      final AppInfo? direct = await InstalledApps.getAppInfo(raw, null);
      if (direct != null) {
        _perPackageCache[key] = direct;
        return direct;
      }
    } catch (_) {
      // Fall through to full-list lookup if single lookup is unavailable.
    }

    // Handle previously lowercased package names (e.g. in.amazon.mshop...)
    if (raw == key && looksLikePackageName(raw)) {
      try {
        final List<AppInfo> all = await getAppsWithIcons();
        for (final AppInfo app in all) {
          if (app.packageName.toLowerCase() == key) {
            _perPackageCache[key] = app;
            return app;
          }
        }
      } catch (_) {
        // Ignore platform channel errors when app is unavailable.
      }
    }

    _perPackageCache[key] = null;
    return null;
  }

  /// Fetches the app list without icons for fast initial display.
  ///
  /// When [forceRefresh] is `false` and a cached list already exists, returns
  /// the cached list immediately without hitting platform channels.
  static Future<List<AppInfo>> getAppsFast({bool forceRefresh = false}) {
    if (!forceRefresh && _cachedApps != null) {
      return Future.value(_cachedApps!);
    }
    if (forceRefresh) {
      _inFlightNoIcons = null;
      _inFlightWithIcons = null;
      _perPackageCache.clear();
    }

    return _inFlightNoIcons ??= _fetchApps(withIcon: false).whenComplete(() {
      _inFlightNoIcons = null;
    });
  }

  /// Fetches the full app list including icons and updates the cache.
  ///
  /// Deduplicates concurrent icon fetches and retains the previously cached
  /// icon-less list if loading icons fails on a device.
  static Future<List<AppInfo>> getAppsWithIcons({bool forceRefresh = false}) {
    if (!forceRefresh && _cachedApps != null && _hasIcons) {
      return Future.value(_cachedApps!);
    }
    if (forceRefresh) {
      _inFlightWithIcons = null;
      _perPackageCache.clear();
    }

    return _inFlightWithIcons ??= _fetchApps(withIcon: true).whenComplete(() {
      _inFlightWithIcons = null;
    });
  }

  static Future<List<AppInfo>> _fetchApps({required bool withIcon}) async {
    final List<AppInfo> apps = await InstalledApps.getInstalledApps(
      true,
      withIcon,
    );
    apps.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    if (withIcon || _cachedApps == null || !_hasIcons) {
      _cachedApps = List<AppInfo>.unmodifiable(apps);
      if (withIcon) {
        _hasIcons = true;
        for (final AppInfo app in apps) {
          _perPackageCache[app.packageName.toLowerCase()] = app;
        }
      }
    }
    return _cachedApps!;
  }

  /// Clears cached apps for unit/widget tests.
  @visibleForTesting
  static void resetForTesting() {
    _cachedApps = null;
    _hasIcons = false;
    _inFlightNoIcons = null;
    _inFlightWithIcons = null;
    _perPackageCache.clear();
    _inFlightPackage.clear();
  }
}
