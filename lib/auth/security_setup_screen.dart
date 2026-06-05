/// Pantalla de configuración de seguridad — primera vez.
/// El usuario elige entre Huella dactilar o PIN propio.
/// Solo se muestra una vez, después del flujo de permisos.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'user_service.dart';
import 'biometric_service.dart';
import 'biometric_screen.dart';
import 'pin_auth_screen.dart';

class SecuritySetupScreen extends StatefulWidget {
  const SecuritySetupScreen({super.key});

  @override
  State<SecuritySetupScreen> createState() => _SecuritySetupScreenState();
}

class _SecuritySetupScreenState extends State<SecuritySetupScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeAnim =
        CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.15),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));

    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _onBiometricChosen() async {
    setState(() => _loading = true);
    final biometricService = context.read<BiometricService>();
    final hasEnrolled = await biometricService.hasEnrolledBiometrics();

    if (!mounted) return;
    setState(() => _loading = false);

    if (!hasEnrolled) {
      _showNoFingerprintDialog();
      return;
    }

    // Guardar método y navegar a BiometricScreen para primer auth
    await UserService.setSecurityMethod('biometric');
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const BiometricScreen()),
    );
  }

  void _onPinChosen() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => const PinAuthScreen(mode: PinScreenMode.create),
      ),
    );
  }

  void _showNoFingerprintDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Sin huella dactilar',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Tu dispositivo no tiene huellas dactilares registradas.\n'
          'Ve a Configuración del sistema > Seguridad para agregarlas, '
          'o elige el PIN como método de seguridad.',
          style: TextStyle(
            color: Colors.white.withOpacity(0.7),
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Usar PIN', style: TextStyle(color: Color(0xFF0A84FF))),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080810),
      body: Stack(
        children: [
          _buildBackground(),
          SafeArea(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: SlideTransition(
                position: _slideAnim,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 48),
                      _buildHeader(),
                      const SizedBox(height: 48),
                      _buildBiometricCard(),
                      const SizedBox(height: 16),
                      _buildPinCard(),
                      const Spacer(),
                      _buildNote(),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_loading)
            Container(
              color: Colors.black45,
              child: const Center(
                child: CircularProgressIndicator(color: Color(0xFF0A84FF)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBackground() {
    return Positioned.fill(
      child: CustomPaint(painter: _BgPainter()),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              colors: [Color(0xFF0A84FF), Color(0xFF5E5CE6)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0A84FF).withOpacity(0.4),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: const Icon(Icons.shield_rounded, color: Colors.white, size: 28),
        ),
        const SizedBox(height: 20),
        const Text(
          'Elige tu seguridad',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Selecciona cómo deseas proteger el acceso a BunkerFile.',
          style: TextStyle(
            fontSize: 15,
            color: Colors.white.withOpacity(0.5),
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildBiometricCard() {
    return _SecurityOptionCard(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF0A84FF), Color(0xFF00C2FF)],
      ),
      icon: Icons.fingerprint_rounded,
      title: 'Huella dactilar',
      subtitle: 'Acceso rápido y seguro con tu huella biométrica',
      badge: 'Recomendado',
      onTap: _onBiometricChosen,
      features: const [
        '✦  Acceso en menos de 1 segundo',
        '✦  Cifrado biométrico del dispositivo',
        '✦  No almacena tu huella en la app',
      ],
    );
  }

  Widget _buildPinCard() {
    return _SecurityOptionCard(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF5E5CE6), Color(0xFF9D5CE6)],
      ),
      icon: Icons.dialpad_rounded,
      title: 'PIN numérico',
      subtitle: 'Crea un código PIN de 6 dígitos',
      onTap: _onPinChosen,
      features: const [
        '✦  PIN de 6 dígitos de tu elección',
        '✦  Almacenado con cifrado SHA-256',
        '✦  Funciona sin biometría',
      ],
    );
  }

  Widget _buildNote() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded,
              color: Colors.white.withOpacity(0.3), size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Podrás cambiar tu método de seguridad en Configuración.',
              style: TextStyle(
                color: Colors.white.withOpacity(0.3),
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SecurityOptionCard extends StatefulWidget {
  final LinearGradient gradient;
  final IconData icon;
  final String title;
  final String subtitle;
  final String? badge;
  final VoidCallback onTap;
  final List<String> features;

  const _SecurityOptionCard({
    required this.gradient,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.badge,
    required this.onTap,
    required this.features,
  });

  @override
  State<_SecurityOptionCard> createState() => _SecurityOptionCardState();
}

class _SecurityOptionCardState extends State<_SecurityOptionCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: widget.gradient.begin,
              end: widget.gradient.end,
              colors: widget.gradient.colors
                  .map((c) => c.withOpacity(0.15))
                  .toList(),
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: widget.gradient.colors.first.withOpacity(0.35),
              width: 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: widget.gradient,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: widget.gradient.colors.first.withOpacity(0.45),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(widget.icon, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              widget.title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (widget.badge != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF30D158).withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color:
                                        const Color(0xFF30D158).withOpacity(0.4),
                                  ),
                                ),
                                child: const Text(
                                  'Recomendado',
                                  style: TextStyle(
                                    color: Color(0xFF30D158),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.subtitle,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.55),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: Colors.white.withOpacity(0.35),
                    size: 16,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ...widget.features.map((f) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      f,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.5),
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  )),
            ],
          ),
        ),
      ),
    );
  }
}

class _BgPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    paint.color = const Color(0xFF5E5CE6).withOpacity(0.06);
    canvas.drawCircle(
        Offset(size.width, size.height * 0.3), size.width * 0.6, paint);
    paint.color = const Color(0xFF0A84FF).withOpacity(0.05);
    canvas.drawCircle(Offset(0, size.height * 0.7), size.width * 0.5, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
