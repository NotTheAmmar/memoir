import 'dart:convert';
import 'dart:typed_data';

import 'package:memoir/controllers/encryptor.dart';
import 'package:memoir/models/category.dart';
import 'package:memoir/models/container.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// SQlite database wrapper class
///
/// Handles the Database Connection and provides all the relevant methods
/// for storing, retrieving, and manipulating [Container]s
///
/// [initDatabase] should be called before accessing any methods
///
/// Table Metadata (v4 schema):
///
/// Attributes:
///
/// `*id` (Primary Key) => `Integer`
///
/// `*name` => `Text` (UNIQUE)
///
/// `*username` => `Text` (encrypted, default '')
///
/// `*email` => `Text` (encrypted, default '')
///
/// `*phone` => `Text` (encrypted, default '')
///
/// `*password` => `Text` (encrypted)
///
/// `*url` => `Text` (plaintext, default '')
///
/// `*notes` => `Text` (encrypted, default '')
///
/// `*favicon_url` => `Text` (plaintext, default '')
///
/// `*linked_sites` => `Text` (plaintext JSON list, default '[]')
///
/// `*category` => `Text` (plaintext, default '')
abstract final class SQLite {
  /// Database Name
  static const String _databaseName = "vault";

  /// Table Name
  static const String _tableName = "containers";

  /// Current database schema version
  static const int _databaseVersion = 5;

  /// Database Object for SQLite
  static late final Database _database;

  /// Whether [initDatabase] has already completed in this isolate
  static bool _initialized = false;

  /// Creates the necessary Tables in the Database (v5 schema — new installs)
  static Future<void> _onCreate(Database database, int _) async {
    await database.execute("""
      CREATE TABLE $_tableName(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        username TEXT NOT NULL DEFAULT '',
        email TEXT NOT NULL DEFAULT '',
        phone TEXT NOT NULL DEFAULT '',
        password TEXT NOT NULL,
        url TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        favicon_url TEXT NOT NULL DEFAULT '',
        linked_sites TEXT NOT NULL DEFAULT '[]',
        category TEXT NOT NULL DEFAULT ''
      )
      """);
  }

