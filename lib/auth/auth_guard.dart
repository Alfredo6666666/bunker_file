/// Guard de autenticación.
/// Widget que protege el acceso a pantallas que requieren autenticación biométrica.
/// Si el usuario no está autenticado, redirige a la pantalla de biometría.

import 'package:flutter/material.dart';

import 'biometric_screen.dart';

/// Widget que actúa como guardia de autenticación.
/// Envuelve el contenido que requiere autenticación.
class AuthGuard extends StatelessWidget {
  /// Widget hijo que se muestra si el usuario está autenticado.
  final Widget child;

  /// Indica si el usuario ya se autenticó exitosamente.
  final bool isAuthenticated;

  const AuthGuard({
    super.key,
    required this.child,
    required this.isAuthenticated,
  });

  @override
  Widget build(BuildContext context) {
    if (!isAuthenticated) {
      // Si no está autenticado, mostrar pantalla de biometría
      return const BiometricScreen();
    }
    // Si está autenticado, mostrar el contenido protegido
    return child;
  }
}
