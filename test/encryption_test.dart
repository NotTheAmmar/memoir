import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as crypto;
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memoir/controllers/database.dart';
import 'package:memoir/controllers/encryptor.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _legacyCbcEncrypt(String plain, String keyBase64) {
  final encrypt.Key key = encrypt.Key.fromBase64(keyBase64);
  final encrypt.Encrypter encrypter = encrypt.Encrypter(
    encrypt.AES(key, mode: encrypt.AESMode.cbc),
  );
  final encrypt.IV iv = encrypt.IV.fromSecureRandom(16);
  final encrypt.Encrypted encrypted = encrypter.encrypt(plain, iv: iv);
  return base64Encode(iv.bytes + encrypted.bytes);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final String key1Base64 = base64Encode(
    Uint8List.fromList(List<int>.generate(32, (i) => i + 1)),
  );
  final String key2Base64 = base64Encode(
    Uint8List.fromList(List<int>.generate(32, (i) => 255 - i)),
  );

  group('Encryptor AES-256-GCM field encryption', () {
    test(
      'encrypts with v2: prefix and random nonces, and decrypts cleanly',
      () async {
        const String secret = 'sUp3r!Secret#Vault_2026';

        final String encA = await Encryptor.encryptPassword(
          secret,
          keyBase64: key1Base64,
        );
        final String encB = await Encryptor.encryptPassword(
          secret,
          keyBase64: key1Base64,
        );

        expect(encA, startsWith(Encryptor.gcmFieldPrefix));
        expect(encB, startsWith(Encryptor.gcmFieldPrefix));
        expect(encA, isNot(equals(encB)));
        expect(Encryptor.isLegacyCiphertext(encA), isFalse);

        expect(
          await Encryptor.decryptPassword(encA, keyBase64: key1Base64),
          secret,
        );
        expect(
          await Encryptor.decryptPassword(encB, keyBase64: key1Base64),
          secret,
        );
      },
    );

    test('rejects tampered ciphertext and wrong key', () async {
      final String encrypted = await Encryptor.encryptPassword(
        'secret-value',
        keyBase64: key1Base64,
      );
      final Uint8List raw = base64Decode(
        encrypted.substring(Encryptor.gcmFieldPrefix.length),
      );
      raw[raw.length - 1] ^= 0xFF;
      final String tampered = '${Encryptor.gcmFieldPrefix}${base64Encode(raw)}';

      await expectLater(
        Encryptor.decryptPassword(tampered, keyBase64: key1Base64),
        throwsA(isA<crypto.SecretBoxAuthenticationError>()),
      );

      await expectLater(
        Encryptor.decryptPassword(encrypted, keyBase64: key2Base64),
        throwsA(isA<crypto.SecretBoxAuthenticationError>()),
      );
    });

    test('decrypts legacy v3.0.0 AES-CBC ciphertext cleanly', () async {
      const String secret = 'legacy-v3-password';
      final String legacy = _legacyCbcEncrypt(secret, key1Base64);

      expect(Encryptor.isLegacyCiphertext(legacy), isTrue);
      expect(
        await Encryptor.decryptPassword(legacy, keyBase64: key1Base64),
        secret,
      );
    });
  });

  group('SQLite.reencryptRowFields migration', () {
    test('migrates AES-CBC row under oldKey to AES-GCM under newKey', () async {
      final Map<String, dynamic> legacyRow = {
        'id': 1,
        'username': _legacyCbcEncrypt('ammar_dev', key1Base64),
        'email': '',
        'phone': _legacyCbcEncrypt('+15550001111', key1Base64),
        'password': _legacyCbcEncrypt('hunter2', key1Base64),
        'notes': '',
      };

      final Map<String, String>? migrated = await SQLite.reencryptRowFields(
        legacyRow,
        fromKey: key1Base64,
        toKey: key2Base64,
      );

      expect(migrated, isNotNull);
      expect(migrated!['email'], isEmpty);
      expect(migrated['notes'], isEmpty);
      expect(migrated['username'], startsWith(Encryptor.gcmFieldPrefix));
      expect(migrated['phone'], startsWith(Encryptor.gcmFieldPrefix));
      expect(migrated['password'], startsWith(Encryptor.gcmFieldPrefix));

      expect(
        await Encryptor.decryptPassword(
          migrated['username']!,
          keyBase64: key2Base64,
        ),
        'ammar_dev',
      );
      expect(
        await Encryptor.decryptPassword(
          migrated['phone']!,
          keyBase64: key2Base64,
        ),
        '+15550001111',
      );
      expect(
        await Encryptor.decryptPassword(
          migrated['password']!,
          keyBase64: key2Base64,
        ),
        'hunter2',
      );

      final Map<String, String>? noOp = await SQLite.reencryptRowFields(
        migrated,
        fromKey: key2Base64,
        toKey: key2Base64,
      );
      expect(noOp, isNull);
    });
  });

  group('Encryptor.initializeKeys & verifyMasterPassword', () {
    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      dotenv.loadFromString(
        envString: 'SHARED_PREFERENCES_ENCRYPTION_KEY=1234567890123456',
      );
      await UserPreferences.initializeStorage();
    });

    test(
      'derives salted key, stores verifier hash, and clears plaintext password',
      () async {
        UserPreferences.aesKey = '';
        UserPreferences.vaultSalt = '';
        UserPreferences.masterPasswordHash = '';
        UserPreferences.masterPassword = 'stale-plaintext-password';

        await Encryptor.initializeKeys('  CorrectHorse#99  ');

        expect(UserPreferences.isVaultConfigured, isTrue);
        expect(UserPreferences.aesKey, isNotEmpty);
        expect(UserPreferences.vaultSalt, isNotEmpty);
        expect(base64Decode(UserPreferences.vaultSalt).length, 16);
        expect(UserPreferences.masterPasswordHash, isNotEmpty);
        expect(UserPreferences.masterPassword, isEmpty);

        expect(await Encryptor.verifyMasterPassword('CorrectHorse#99'), isTrue);
        expect(
          await Encryptor.verifyMasterPassword('  CorrectHorse#99  '),
          isTrue,
        );
        expect(
          await Encryptor.verifyMasterPassword('WrongPassword#99'),
          isFalse,
        );
        expect(await Encryptor.verifyMasterPassword(''), isFalse);
      },
    );
  });

  group('Transitional v2 passphrase & legacy v1 RSA backups', () {
    test(
      'encryptBackupWithPassphrase & decryptBackupWithPassphrase round-trip and reject wrong passphrase',
      () async {
        const String payload =
            '[{"name":"GitHub","password":"pw","category":"Dev"}]';
        const String passphrase = 'my-backup-passphrase';

        final String encoded = await Encryptor.encryptBackupWithPassphrase(
          payload,
          passphrase,
        );

        expect(
          Encryptor.detectBackupFormat(encoded),
          BackupFormat.passphraseV2,
        );

        final Map<String, dynamic> envelope =
            jsonDecode(utf8.decode(base64Decode(encoded)))
                as Map<String, dynamic>;
        expect(envelope['v'], 2);
        expect(envelope['kdf'], 'argon2id');
        expect(envelope['cipher'], 'aes-256-gcm');
        expect(base64Decode(envelope['salt'] as String).length, 16);
        expect(base64Decode(envelope['nonce'] as String).length, 12);

        expect(
          await Encryptor.decryptBackupWithPassphrase(encoded, passphrase),
          payload,
        );

        await expectLater(
          Encryptor.decryptBackupWithPassphrase(encoded, 'wrong-passphrase'),
          throwsA(isA<crypto.SecretBoxAuthenticationError>()),
        );
      },
    );

    test(
      'detectBackupFormat identifies legacy RSA v1 backups and decrypts cleanly',
      () async {
        UserPreferences.aesKey = '';
        UserPreferences.privateKey = '';
        UserPreferences.publicKey = '';
        await Encryptor.initializeKeys('MasterPass#123');

        const String payload = '[{"name":"LegacyEntry","password":"old"}]';
        final String legacyBin = Encryptor.encryptFile(
          payload,
          UserPreferences.publicKey,
        );

        expect(
          Encryptor.detectBackupFormat(legacyBin),
          BackupFormat.legacyRsaV1,
        );
        expect(Encryptor.decryptFile(legacyBin, null), payload);
      },
    );
  });
}
