/// Servicio de gestión de cuentas de usuario locales.
/// Usa SharedPreferences para máxima compatibilidad con todos los ROMs Android.
/// Las contraseñas se almacenan como hash SHA-256 (nunca en texto plano).

import 'dart:convert';
import 'package:crypto/crypto.dart' show sha256;
import 'package:shared_preferences/shared_preferences.dart';

/// Resultado de la operación de registro.
enum RegisterResult { success, alreadyExists, error }

/// Servicio estático para gestionar la cuenta de usuario local.
class UserService {
  // Claves de SharedPreferences
  static const _emailKey = 'bunkerfile_user_email';
  static const _passwordKey = 'bunkerfile_user_password';
  static const _securityMethodKey = 'bunkerfile_security_method';
  static const _pinKey = 'bunkerfile_user_pin';

  /// Verifica si existe una cuenta registrada en este dispositivo.
  static Future<bool> isRegistered() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final email = prefs.getString(_emailKey);
      return email != null && email.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Registra una nueva cuenta local.
  static Future<RegisterResult> register(
      String email, String password) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = prefs.getString(_emailKey);
      if (existing != null && existing.isNotEmpty) {
        return RegisterResult.alreadyExists;
      }
      final hashedPw = _hashPassword(password);
      await prefs.setString(_emailKey, email.toLowerCase().trim());
      await prefs.setString(_passwordKey, hashedPw);
      return RegisterResult.success;
    } catch (_) {
      return RegisterResult.error;
    }
  }

  /// Verifica las credenciales de inicio de sesión.
  static Future<bool> login(String email, String password) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final storedEmail = prefs.getString(_emailKey);
      final storedPw = prefs.getString(_passwordKey);
      if (storedEmail == null || storedPw == null) return false;
      if (storedEmail != email.toLowerCase().trim()) return false;
      final hashedPw = _hashPassword(password);
      return hashedPw == storedPw;
    } catch (_) {
      return false;
    }
  }

  /// Obtiene el método de seguridad configurado: 'biometric', 'pin', o null.
  static Future<String?> getSecurityMethod() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_securityMethodKey);
    } catch (_) {
      return null;
    }
  }

  /// Guarda el método de seguridad elegido ('biometric' o 'pin').
  static Future<void> setSecurityMethod(String method) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_securityMethodKey, method);
    } catch (_) {}
  }

  /// Obtiene el email del usuario registrado.
  static Future<String?> getEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_emailKey);
    } catch (_) {
      return null;
    }
  }

  /// Guarda el PIN del usuario (hash SHA-256).
  static Future<void> savePin(String pin) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_pinKey, _hashPassword(pin));
    } catch (_) {}
  }

  /// Verifica el PIN del usuario.
  static Future<bool> verifyPin(String pin) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_pinKey);
      if (stored == null) return false;
      return _hashPassword(pin) == stored;
    } catch (_) {
      return false;
    }
  }

  /// Borra todos los datos de la sesión (para logout).
  static Future<void> clearSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_emailKey);
      await prefs.remove(_passwordKey);
      await prefs.remove(_securityMethodKey);
      await prefs.remove(_pinKey);
    } catch (_) {}
  }

  /// Hash SHA-256 con salt para la contraseña.
  static String _hashPassword(String password) {
    final bytes = utf8.encode(password + 'bunkerfile_user_salt_v1_2024');
    return sha256.convert(bytes).toString();
  }
}
