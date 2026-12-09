import 'dart:convert';

import 'package:memoir/services/installed_apps_cache.dart';

/// Built-in categories, custom-category merging, and offline keyword-based
/// auto-categorization for vault containers.
abstract final class ContainerCategories {
  /// Curated built-in categories shown in pickers by default.
  static const List<String> builtIn = [
    'Websites',
    'Apps',
    'Email',
    'Social',
    'Finance',
    'Work',
    'Gaming',
    'Shopping',
    'Dev',
    'Other',
  ];

  /// Label used in filter bars for containers with an empty `category`.
  static const String uncategorizedLabel = 'Uncategorized';

  static const Map<String, List<String>> _keywordRules = {
    'Dev': [
      'github',
      'gitlab',
      'bitbucket',
      'stackoverflow',
      'stackexchange',
      'docker',
      'vercel',
      'netlify',
      'heroku',
      'cloudflare',
      'npmjs',
      'pypi',
      'pub.dev',
      'aws.amazon',
      'console.cloud',
      'azure',
      'digitalocean',
      'linode',
      'jetbrains',
      'figma',
      'linear.app',
      'openai',
      'anthropic',
      'huggingface',
      'supabase',
      'firebase',
    ],
    'Finance': [
      'paypal',
      'stripe',
      'wise',
      'revolut',
      'chase',
      'bank',
      'hdfc',
      'icici',
      'sbi',
      'axis',
      'kotak',
      'paytm',
      'phonepe',
      'venmo',
      'cashapp',
      'coinbase',
      'binance',
      'kraken',
      'robinhood',
      'zerodha',
      'groww',
      'amex',
      'visa',
      'mastercard',
      'creditkarma',
      'mint',
    ],
    'Email': [
      'gmail',
      'mail.google',
      'outlook',
      'hotmail',
      'live.com',
      'proton',
      'yahoo',
      'zoho',
      'fastmail',
      'tutanota',
      'tuta.com',
      'icloud',
      'yandex',
    ],
    'Social': [
      'instagram',
      'facebook',
      'fb.com',
      'twitter',
      'x.com',
      'reddit',
      'linkedin',
      'tiktok',
      'snapchat',
      'discord',
      'telegram',
      'whatsapp',
      'mastodon',
      'threads',
      'bsky',
      'bluesky',
      'pinterest',
      'tumblr',
      'signal',
    ],
    'Gaming': [
      'steam',
      'steampowered',
      'epicgames',
      'riotgames',
      'playstation',
      'xbox',
      'nintendo',
      'twitch',
      'roblox',
      'minecraft',
      'mojang',
      'ea.com',
      'ubisoft',
      'blizzard',
      'battlenet',
      'hoyoverse',
      'mihoyo',
      'supercell',
      'chess.com',
      'lichess',
      'valorant',
      'rockstargames',
    ],
    'Shopping': [
      'amazon',
      'flipkart',
      'ebay',
      'etsy',
      'shopify',
      'walmart',
      'target',
      'bestbuy',
      'aliexpress',
      'myntra',
      'ajio',
      'meesho',
      'ikea',
      'swiggy',
      'zomato',
      'doordash',
      'ubereats',
      'instacart',
    ],
    'Work': [
      'slack',
      'notion',
      'atlassian',
      'jira',
      'confluence',
      'trello',
      'asana',
      'zoom',
      'teams.microsoft',
      'office.com',
      'dropbox',
      'box.com',
      'salesforce',
      'hubspot',
      'okta',
      'workday',
      'canva',
    ],
  };

  /// Normalizes a category name (trimmed; preserves casing or matches built-in).
  static String normalize(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final String lower = trimmed.toLowerCase();
    for (final String preset in builtIn) {
      if (preset.toLowerCase() == lower) return preset;
    }
    return trimmed;
  }

  /// Normalizes, trims, and deduplicates [rawCategories] case-insensitively.
  static List<String> normalizeList(Iterable<String> rawCategories) {
    final Set<String> seen = {};
    final List<String> result = [];
    for (final String item in rawCategories) {
      final String normalized = normalize(item);
      if (normalized.isEmpty) continue;
      if (seen.add(normalized.toLowerCase())) {
        result.add(normalized);
      }
    }
    return result;
  }

