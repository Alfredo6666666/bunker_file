/// Servicio de cifrado para la bóveda privada.
/// AES-256-CBC con PBKDF2. Todas las operaciones pesadas corren en
/// isolates de fondo (compute()) para NUNCA bloquear el hilo de UI.
/// El almacenamiento de claves usa SharedPreferences (confiable en todos los ROMs).

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:pointycastle/export.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shared/constants/app_constants.dart';

// ─── Funciones top-level para compute() ──────────────────────────────────────
// DEBEN ser top-level (fuera de clase) para ejecutarse en un isolate separado.

/// Deriva clave PBKDF2 en un isolate de fondo.
Uint8List _runPbkdf2(Map<String, dynamic> args) {
  final pw = args['password'] as Uint8List;
  final salt = args['salt'] as Uint8List;
  final iters = args['iterations'] as int;
  final len = args['keyLength'] as int;

  final params = Pbkdf2Parameters(salt, iters, len);
  final derivator = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64));
  derivator.init(params);
  return derivator.process(pw);
}

/// Cifra datos con AES-256-CBC en un isolate de fondo.
Uint8List _runAesEncrypt(Map<String, dynamic> args) {
  final data = args['data'] as Uint8List;
  final keyBytes = args['key'] as Uint8List;
  final ivBytes = args['iv'] as Uint8List;

  final encrypter = Encrypter(AES(Key(keyBytes), mode: AESMode.cbc));
  return Uint8List.fromList(
    encrypter.encryptBytes(data, iv: IV(ivBytes)).bytes,
  );
}

/// Descifra datos con AES-256-CBC en un isolate de fondo.
Uint8List _runAesDecrypt(Map<String, dynamic> args) {
  final data = args['data'] as Uint8List;
  final keyBytes = args['key'] as Uint8List;
  final ivBytes = args['iv'] as Uint8List;

  final encrypter = Encrypter(AES(Key(keyBytes), mode: AESMode.cbc));
  return Uint8List.fromList(
    encrypter.decryptBytes(Encrypted(data), iv: IV(ivBytes)),
  );
}
// ─────────────────────────────────────────────────────────────────────────────

/// Resultado del proceso de cifrado.
class EncryptionResult {
  final Uint8List encryptedData;
  final Uint8List iv;
  const EncryptionResult({required this.encryptedData, required this.iv});
}

/// Servicio de cifrado AES-256-CBC con PBKDF2 — sin bloqueos de UI.
class EncryptionService {
  // Claves de SharedPreferences (reemplaza flutter_secure_storage)
  static const _kSalt = 'bf_enc_salt_v2';
  static const _kKey = 'bf_enc_key_v2';
  static const _kPwHash = 'bf_enc_pwhash_v2';

  final Random _random = Random.secure();

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  // ── Gestión de clave ──────────────────────────────────────────────────────

  /// Verifica si la bóveda tiene contraseña configurada.
  Future<bool> hasVaultPassword() async {
    try {
      final prefs = await _prefs;
      final hash = prefs.getString(_kPwHash);
      return hash != null && hash.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Configura la contraseña de la bóveda por primera vez.
  Future<bool> setupVaultPassword(String password) async {
    try {
      final salt = _randomBytes(32);
      final pwBytes = Uint8List.fromList(utf8.encode(password));

      // PBKDF2 en background → no bloquea UI
      final derivedKey = await compute(_runPbkdf2, {
        'password': pwBytes,
        'salt': salt,
        'iterations': AppConstants.pbkdf2Iterations,
        'keyLength': AppConstants.aesKeyLength,
      });

      // Hash de verificación (salt invertido) en background
      final hashSalt = Uint8List.fromList(salt.map((b) => b ^ 0xFF).toList());
      final pwHash = await compute(_runPbkdf2, {
        'password': pwBytes,
        'salt': hashSalt,
        'iterations': AppConstants.pbkdf2Iterations ~/ 2,
        'keyLength': 32,
      });

      final prefs = await _prefs;
      await prefs.setString(_kSalt, base64Encode(salt));
      await prefs.setString(_kKey, base64Encode(derivedKey));
      await prefs.setString(_kPwHash, base64Encode(pwHash));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Verifica si la contraseña ingresada es correcta.
  Future<bool> verifyPassword(String password) async {
    try {
      final prefs = await _prefs;
      final saltB64 = prefs.getString(_kSalt);
      final storedHashB64 = prefs.getString(_kPwHash);
      if (saltB64 == null || storedHashB64 == null) return false;

      final salt = base64Decode(saltB64);
      final storedHash = base64Decode(storedHashB64);
      final pwBytes = Uint8List.fromList(utf8.encode(password));
      final hashSalt = Uint8List.fromList(salt.map((b) => b ^ 0xFF).toList());

      final inputHash = await compute(_runPbkdf2, {
        'password': pwBytes,
        'salt': hashSalt,
        'iterations': AppConstants.pbkdf2Iterations ~/ 2,
        'keyLength': 32,
      });

      return _constantTimeEquals(inputHash, storedHash);
    } catch (_) {
      return false;
    }
  }

  Future<Uint8List?> _getDerivedKey() async {
    try {
      final prefs = await _prefs;
      final keyB64 = prefs.getString(_kKey);
      if (keyB64 == null || keyB64.isEmpty) return null;
      return base64Decode(keyB64);
    } catch (_) {
      return null;
    }
  }

  // ── Operaciones de cifrado ────────────────────────────────────────────────

  /// Cifra datos en un isolate de fondo. No bloquea UI.
  Future<EncryptionResult?> encryptData(Uint8List plainData) async {
    try {
      final keyBytes = await _getDerivedKey();
      if (keyBytes == null) return null;

      final ivBytes = _randomBytes(AppConstants.aesIvLength);

      final encrypted = await compute(_runAesEncrypt, {
        'data': plainData,
        'key': keyBytes,
        'iv': ivBytes,
      });

      return EncryptionResult(encryptedData: encrypted, iv: ivBytes);
    } catch (_) {
      return null;
    }
  }

  /// Descifra datos en un isolate de fondo. No bloquea UI.
  Future<Uint8List?> decryptData(Uint8List encryptedData, Uint8List ivBytes) async {
    try {
      final keyBytes = await _getDerivedKey();
      if (keyBytes == null) return null;

      return await compute(_runAesDecrypt, {
        'data': encryptedData,
        'key': keyBytes,
        'iv': ivBytes,
      });
    } catch (_) {
      return null;
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  Uint8List _randomBytes(int length) {
    final bytes = Uint8List(length);
    for (int i = 0; i < length; i++) {
      bytes[i] = _random.nextInt(256);
    }
    return bytes;
  }

  bool _constantTimeEquals(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    int result = 0;
    for (int i = 0; i < a.length; i++) {
      result |= a[i] ^ b[i];
    }
    return result == 0;
  }
}
