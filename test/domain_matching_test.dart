import 'package:flutter_test/flutter_test.dart';
import 'package:memoir/controllers/database.dart';
import 'package:memoir/models/container.dart' as my;
import 'package:memoir/services/installed_apps_cache.dart';

void main() {
  group('SQLite.normalizeHost', () {
    test('strips scheme, www, path, query, and port', () {
      expect(
        SQLite.normalizeHost(
          'https://www.Instagram.com/accounts/login/?next=/',
        ),
        'instagram.com',
      );
      expect(SQLite.normalizeHost('http://localhost:8080/login'), 'localhost');
      expect(
        SQLite.normalizeHost('  com.instagram.android  '),
        'com.instagram.android',
      );
    });
  });

  group('SQLite.domainMatches', () {
    test('matches exact and www-prefixed domains bidirectionally', () {
      expect(
        SQLite.domainMatches('instagram.com', 'www.instagram.com'),
        isTrue,
      );
      expect(
        SQLite.domainMatches('www.instagram.com', 'instagram.com'),
        isTrue,
      );
      expect(SQLite.domainMatches('instagram.com', 'm.instagram.com'), isTrue);
      expect(
        SQLite.domainMatches(
          'https://accounts.google.com/signin',
          'google.com',
        ),
        isTrue,
      );
    });

    test('matches Android package names exactly', () {
      expect(
        SQLite.domainMatches('com.instagram.android', 'com.instagram.android'),
        isTrue,
      );
      expect(
        SQLite.domainMatches('com.instagram.android', 'com.example.other'),
        isFalse,
      );
    });

    test('rejects lookalike suffix domains without subdomain boundary', () {
      expect(SQLite.domainMatches('google.com', 'evilgoogle.com'), isFalse);
      expect(SQLite.domainMatches('', 'google.com'), isFalse);
      expect(SQLite.domainMatches('google.com', ''), isFalse);
    });
  });

  group('Container fields & linkedSites', () {
    test(
      'serializes username, email, phone, and linked_sites in toJson and defaults cleanly',
      () {
        final c = my.Container(
          id: 1,
          name: 'Google',
          username: 'ammar_dev',
          email: 'user@gmail.com',
          phone: '+15551234567',
          password: 'secret',
          url: 'google.com',
          linkedSites: ['figma.com', 'com.spotify.music'],
        );

        final json = c.toJson();
        expect(json['username'], 'ammar_dev');
        expect(json['email'], 'user@gmail.com');
        expect(json['phone'], '+15551234567');
        expect(json['linked_sites'], ['figma.com', 'com.spotify.music']);

        final empty = my.Container(id: 2, name: 'Test', password: 'pw');
        expect(empty.username, isEmpty);
        expect(empty.email, isEmpty);
        expect(empty.phone, isEmpty);
        expect(empty.linkedSites, isEmpty);
      },
    );
  });

  group('InstalledAppsCache.looksLikePackageName', () {
    test('distinguishes Android packages from web domains', () {
      expect(
        InstalledAppsCache.looksLikePackageName('com.reddit.frontpage'),
        isTrue,
      );
      expect(
        InstalledAppsCache.looksLikePackageName(
          'in.amazon.mShop.android.shopping',
        ),
        isTrue,
      );
      expect(InstalledAppsCache.looksLikePackageName('com.whatsapp'), isTrue);
      expect(
        InstalledAppsCache.looksLikePackageName('tv.twitch.android.app'),
        isTrue,
      );

      expect(InstalledAppsCache.looksLikePackageName('reddit.com'), isFalse);
      expect(
        InstalledAppsCache.looksLikePackageName('old.reddit.com'),
        isFalse,
      );
      expect(
        InstalledAppsCache.looksLikePackageName('in.linkedin.com'),
        isFalse,
      );
      expect(InstalledAppsCache.looksLikePackageName('bbc.co.uk'), isFalse);
      expect(
        InstalledAppsCache.looksLikePackageName('app.netlify.com'),
        isFalse,
      );
    });
  });
}
