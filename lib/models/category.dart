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

  /// Combines [builtIn] categories with persisted [customCategories] and any
  /// extra category names found on existing containers, preserving order and
  /// deduplicating case-insensitively.
  static List<String> availableCategories({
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

    addAll(builtIn);
    addAll(customCategories);
    addAll(containerCategories);
    return result;
  }

  /// Suggests a built-in category from a container's [name], [url], or
  /// [linkedSites] using offline keyword and structural heuristics.
  ///
  /// Returns `''` when no confident match can be inferred.
  static String suggest({
    String name = '',
    String url = '',
    List<String> linkedSites = const [],
  }) {
    final String haystack = <String>[
      name,
      url,
      ...linkedSites,
    ].join(' ').toLowerCase();

    if (haystack.trim().isEmpty) return '';

    for (final MapEntry<String, List<String>> entry in _keywordRules.entries) {
      for (final String keyword in entry.value) {
        if (haystack.contains(keyword)) {
          return entry.key;
        }
      }
    }

    final String trimmedUrl = url.trim();
    if (trimmedUrl.isNotEmpty) {
      if (InstalledAppsCache.looksLikePackageName(trimmedUrl)) {
        return 'Apps';
      }
      if (trimmedUrl.contains('.')) {
        return 'Websites';
      }
    }

    if (linkedSites.any(InstalledAppsCache.looksLikePackageName)) {
      return 'Apps';
    }
    if (linkedSites.any((site) => site.contains('.'))) {
      return 'Websites';
    }

    return '';
  }
}