  /// Migrates the database across versions
  ///
  /// - v2: adds `username`, `url`, `notes`, and `favicon_url` columns
  /// - v3: adds `linked_sites` column (JSON list of domains/package names)
  /// - v4: adds `email` and `phone` columns (encrypted, default '')
  /// - v5: adds `category` column (plaintext, default '')
  static Future<void> _onUpgrade(
    Database database,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await database.execute(
        "ALTER TABLE $_tableName ADD COLUMN username TEXT NOT NULL DEFAULT ''",
      );
      await database.execute(
        "ALTER TABLE $_tableName ADD COLUMN url TEXT NOT NULL DEFAULT ''",
      );
      await database.execute(
        "ALTER TABLE $_tableName ADD COLUMN notes TEXT NOT NULL DEFAULT ''",
      );
      await database.execute(
        "ALTER TABLE $_tableName ADD COLUMN favicon_url TEXT NOT NULL DEFAULT ''",
      );
    }
    if (oldVersion < 3) {
      await database.execute(
        "ALTER TABLE $_tableName ADD COLUMN linked_sites TEXT NOT NULL DEFAULT '[]'",
      );
    }
    if (oldVersion < 4) {
      await database.execute(
        "ALTER TABLE $_tableName ADD COLUMN email TEXT NOT NULL DEFAULT ''",
      );
      await database.execute(
        "ALTER TABLE $_tableName ADD COLUMN phone TEXT NOT NULL DEFAULT ''",
      );
    }
    if (oldVersion < 5) {
      await database.execute(
        "ALTER TABLE $_tableName ADD COLUMN category TEXT NOT NULL DEFAULT ''",
      );
    }
  }

  /// Opens the Database
  ///
  /// If the database is opened for the first time, creates the necessary tables.
  /// If upgrading, runs [_onUpgrade] to add new columns.
  static Future<void> initDatabase() async {
    if (_initialized) return;
    _database = await openDatabase(
      join(await getDatabasesPath(), _databaseName),
      version: _databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    _initialized = true;
  }

  /// Normalizes a site URL, domain, or Android package name for matching.
  ///
  /// Strips scheme (`http://`, `https://`), path/query, port, and leading `www.`.
  static String normalizeHost(String input) {
    String value = input.trim().toLowerCase();
    if (value.isEmpty) return '';

    value = value.replaceFirst(RegExp(r'^https?://'), '');
    value = value.split(RegExp(r'[/?#]')).first;
    // Strip port if present (ignoring IPv6 bracket notation)
    if (!value.startsWith('[') && value.contains(':')) {
      value = value.split(':').first;
    }
    if (value.startsWith('www.')) {
      value = value.substring(4);
    }
    return value;
  }

  /// Returns `true` if [storedEntry] (URL, domain, or package name) matches [query].
  ///
  /// Supports bidirectional subdomain matching (e.g., `instagram.com` matches
  /// `www.instagram.com` and `m.instagram.com`) and exact package name matches.
  static bool domainMatches(String storedEntry, String query) {
    final String a = normalizeHost(storedEntry);
    final String b = normalizeHost(query);
    if (a.isEmpty || b.isEmpty) return false;
    if (a == b) return true;
    return b.endsWith('.$a') || a.endsWith('.$b');
  }

  /// Decodes the JSON-encoded `linked_sites` column safely
  static List<String> _parseLinkedSites(dynamic raw) {
    if (raw is! String || raw.isEmpty) return const [];
    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is List) {
        return _normalizeLinkedSites(decoded.map((e) => e.toString()));
      }
    } catch (_) {
      // Ignore malformed JSON and treat as empty
    }
    return const [];
  }

  /// Deduplicates and cleans a list of linked sites/apps
  static List<String> _normalizeLinkedSites(Iterable<String> sites) {
    final Set<String> seen = {};
    final List<String> result = [];
    for (final String raw in sites) {
      final String trimmed = raw.trim();
      if (trimmed.isEmpty) continue;
      final String normalized = normalizeHost(trimmed);
      final String key =
          normalized.isNotEmpty ? normalized : trimmed.toLowerCase();
      if (seen.add(key)) {
        result.add(trimmed);
      }
    }
    return result;
  }

  /// Decrypts a SQLite row into a [Container]
  static Future<Container> _rowToContainer(
    Map<String, dynamic> container,
  ) async {
    final String encUser = (container['username'] as String?) ?? '';
    final String encEmail = (container['email'] as String?) ?? '';
    final String encPhone = (container['phone'] as String?) ?? '';
    final String encNotes = (container['notes'] as String?) ?? '';
    return Container(
      id: container['id'] as int,
      name: container['name'] as String,
      username:
          encUser.isNotEmpty ? await Encryptor.decryptPassword(encUser) : '',
      email:
          encEmail.isNotEmpty ? await Encryptor.decryptPassword(encEmail) : '',
      phone:
          encPhone.isNotEmpty ? await Encryptor.decryptPassword(encPhone) : '',
      password: await Encryptor.decryptPassword(
        container['password'] as String,
      ),
      url: (container['url'] as String?) ?? '',
      notes:
          encNotes.isNotEmpty ? await Encryptor.decryptPassword(encNotes) : '',
      faviconUrl: (container['favicon_url'] as String?) ?? '',
      linkedSites: _parseLinkedSites(container['linked_sites']),
      categories: ContainerCategories.decode(container['category']),
    );
  }

  /// Re-encrypts the sensitive fields of a single DB row from [fromKey] to [toKey]
  /// using AES-256-GCM (`v2:`).
  ///
  /// Returns `null` if [fromKey] == [toKey] and all fields already use `v2:`.
  static Future<Map<String, String>?> reencryptRowFields(
    Map<String, dynamic> row, {
    required String fromKey,
    required String toKey,
  }) async {
    const List<String> encryptedColumns = [
      'username',
      'email',
      'phone',
      'password',
      'notes',
    ];
    final bool sameKey = fromKey == toKey;
    final bool hasLegacyField = encryptedColumns.any((col) {
      final String val = (row[col] as String?) ?? '';
      return Encryptor.isLegacyCiphertext(val);
    });
    if (sameKey && !hasLegacyField) return null;

    final Map<String, String> updated = {};
    for (final String col in encryptedColumns) {
      final String raw = (row[col] as String?) ?? '';
      if (raw.isEmpty) {
        updated[col] = '';
        continue;
      }
      final String plain = await Encryptor.decryptPassword(
        raw,
        keyBase64: fromKey,
      );
      updated[col] = await Encryptor.encryptPassword(plain, keyBase64: toKey);
    }
    return updated;
  }

  /// Upgrades a legacy v3.0.0 vault to v3.5+ crypto atomically on startup:
  /// - Re-encrypts legacy AES-CBC rows to AES-256-GCM (`v2:`)
  /// - Generates a random 16-byte `vaultSalt` and `masterPasswordHash` verifier
  /// - Clears the legacy plaintext `masterPassword` from storage
  static Future<void> migrateLegacyEncryptionIfNeeded() async {
    final String currentKey = UserPreferences.aesKey;
    if (currentKey.isEmpty) return;

    final String legacyPassword = UserPreferences.masterPassword;
    final bool needsKeyMigration =
        UserPreferences.masterPasswordHash.isEmpty || legacyPassword.isNotEmpty;

    if (!needsKeyMigration) {
      await _reencryptAnyRemainingLegacyRows(currentKey);
      return;
    }

    String targetKey = currentKey;
    String? newSaltBase64;
    late final String newVerifierHash;

    if (legacyPassword.isNotEmpty) {
      final Uint8List saltBytes = Encryptor.generateRandomBytes(16);
      final Uint8List derivedBytes = await Encryptor.deriveKeyBytes(
        legacyPassword.trim(),
        saltBytes,
      );
      newSaltBase64 = base64Encode(saltBytes);
      targetKey = base64Encode(derivedBytes);
      newVerifierHash = await Encryptor.computeVerifierHash(derivedBytes);
    } else {
      newVerifierHash = await Encryptor.computeVerifierHash(
        base64Decode(currentKey),
      );
    }

    await _database.transaction((txn) async {
      final List<Map<String, dynamic>> rows = await txn.rawQuery(
        'SELECT id, username, email, phone, password, notes FROM $_tableName',
      );
      for (final Map<String, dynamic> row in rows) {
        final Map<String, String>? updated = await reencryptRowFields(
          row,
          fromKey: currentKey,
          toKey: targetKey,
        );
        if (updated == null) continue;
        await txn.rawUpdate(
          'UPDATE $_tableName SET username = ?, email = ?, phone = ?, password = ?, notes = ? WHERE id = ?',
          [
            updated['username'],
            updated['email'],
            updated['phone'],
            updated['password'],
            updated['notes'],
            row['id'],
          ],
        );
      }
    });

    if (newSaltBase64 != null) {
      UserPreferences.vaultSalt = newSaltBase64;
      UserPreferences.aesKey = targetKey;
    }
    UserPreferences.masterPasswordHash = newVerifierHash;
    UserPreferences.masterPassword = '';
  }

  static Future<void> _reencryptAnyRemainingLegacyRows(String keyBase64) async {
    await _database.transaction((txn) async {
      final List<Map<String, dynamic>> rows = await txn.rawQuery(
        'SELECT id, username, email, phone, password, notes FROM $_tableName',
      );
      for (final Map<String, dynamic> row in rows) {
        final Map<String, String>? updated = await reencryptRowFields(
          row,
          fromKey: keyBase64,
          toKey: keyBase64,
        );
        if (updated == null) continue;
        await txn.rawUpdate(
          'UPDATE $_tableName SET username = ?, email = ?, phone = ?, password = ?, notes = ? WHERE id = ?',
          [
            updated['username'],
            updated['email'],
            updated['phone'],
            updated['password'],
            updated['notes'],
            row['id'],
          ],
        );
      }
    });
  }

  /// Adds a [Container] to the database
  ///
  /// Encrypts [password], [username], [email], [phone], and [notes] before storing
  ///
  /// [url], [faviconUrl], and [linkedSites] are stored as plaintext
  ///
  /// Make sure not to insert a duplicate [name]
  static Future<void> addContainer(
    String name,
    String password, {
    String username = '',
    String email = '',
    String phone = '',
    String url = '',
    String notes = '',
    String faviconUrl = '',
    List<String> linkedSites = const [],
    List<String> categories = const [],
  }) async {
    final String encUsername =
        username.isNotEmpty ? await Encryptor.encryptPassword(username) : '';
    final String encEmail =
        email.isNotEmpty ? await Encryptor.encryptPassword(email) : '';
    final String encPhone =
        phone.isNotEmpty ? await Encryptor.encryptPassword(phone) : '';
    final String encPassword = await Encryptor.encryptPassword(password);
    final String encNotes =
        notes.isNotEmpty ? await Encryptor.encryptPassword(notes) : '';
    final List<String> normalizedCategories = ContainerCategories.normalizeList(
      categories,
    );

    final int lastRowID = await _database.rawInsert(
      "INSERT INTO $_tableName(name, username, email, phone, password, url, notes, favicon_url, linked_sites, category) VALUES(?,?,?,?,?,?,?,?,?,?)",
      [
        name,
        encUsername,
        encEmail,
        encPhone,
        encPassword,
        url,
        encNotes,
        faviconUrl,
        jsonEncode(_normalizeLinkedSites(linkedSites)),
        ContainerCategories.encode(normalizedCategories),
      ],
    );

    if (lastRowID == 0) {
      await addContainer(
        name,
        password,
        username: username,
        email: email,
        phone: phone,
        url: url,
        notes: notes,
        faviconUrl: faviconUrl,
        linkedSites: linkedSites,
        categories: normalizedCategories,
      );
    }
  }

  /// Checks whether a Name already exists in the database of a Container
  ///
  /// To Maintain the Uniqueness of the `name` attribute
  ///
  /// Here [id] is of a container whose name is to be ignored when checking for duplicate names
  static Future<bool> doesNameExists(String name, {int id = 0}) async {
    if (!_initialized) return false;
    final List<Map<String, dynamic>> result = await _database.rawQuery(
      "SELECT COUNT(*) FROM $_tableName WHERE name = ? and id <> ?",
      [name, id],
    );

    return result.first['COUNT(*)'] > 0;
  }

  /// Returns the Default [Container] Name.
  ///
  /// For example: 'Password N',
  /// where N starts from 1 and gets incremented for each password
  static Future<String> getDefaultContainerName() async {
    final List<Map<String, dynamic>> commonNames = await _database.rawQuery(
      "SELECT name FROM $_tableName WHERE name LIKE 'Password %' ORDER BY name",
    );

    int nextN = 1;
    if (commonNames.isNotEmpty) {
      // Getting Ns from 'Password N'
      List<int> nums = [];
      for (Map<String, dynamic> row in commonNames) {
        nums.add(int.parse(row['name'].substring(9)));
      }

      // No number missing from sequence
      if (nums.last == nums.length) {
        nextN = nums.last + 1;

        // One number missing from sequence
      } else if (nums.last == nums.length - 1) {
        int oneToNSum = List.generate(
          nums.last,
          (index) => index + 1,
        ).reduce((value, element) => value + element);

        int currentSum = nums.reduce((value, element) => value + element);

        nextN = oneToNSum - currentSum;

        // Some numbers missing so finding the first missing numbers
      } else {
        for (int i = 1; i < nums.length; i++) {
          if (nums[i] - nums[i - 1] != 1) {
            nextN = i + 1;
            break;
          }
        }
      }
    }

    return 'Password $nextN';
  }

  /// Returns a list of [Container] ordered by `name`
  ///
  /// Decrypts [username], [password], and [notes] on read.
  /// If [limit] is provided, restricts the SQLite query before decrypting.
  static Future<List<Container>> getContainers({int? limit}) async {
    if (!_initialized) return <Container>[];
    final String limitClause = limit != null ? ' LIMIT $limit' : '';
    final List<Map<String, dynamic>> containers = await _database.rawQuery(
      "SELECT * FROM $_tableName ORDER BY name$limitClause",
    );

    return Future.wait(containers.map(_rowToContainer));
  }

  /// Returns containers whose `url` or `linked_sites` match any entry in [queries].
  ///
  /// Returns direct `url` matches separately from `linked_sites` matches
  /// so autofill can prioritize direct site matches first.
  /// Only matching rows are decrypted.
  static Future<({List<Container> direct, List<Container> linked})>
  findMatchingContainers(List<String> queries) async {
    if (!_initialized || queries.isEmpty) {
      return (direct: <Container>[], linked: <Container>[]);
    }

    final List<Map<String, dynamic>> indexRows = await _database.rawQuery(
      "SELECT id, url, linked_sites FROM $_tableName ORDER BY name",
    );

    final Set<int> directIds = {};
    final Set<int> linkedIds = {};

    for (final Map<String, dynamic> row in indexRows) {
      final int id = row['id'] as int;
      final String url = (row['url'] as String?) ?? '';
      final List<String> linkedSites = _parseLinkedSites(row['linked_sites']);

      if (queries.any((q) => domainMatches(url, q))) {
        directIds.add(id);
      } else if (linkedSites.any(
        (site) => queries.any((q) => domainMatches(site, q)),
      )) {
        linkedIds.add(id);
      }
    }

    final Set<int> allIds = {...directIds, ...linkedIds};
    if (allIds.isEmpty) return (direct: <Container>[], linked: <Container>[]);

    final String placeholders = List.filled(allIds.length, '?').join(',');
    final List<Map<String, dynamic>> matchedRows = await _database.rawQuery(
      "SELECT * FROM $_tableName WHERE id IN ($placeholders) ORDER BY name",
      allIds.toList(),
    );

    final List<Container> decrypted = await Future.wait(
      matchedRows.map(_rowToContainer),
    );
    final List<Container> direct = [];
    final List<Container> linked = [];
    for (final Container container in decrypted) {
      if (directIds.contains(container.id)) {
        direct.add(container);
      } else {
        linked.add(container);
      }
    }

    return (direct: direct, linked: linked);
  }

  /// Returns containers whose `url` or `linked_sites` match [domain]
  static Future<List<Container>> getContainersByDomain(String domain) async {
    final matches = await findMatchingContainers([domain]);
    return [...matches.direct, ...matches.linked];
  }

  /// Appends [site] to a container's `linked_sites` if not already present
  static Future<void> addLinkedSite(int containerId, String site) async {
    final String trimmed = site.trim();
    if (trimmed.isEmpty) return;

    final List<Map<String, dynamic>> rows = await _database.rawQuery(
      "SELECT url, linked_sites FROM $_tableName WHERE id = ?",
      [containerId],
    );
    if (rows.isEmpty) return;

    final String url = (rows.first['url'] as String?) ?? '';
    if (domainMatches(url, trimmed)) return;

    final List<String> current = _parseLinkedSites(rows.first['linked_sites']);
    if (current.any((s) => domainMatches(s, trimmed))) return;

    final List<String> updated = [...current, trimmed];
    await _database.rawUpdate(
      "UPDATE $_tableName SET linked_sites = ? WHERE id = ?",
      [jsonEncode(updated), containerId],
    );
  }

  /// Update a [Container] `password` (and optionally `username`) using `name`
  ///
  /// Encrypts the new password and username
  ///
  /// Used during backup restore for duplicate containers
  static Future<void> overridePassword(
    String name,
    String password, {
    String username = '',
    String email = '',
    String phone = '',
  }) async {
    final String encPassword = await Encryptor.encryptPassword(password);
    final String encUsername =
        username.isNotEmpty ? await Encryptor.encryptPassword(username) : '';
    final String encEmail =
        email.isNotEmpty ? await Encryptor.encryptPassword(email) : '';
    final String encPhone =
        phone.isNotEmpty ? await Encryptor.encryptPassword(phone) : '';

    final int changes = await _database.rawUpdate(
      "UPDATE $_tableName SET password = ?, username = ?, email = ?, phone = ? WHERE name = ?",
      [encPassword, encUsername, encEmail, encPhone, name],
    );

    if (changes == 0) {
      await overridePassword(
        name,
        password,
        username: username,
        email: email,
        phone: phone,
      );
    }
  }

  /// Removes a [Container] using its `id`
  static Future<void> removeContainer(int id) async {
    final int changes = await _database.rawDelete(
      "DELETE FROM $_tableName WHERE id = ?",
      [id],
    );

    if (changes == 0) removeContainer(id);
  }

  /// Update a [Container]'s information
  ///
  /// Cannot update its `id`
  ///
  /// Make sure the new `name` is Unique
  ///
  /// Encrypts [password], [username], [email], [phone], and [notes]
  static Future<void> updateContainer(Container container) async {
    final String encUsername =
        container.username.isNotEmpty
            ? await Encryptor.encryptPassword(container.username)
            : '';
    final String encEmail =
        container.email.isNotEmpty
            ? await Encryptor.encryptPassword(container.email)
            : '';
    final String encPhone =
        container.phone.isNotEmpty
            ? await Encryptor.encryptPassword(container.phone)
            : '';
    final String encPassword = await Encryptor.encryptPassword(
      container.password,
    );
    final String encNotes =
        container.notes.isNotEmpty
            ? await Encryptor.encryptPassword(container.notes)
            : '';

    final int changes = await _database.rawUpdate(
      "UPDATE $_tableName SET name = ?, username = ?, email = ?, phone = ?, password = ?, url = ?, notes = ?, favicon_url = ?, linked_sites = ?, category = ? WHERE id = ?",
      [
        container.name,
        encUsername,
        encEmail,
        encPhone,
        encPassword,
        container.url,
        encNotes,
        container.faviconUrl,
        jsonEncode(_normalizeLinkedSites(container.linkedSites)),
        ContainerCategories.encode(container.categories),
        container.id,
      ],
    );

    if (changes == 0) await updateContainer(container);
  }

  /// Strips [category] (case-insensitive) from any containers that reference it.
  static Future<void> removeCategoryFromAllContainers(String category) async {
    final String target = ContainerCategories.normalize(category).toLowerCase();
    if (!_initialized || target.isEmpty) return;

    final List<Map<String, dynamic>> rows = await _database.rawQuery(
      "SELECT id, category FROM $_tableName",
    );
    for (final Map<String, dynamic> row in rows) {
      final List<String> current = ContainerCategories.decode(row['category']);
      final List<String> next =
          current.where((c) => c.toLowerCase() != target).toList();
      if (next.length != current.length) {
        await _database.rawUpdate(
          "UPDATE $_tableName SET category = ? WHERE id = ?",
          [ContainerCategories.encode(next), row['id']],
        );
      }
    }
  }
}