  /// Decodes a persisted category value (legacy single string, JSON-encoded
  /// array string, or `List<dynamic>`) into a normalized list of categories.
  static List<String> decode(dynamic raw) {
    if (raw == null) return const [];
    if (raw is Iterable) {
      return normalizeList(raw.map((e) => e.toString()));
    }
    if (raw is String) {
      final String trimmed = raw.trim();
      if (trimmed.isEmpty) return const [];
      if (trimmed.startsWith('[')) {
        try {
          final dynamic parsed = jsonDecode(trimmed);
          if (parsed is List) {
            return normalizeList(parsed.map((e) => e.toString()));
          }
        } catch (_) {
          // Fall through to single-label parsing
        }
      }
      return normalizeList([trimmed]);
    }
    return const [];
  }

  /// Encodes [categories] into SQLite's `category` TEXT column while preserving
  /// clean single-label strings for 0–1 item vaults and JSON arrays for multi.
  static String encode(Iterable<String> categories) {
    final List<String> normalized = normalizeList(categories);
    if (normalized.isEmpty) return '';
    if (normalized.length == 1) return normalized.first;
    return jsonEncode(normalized);
  }

  /// Combines [builtInCategories] with persisted [customCategories] and any
  /// extra category names found on existing containers, preserving order and
  /// deduplicating case-insensitively.
  static List<String> availableCategories({
    Iterable<String> builtInCategories = builtIn,
    Iterable<String> customCategories = const [],
    Iterable<String> containerCategories = const [],
  }) {
    final Set<String> seen = {};
    final List<String> result = [];

    void addAll(Iterable<String> items) {
      for (final String item in items) {
        final String normalized = normalize(item);
        if (normalized.isEmpty) continue;
        if (seen.add(normalized.toLowerCase())) {
          result.add(normalized);
        }
      }
    }

    addAll(builtInCategories);
    addAll(customCategories);
    addAll(containerCategories);
    return result;
  }

  /// Suggests one or more built-in categories from a container's [name],
  /// [url], and [linkedSites] using offline keyword and structural heuristics.
  ///
  /// When [allowedCategories] is provided, only suggestions present in that
  /// set (case-insensitive) are returned.
  static List<String> suggestList({
    String name = '',
    String url = '',
    List<String> linkedSites = const [],
    Iterable<String>? allowedCategories,
  }) {
    final String haystack =
        <String>[name, url, ...linkedSites].join(' ').toLowerCase();

    if (haystack.trim().isEmpty) return const [];

    final List<String> suggested = [];
    for (final MapEntry<String, List<String>> entry in _keywordRules.entries) {
      for (final String keyword in entry.value) {
        if (haystack.contains(keyword)) {
          suggested.add(entry.key);
          break;
        }
      }
    }

    final List<String> targets = [
      if (url.trim().isNotEmpty) url.trim(),
      ...linkedSites.map((s) => s.trim()).where((s) => s.isNotEmpty),
    ];

    if (targets.any(InstalledAppsCache.looksLikePackageName)) {
      suggested.add('Apps');
    }
    if (targets.any(
      (site) =>
          !InstalledAppsCache.looksLikePackageName(site) && site.contains('.'),
    )) {
      suggested.add('Websites');
    }

    final List<String> normalized = normalizeList(suggested);
    if (allowedCategories == null) return normalized;

    final Set<String> allowed =
        allowedCategories.map((c) => normalize(c).toLowerCase()).toSet();
    return normalized.where((c) => allowed.contains(c.toLowerCase())).toList();
  }

  /// Convenience single-category suggestion returning the primary match or `''`.
  static String suggest({
    String name = '',
    String url = '',
    List<String> linkedSites = const [],
  }) {
    final List<String> list = suggestList(
      name: name,
      url: url,
      linkedSites: linkedSites,
    );
    return list.isEmpty ? '' : list.first;
  }
}
