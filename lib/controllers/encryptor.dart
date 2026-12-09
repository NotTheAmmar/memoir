import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as crypto;
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:memoir/services/user_preferences.dart';
import 'package:rsa_encrypt/rsa_encrypt.dart' as rsa;

/// Handles key derivation, vault field encryption/decryption, and backup crypto.
///
/// Call [initializeKeys] when creating a new vault.
abstract final class Encryptor {
  /// Prefix marking v3.5+ AES-256-GCM ciphertexts (`v2:<base64(nonce+ct+mac)>`)
  static const String gcmFieldPrefix = 'v2:';

  static const int _saltLength = 16;
  static const int _gcmNonceLength = 12;
  static const int _gcmMacLength = 16;
  static const String _verifierContext = 'memoir-master-password-verifier-v1';

  static final crypto.Argon2id _argon2id = crypto.Argon2id(
    parallelism: 4,
    memory: 32 * 1024,
    iterations: 3,
    hashLength: 32,
  );

  static final crypto.AesGcm _aesGcm = crypto.AesGcm.with256bits();
  static final crypto.Hmac _hmacSha256 = crypto.Hmac.sha256();
  static final Random _secureRandom = Random.secure();

  /// Helper Object for RSA Encryption (legacy v1 backup compatibility)
  static final rsa.RsaKeyHelper _rsaHelper = rsa.RsaKeyHelper();

  /// Generates a cryptographically random byte sequence of [length].
  static Uint8List generateRandomBytes(int length) {
    return Uint8List.fromList(
      List<int>.generate(length, (_) => _secureRandom.nextInt(256)),
    );
  }

  /// Derives a 256-bit vault key from [password] and [saltBytes] via Argon2id.
  static Future<Uint8List> deriveKeyBytes(
    String password,
    List<int> saltBytes,
  ) async {
    final crypto.SecretKey secretKey = await _argon2id.deriveKeyFromPassword(
      password: password,
      nonce: saltBytes,
    );
    return Uint8List.fromList(await secretKey.extractBytes());
  }

  /// Computes a constant-context HMAC-SHA256 verifier hash from [keyBytes].
  static Future<String> computeVerifierHash(List<int> keyBytes) async {
    final crypto.Mac mac = await _hmacSha256.calculateMac(
      utf8.encode(_verifierContext),
      secretKey: crypto.SecretKey(keyBytes),
    );
    return base64Encode(mac.bytes);
  }

  /// Constant-time comparison for two equal-significance strings.
  static bool _constantTimeEquals(String a, String b) {
    final List<int> aBytes = utf8.encode(a);
    final List<int> bBytes = utf8.encode(b);
    if (aBytes.length != bBytes.length) return false;
    int diff = 0;
    for (int i = 0; i < aBytes.length; i++) {
      diff |= aBytes[i] ^ bBytes[i];
    }
    return diff == 0;
  }

  /// Initializes the vault AES key (with a random 16-byte salt), verifier hash,
  /// and transitional RSA key pair for a new [masterPassword].
  ///
  /// Never persists the plaintext [masterPassword].
  static Future<void> initializeKeys(String masterPassword) async {
    final String trimmed = masterPassword.trim();
    if (UserPreferences.aesKey.isEmpty) {
      final Uint8List saltBytes = generateRandomBytes(_saltLength);
      final Uint8List keyBytes = await deriveKeyBytes(trimmed, saltBytes);
      final String verifier = await computeVerifierHash(keyBytes);

      UserPreferences.vaultSalt = base64Encode(saltBytes);
      UserPreferences.aesKey = base64Encode(keyBytes);
      UserPreferences.masterPasswordHash = verifier;
      UserPreferences.masterPassword = '';
    }
    await _generateKeyPair();
  }

  /// Validates [candidate] against the stored Argon2id verifier hash.
  static Future<bool> verifyMasterPassword(String candidate) async {
    final String trimmed = candidate.trim();
    if (trimmed.isEmpty) return false;

    final String expectedHash = UserPreferences.masterPasswordHash;
    if (expectedHash.isEmpty) {
      // Fallback only if legacy storage was not yet migrated
      final String legacyPassword = UserPreferences.masterPassword;
      return legacyPassword.isNotEmpty &&
          _constantTimeEquals(legacyPassword, trimmed);
    }

    final String saltBase64 = UserPreferences.vaultSalt;
    final List<int> saltBytes =
        saltBase64.isNotEmpty ? base64Decode(saltBase64) : const <int>[];
    final Uint8List keyBytes = await deriveKeyBytes(trimmed, saltBytes);
    final String actualHash = await computeVerifierHash(keyBytes);
    return _constantTimeEquals(expectedHash, actualHash);
  }

  /// Generates random RSA public and private keys
  ///
  /// Encodes the keys to `pem` and then to `base64`
  ///
  /// Does not regenerate keys if they already exist
  static Future<void> _generateKeyPair() async {
    if (UserPreferences.privateKey.isNotEmpty) return;

    final keyPair = await _rsaHelper.computeRSAKeyPair(
      _rsaHelper.getSecureRandom(),
    );

    String publicKey = _rsaHelper.encodePublicKeyToPemPKCS1(
      keyPair.publicKey as dynamic,
    );
    Uint8List publicKeyBytes = utf8.encode(publicKey);
    UserPreferences.publicKey = base64Encode(publicKeyBytes);

    String privateKey = _rsaHelper.encodePrivateKeyToPemPKCS1(
      keyPair.privateKey as dynamic,
    );
    Uint8List privateKeyBytes = utf8.encode(privateKey);
    UserPreferences.privateKey = base64Encode(privateKeyBytes);
  }

