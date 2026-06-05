/// Enrutador inicial de BunkerFile.
/// Decide qué pantalla mostrar al abrir la app:
/// - Sin cuenta registrada → LoginScreen
/// - Cuenta con método biométrico → BiometricScreen
/// - Cuenta con PIN → PinAuthScreen (verify)
/// - Cuenta sin método configurado → SecuritySetupScreen

import 'package:flutter/material.dart';

import 'user_service.dart';
import 'login_screen.dart';
import 'biometric_screen.dart';
import 'pin_auth_screen.dart';
import 'security_setup_screen.dart';

class SplashRouter extends StatefulWidget {
  const SplashRouter({super.key});

  @override
  State<SplashRouter> createState() => _SplashRouterState();
}

class _SplashRouterState extends State<SplashRouter>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) => _route());
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _route() async {
    // Pequeña pausa para mostrar el splash
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;

    final isRegistered = await UserService.isRegistered();
    if (!mounted) return;

    if (!isRegistered) {
      _push(const LoginScreen());
      return;
    }

    final method = await UserService.getSecurityMethod();
    if (!mounted) return;

    Widget nextScreen;
    if (method == 'biometric') {
      nextScreen = const BiometricScreen();
    } else if (method == 'pin') {
      nextScreen = const PinAuthScreen(mode: PinScreenMode.verify);
    } else {
      // Cuenta registrada pero sin método configurado (edge case)
      nextScreen = const SecuritySetupScreen();
    }
    _push(nextScreen);
  }

  void _push(Widget screen) {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => screen,
        transitionDuration: const Duration(milliseconds: 500),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0D0D),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ScaleTransition(
              scale: _pulseAnim,
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF0A84FF), Color(0xFF5E5CE6)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0A84FF).withOpacity(0.4),
                      blurRadius: 24,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Image.asset(
                    'assets/images/bunker_logo.png',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.security_rounded,
                      size: 52,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),
            const Text(
              'BunkerFile',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 40),
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                color: Color(0xFF0A84FF),
                strokeWidth: 2.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
