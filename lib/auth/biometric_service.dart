/// Servicio de autenticación biométrica.
/// Envuelve el paquete local_auth para gestionar huella dactilar
/// e identificación facial en Android.

import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Resultado posible de la autenticación biométrica.
enum BiometricResult {
  /// Autenticación exitosa
  success,
  /// Autenticación fallida (biométrico no coincide)
  failed,
  /// No hay biométricos registrados en el dispositivo
  notEnrolled,
  /// El dispositivo no soporta biometría
  notAvailable,
  /// Se alcanzó el límite de intentos fallidos
  tooManyAttempts,
  /// El usuario canceló la autenticación
  cancelled,
  /// Error genérico
  error,
}

/// Servicio singleton para gestionar la autenticación biométrica.
class BiometricService {
  final LocalAuthentication _auth = LocalAuthentication();

  /// Número máximo de intentos fallidos antes de cerrar la app.
  static const int maxFailedAttempts = 3;

  /// Contador de intentos fallidos consecutivos.
  int _failedAttempts = 0;

  /// Verifica si el dispositivo soporta biometría.
  ///
  /// Retorna [true] si el hardware biométrico está disponible.
  Future<bool> isDeviceSupported() async {
    try {
      return await _auth.isDeviceSupported();
    } catch (e) {
      return false;
    }
  }

  /// Verifica si el usuario tiene biométricos registrados en el dispositivo.
  ///
  /// Retorna [true] si hay al menos un biométrico enrolado.
  Future<bool> hasEnrolledBiometrics() async {
    try {
      final bool canCheckBiometrics = await _auth.canCheckBiometrics;
      if (!canCheckBiometrics) return false;

      final List<BiometricType> availableBiometrics =
          await _auth.getAvailableBiometrics();
      return availableBiometrics.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  /// Obtiene los tipos de biometría disponibles en el dispositivo.
  ///
  /// Retorna una lista de [BiometricType] disponibles.
  Future<List<BiometricType>> getAvailableBiometrics() async {
    try {
      return await _auth.getAvailableBiometrics();
    } catch (e) {
      return [];
    }
  }

  /// Intenta autenticar al usuario con biometría.
  ///
  /// Retorna un [BiometricResult] indicando el resultado de la autenticación.
  /// Incrementa el contador de intentos fallidos automáticamente.
  Future<BiometricResult> authenticate() async {
    // Verificar si se excedió el límite de intentos
    if (_failedAttempts >= maxFailedAttempts) {
      return BiometricResult.tooManyAttempts;
    }

    try {
      // Verificar disponibilidad del dispositivo
      final bool isSupported = await isDeviceSupported();
      if (!isSupported) {
        return BiometricResult.notAvailable;
      }

      // Verificar si hay biométricos registrados
      final bool hasEnrolled = await hasEnrolledBiometrics();
      if (!hasEnrolled) {
        return BiometricResult.notEnrolled;
      }

      // Intentar autenticación
      final bool authenticated = await _auth.authenticate(
        localizedReason:
            'Usa tu huella dactilar o reconocimiento facial para acceder a FileVault Explorer',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
          sensitiveTransaction: true,
          useErrorDialogs: true,
        ),
      );

      if (authenticated) {
        // Resetear contador de fallos en caso de éxito
        _failedAttempts = 0;
        return BiometricResult.success;
      } else {
        _failedAttempts++;
        return BiometricResult.failed;
      }
    } on PlatformException catch (e) {
      // Manejar errores específicos de la plataforma usando códigos de string
      // Constantes de local_auth: notEnrolled, notAvailable, lockedOut, permanentlyLockedOut
      switch (e.code) {
        case 'NotEnrolled':
        case 'notEnrolled':
        case 'PasscodeNotSet':
        case 'passcodeNotSet':
          return BiometricResult.notEnrolled;
        case 'NotAvailable':
        case 'notAvailable':
          return BiometricResult.notAvailable;
        case 'LockedOut':
        case 'lockedOut':
        case 'PermanentlyLockedOut':
        case 'permanentlyLockedOut':
          _failedAttempts = maxFailedAttempts;
          return BiometricResult.tooManyAttempts;
        default:
          if (e.code == 'UserCancel' || e.code == 'SystemCancel' ||
              e.code == 'authenticationFailed') {
            return BiometricResult.cancelled;
          }
          _failedAttempts++;
          return BiometricResult.error;
      }
    } catch (e) {
      _failedAttempts++;
      return BiometricResult.error;
    }
  }

  /// Obtiene el número de intentos fallidos consecutivos actuales.
  int get failedAttempts => _failedAttempts;

  /// Obtiene los intentos restantes antes de cerrar la app.
  int get remainingAttempts => maxFailedAttempts - _failedAttempts;

  /// Resetea el contador de intentos fallidos.
  void resetFailedAttempts() {
    _failedAttempts = 0;
  }

  /// Cancela cualquier autenticación en progreso.
  Future<void> cancelAuthentication() async {
    try {
      await _auth.stopAuthentication();
    } catch (e) {
      // Ignorar errores al cancelar
    }
  }
}