  /// Returns `true` if [encrypted] uses the legacy v3.0.0 AES-CBC format.
  static bool isLegacyCiphertext(String encrypted) {
    return encrypted.isNotEmpty && !encrypted.startsWith(gcmFieldPrefix);
  }

  /// Encrypts [plaintext] using AES-256-GCM with a fresh 12-byte random nonce.
  ///
  /// Returns `'v2:<base64(nonce + ciphertext + mac)>'`.
  /// Optional [keyBase64] overrides [UserPreferences.aesKey] (used in migrations/tests).
  static Future<String> encryptPassword(
    String plaintext, {
    String? keyBase64,
  }) async {
    final String resolvedKey = keyBase64 ?? UserPreferences.aesKey;
    final crypto.SecretKey secretKey = crypto.SecretKey(
      base64Decode(resolvedKey),
    );
    final crypto.SecretBox box = await _aesGcm.encrypt(
      utf8.encode(plaintext),
      secretKey: secretKey,
    );
    return '$gcmFieldPrefix${base64Encode(box.concatenation())}';
  }

  /// Decrypts [encrypted] using AES-256-GCM (`v2:` prefix) or legacy AES-CBC.
  ///
  /// Optional [keyBase64] overrides [UserPreferences.aesKey] (used in migrations/tests).
  static Future<String> decryptPassword(
    String encrypted, {
    String? keyBase64,
  }) async {
    final String resolvedKey = keyBase64 ?? UserPreferences.aesKey;
    if (encrypted.startsWith(gcmFieldPrefix)) {
      final Uint8List combined = base64Decode(
        encrypted.substring(gcmFieldPrefix.length),
      );
      final crypto.SecretBox box = crypto.SecretBox.fromConcatenation(
        combined,
        nonceLength: _gcmNonceLength,
        macLength: _gcmMacLength,
      );
      final crypto.SecretKey secretKey = crypto.SecretKey(
        base64Decode(resolvedKey),
      );
      final List<int> plainBytes = await _aesGcm.decrypt(
        box,
        secretKey: secretKey,
      );
      return utf8.decode(plainBytes);
    }

    return _decryptLegacyCbc(encrypted, resolvedKey);
  }

  /// Decrypts legacy v3.0.0 `base64(16B iv + AES-CBC ciphertext)` field values.
  static String _decryptLegacyCbc(String encrypted, String keyBase64) {
    final encrypt.Key key = encrypt.Key.fromBase64(keyBase64);
    final encrypt.Encrypter encrypter = encrypt.Encrypter(
      encrypt.AES(key, mode: encrypt.AESMode.cbc),
    );

    final Uint8List encryptedBytes = base64Decode(encrypted);
    final encrypt.IV iv = encrypt.IV(encryptedBytes.sublist(0, 16));
    final String encryptedData = base64Encode(encryptedBytes.sublist(16));

    return encrypter.decrypt64(encryptedData, iv: iv);
  }

  /// Encrypts the file data using AES encryption,
  /// but encrypts the AES Key using RSA Encryption
  ///
  /// Cannot encrypt the data using RSA due to size limitations
  ///
  /// The AES Key, IV, and Data are stored in json format,
  /// then encoded in base64 format
  ///
  /// Random AES Key and IV are used
  static String encryptFile(String data, String publicKey) {
    final encrypt.Key aesKey = encrypt.Key.fromSecureRandom(32);
    final encrypt.IV iv = encrypt.IV.fromSecureRandom(16);

    final encrypt.Encrypter encrypter = encrypt.Encrypter(encrypt.AES(
      aesKey,
      mode: encrypt.AESMode.cbc,
    ));

    final encrypt.Encrypted encrypted = encrypter.encrypt(data, iv: iv);

    Uint8List publicKeyBytes = base64Decode(publicKey);
    final String encryptedAesKey = rsa.encrypt(
      aesKey.base64,
      _rsaHelper.parsePublicKeyFromPem(utf8.decode(publicKeyBytes)),
    );

    final String encryptedData = jsonEncode({
      "key": encryptedAesKey,
      "iv": iv.base64,
      "data": encrypted.base64,
    });

    final Uint8List encryptedBytes = utf8.encode(encryptedData);

    return base64Encode(encryptedBytes);
  }

  /// Decodes the base64 data back to json then
  /// decrypts the encrypted AES Key using RSA
  /// (uses the device private key to decrypt, if no private key is provided),
  /// then decrypts the encrypted data using AES
  static String decryptFile(String data, String? privateKey) {
    final Uint8List encryptedDataBytes = base64Decode(data);
    final String encryptedData = utf8.decode(encryptedDataBytes);

    final Map jsonData = json.decode(encryptedData);

    Uint8List privateKeyBytes = base64Decode(privateKey ?? UserPreferences.privateKey);
    final String aesKey64 = rsa.decrypt(
      jsonData["key"],
      _rsaHelper.parsePrivateKeyFromPem(utf8.decode(privateKeyBytes)),
    );

    final encrypt.Key aesKey = encrypt.Key.fromBase64(aesKey64);
    final encrypt.IV iv = encrypt.IV.fromBase64(jsonData["iv"]);

    final encrypt.Encrypter encrypter = encrypt.Encrypter(encrypt.AES(
      aesKey,
      mode: encrypt.AESMode.cbc,
    ));

    return encrypter.decrypt64(jsonData["data"], iv: iv);
  }
}
