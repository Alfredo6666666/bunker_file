/// Pantalla de autenticación de BunkerFile.
/// Primero intenta biometría; si no está disponible/registrada,
/// redirige al PIN interno de la app (nunca cierra la app).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'biometric_service.dart';
import 'pin_auth_screen.dart';
import '../explorer/file_explorer_screen.dart';

/// Pantalla de autenticación con tema oscuro.
class BiometricScreen extends StatefulWidget {
  const BiometricScreen({super.key});

  @override
  State<BiometricScreen> createState() => _BiometricScreenState();
}

class _BiometricScreenState extends State<BiometricScreen>
    with SingleTickerProviderStateMixin {
  late BiometricService _biometricService;

  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<double> _scaleAnim;
  late Animation<Offset> _slideAnim;

  _AuthState _state = _AuthState.idle;
  String _message = 'Verificando seguridad...';
  bool _initialAuthAttempted = false;

  @override
  void initState() {
    super.initState();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );

    _scaleAnim = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.elasticOut),
    );

    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    ));

    _animController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _biometricService = context.read<BiometricService>();

    if (!_initialAuthAttempted) {
      _initialAuthAttempted = true;
      Future.delayed(
        const Duration(milliseconds: 600),
        _attemptAuthentication,
      );
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  /// Intenta autenticar: biometría primero, luego PIN si no hay biometría.
  Future<void> _attemptAuthentication() async {
    if (!mounted) return;

    setState(() {
      _state = _AuthState.authenticating;
      _message = 'Verificando identidad...';
    });

    // Verificar si hay biometría disponible
    final hasEnrolled = await _biometricService.hasEnrolledBiometrics();

    if (hasEnrolled) {
      // Usar biometría
      final result = await _biometricService.authenticate();
      if (!mounted) return;
      await _handleBiometricResult(result);
    } else {
      // No hay biometría → redirigir al flujo PIN
      if (!mounted) return;
      await _navigateToPinFlow();
    }
  }

  Future<void> _handleBiometricResult(BiometricResult result) async {
    switch (result) {
      case BiometricResult.success:
        setState(() {
          _state = _AuthState.success;
          _message = '¡Acceso concedido!';
        });
        await Future.delayed(const Duration(milliseconds: 700));
        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const FileExplorerScreen()),
          );
        }

      case BiometricResult.notEnrolled:
      case BiometricResult.notAvailable:
        // Sin biometría → PIN interno (NUNCA cerrar la app)
        await _navigateToPinFlow();

      case BiometricResult.tooManyAttempts:
        setState(() {
          _state = _AuthState.blocked;
          _message =
              'Demasiados intentos fallidos.\nLa aplicación se cerrará por seguridad.';
        });
        await Future.delayed(const Duration(seconds: 3));
        if (mounted) exit(0);

      case BiometricResult.cancelled:
        setState(() {
          _state = _AuthState.idle;
          _message =
              'Autenticación cancelada. Toca el botón para intentar de nuevo.';
        });

      case BiometricResult.failed:
        final int remaining = _biometricService.remainingAttempts;
        setState(() {
          _state = _AuthState.failed;
          _message = remaining <= 0
              ? 'Demasiados intentos fallidos.'
              : 'Autenticación fallida.\nIntentos restantes: $remaining';
        });

        if (remaining <= 0) {
          await Future.delayed(const Duration(seconds: 3));
          if (mounted) exit(0);
        } else {
          await Future.delayed(const Duration(seconds: 2));
          if (mounted) {
            setState(() {
              _state = _AuthState.idle;
              _message =
                  'Toca el botón para intentar de nuevo ($remaining restantes)';
            });
          }
        }

      case BiometricResult.error:
        // En caso de error también intentar PIN
        await _navigateToPinFlow();
    }
  }

  /// Navega al flujo de PIN (crear si es la primera vez, verificar si ya existe).
  Future<void> _navigateToPinFlow() async {
    if (!mounted) return;
    final hasPinAlready = await PinAuthScreen.hasPinSet();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => PinAuthScreen(
          mode: hasPinAlready ? PinScreenMode.verify : PinScreenMode.create,
        ),
      ),
    );
  }

  Widget _buildStatusIcon() {
    switch (_state) {
      case _AuthState.authenticating:
        return const SizedBox(
          width: 80,
          height: 80,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: Color(0xFF0A84FF),
          ),
        );

      case _AuthState.success:
        return Container(
          width: 80,
          height: 80,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0xFF30D158),
          ),
          child: const Icon(Icons.check_rounded, color: Colors.white, size: 48),
        );

      case _AuthState.failed:
        return Container(
          width: 80,
          height: 80,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0xFFFF453A),
          ),
          child:
              const Icon(Icons.close_rounded, color: Colors.white, size: 48),
        );

      case _AuthState.blocked:
        return Container(
          width: 80,
          height: 80,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0xFFFF9F0A),
          ),
          child:
              const Icon(Icons.warning_rounded, color: Colors.white, size: 48),
        );

      case _AuthState.idle:
        return Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0A84FF), Color(0xFF5E5CE6)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0A84FF).withOpacity(0.4),
                blurRadius: 20,
                spreadRadius: 2,
              ),
            ],
          ),
          child: const Icon(Icons.fingerprint, color: Colors.white, size: 48),
        );
    }
  }

  Widget _buildAuthButton() {
    final bool canAuthenticate =
        _state == _AuthState.idle || _state == _AuthState.failed;

    return AnimatedOpacity(
      opacity: canAuthenticate ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 300),
      child: Container(
        width: double.infinity,
        height: 56,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: const LinearGradient(
            colors: [Color(0xFF0A84FF), Color(0xFF5E5CE6)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0A84FF).withOpacity(0.4),
              blurRadius: 15,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: canAuthenticate ? _attemptAuthentication : null,
            child: const Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.fingerprint, color: Colors.white, size: 22),
                  SizedBox(width: 10),
                  Text(
                    'Autenticar con biometría',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0D0D),
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: SlideTransition(
            position: _slideAnim,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                children: [
                  const Spacer(flex: 2),

                  // Logo y nombre
                  ScaleTransition(
                    scale: _scaleAnim,
                    child: Column(
                      children: [
                        Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: Image.asset(
                              'assets/images/bunker_logo.png',
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(24),
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFF1C1C2E),
                                      Color(0xFF2C2C3E)
                                    ],
                                  ),
                                  border: Border.all(
                                    color:
                                        Color(0xFF0A84FF).withOpacity(0.3),
                                    width: 1.5,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.security_rounded,
                                  size: 52,
                                  color: Color(0xFF0A84FF),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'BunkerFile',
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Almacenamiento privado y seguro',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.white.withOpacity(0.5),
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(flex: 2),

                  // Icono de estado
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 400),
                    transitionBuilder: (child, anim) => ScaleTransition(
                      scale: anim,
                      child: child,
                    ),
                    child: _buildStatusIcon(),
                  ),

                  const SizedBox(height: 28),

                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: Text(
                      _message,
                      key: ValueKey(_message),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: _state == _AuthState.failed ||
                                _state == _AuthState.blocked
                            ? const Color(0xFFFF453A)
                            : _state == _AuthState.success
                                ? const Color(0xFF30D158)
                                : Colors.white.withOpacity(0.7),
                        height: 1.5,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),

                  if (_state != _AuthState.blocked)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(3, (index) {
                          final bool isUsed =
                              index < _biometricService.failedAttempts;
                          return Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isUsed
                                  ? const Color(0xFFFF453A)
                                  : Colors.white.withOpacity(0.2),
                            ),
                          );
                        }),
                      ),
                    ),

                  const Spacer(flex: 3),

                  _buildAuthButton(),

                  const SizedBox(height: 16),

                  Text(
                    'Tus archivos están protegidos con cifrado AES-256',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withOpacity(0.3),
                    ),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _AuthState {
  idle,
  authenticating,
  success,
  failed,
  blocked,
}
