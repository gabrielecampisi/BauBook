import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

/// Cifra le chiavi API incluse nel backup.
///
/// AES-GCM con chiave derivata (PBKDF2-HMAC-SHA256, 60k iterazioni) da un
/// segreto applicativo fisso + salt casuale per ogni backup. Il file non è
/// leggibile aprendolo con un editor di testo; chi ha l'app, però, può
/// decifrarlo: serve a evitare esposizioni accidentali (cloud, condivisioni),
/// non a difendersi da chi possiede il telefono e l'app.
class AiBackupCrypto {
  static const _secret =
      'BauBook|libretto-digitale|v1|4f1c9a7e2b6d4c58a1f3e0d7b9c2a6f5';
  static const _iterations = 60000;

  static final _aes = AesGcm.with256bits();
  static final _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _iterations,
    bits: 256,
  );

  static Future<Map<String, dynamic>> encrypt(
    Map<String, dynamic> payload,
  ) async {
    final rnd = Random.secure();
    final salt = List<int>.generate(16, (_) => rnd.nextInt(256));
    final key = await _pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(_secret)),
      nonce: salt,
    );
    final box = await _aes.encrypt(
      utf8.encode(jsonEncode(payload)),
      secretKey: key,
    );
    return {
      'v': 1,
      'alg': 'aes-gcm',
      'salt': base64Encode(salt),
      'nonce': base64Encode(box.nonce),
      'mac': base64Encode(box.mac.bytes),
      'data': base64Encode(box.cipherText),
    };
  }

  /// Restituisce null se il blocco non è decifrabile (file danneggiato o di
  /// un'altra versione): in quel caso il ripristino dei soli dati prosegue.
  static Future<Map<String, dynamic>?> decrypt(
    Map<dynamic, dynamic> box,
  ) async {
    try {
      final salt = base64Decode(box['salt'] as String);
      final nonce = base64Decode(box['nonce'] as String);
      final mac = base64Decode(box['mac'] as String);
      final data = base64Decode(box['data'] as String);
      final key = await _pbkdf2.deriveKey(
        secretKey: SecretKey(utf8.encode(_secret)),
        nonce: salt,
      );
      final clear = await _aes.decrypt(
        SecretBox(data, nonce: nonce, mac: Mac(mac)),
        secretKey: key,
      );
      final decoded = jsonDecode(utf8.decode(clear));
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }
}

/// Cifratura dell'intero backup con una password scelta dall'utente.
/// PBKDF2-HMAC-SHA256 (120k iterazioni) + AES-GCM: senza la password il file
/// non è leggibile né ripristinabile.
class BackupCrypto {
  static const iterations = 120000;
  static final _aes = AesGcm.with256bits();
  static final _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: iterations,
    bits: 256,
  );

  static Future<Map<String, dynamic>> encrypt(
    String password,
    Map<String, dynamic> data,
  ) async {
    final rnd = Random.secure();
    final salt = List<int>.generate(16, (_) => rnd.nextInt(256));
    final key = await _pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    final box = await _aes.encrypt(
      utf8.encode(jsonEncode(data)),
      secretKey: key,
    );
    return {
      'app': 'baubook',
      'version': 2,
      'encrypted': true,
      'kdf': 'pbkdf2-sha256',
      'iterations': iterations,
      'salt': base64Encode(salt),
      'nonce': base64Encode(box.nonce),
      'mac': base64Encode(box.mac.bytes),
      'data': base64Encode(box.cipherText),
    };
  }

  /// null con password errata o file danneggiato.
  static Future<Map<String, dynamic>?> decrypt(
    String password,
    Map<dynamic, dynamic> box,
  ) async {
    try {
      final salt = base64Decode(box['salt'] as String);
      final nonce = base64Decode(box['nonce'] as String);
      final mac = base64Decode(box['mac'] as String);
      final data = base64Decode(box['data'] as String);
      final key = await _pbkdf2.deriveKey(
        secretKey: SecretKey(utf8.encode(password)),
        nonce: salt,
      );
      final clear = await _aes.decrypt(
        SecretBox(data, nonce: nonce, mac: Mac(mac)),
        secretKey: key,
      );
      final decoded = jsonDecode(utf8.decode(clear));
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }
}
