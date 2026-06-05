/// Pantalla de inicio de sesión y registro de BunkerFile.
/// Se muestra solo la primera vez (o si no hay cuenta registrada).
/// Diseño premium oscuro con glassmorphism y animaciones suaves.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'user_service.dart';
import '../permissions/permission_screen.dart';
import '../explorer/file_explorer_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  // Tabs: 0 = Crear cuenta, 1 = Iniciar sesión
  int _currentTab = 0;
  bool _loading = false;
  String? _errorMessage;

  // Controladores
  final _registerEmailCtrl = TextEditingController();
  final _registerPasswordCtrl = TextEditingController();
  final _registerConfirmCtrl = TextEditingController();
  final _loginEmailCtrl = TextEditingController();
  final _loginPasswordCtrl = TextEditingController();

  // Visibilidad de contraseñas
  bool _showRegPassword = false;
  bool _showRegConfirm = false;
  bool _showLoginPassword = false;

  // Focus nodes
  final _regEmailFocus = FocusNode();
  final _regPasswordFocus = FocusNode();
  final _regConfirmFocus = FocusNode();
  final _loginEmailFocus = FocusNode();
  final _loginPasswordFocus = FocusNode();

  late AnimationController _fadeController;
  late Animation<double> _fadeAnim;
  late AnimationController _errorController;
  late Animation<double> _errorAnim;

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _fadeController.forward();

    _errorController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _errorAnim =
        CurvedAnimation(parent: _errorController, curve: Curves.easeOut);

    // Verificar si ya existe cuenta para mostrar login por defecto
    _checkExistingAccount();
  }

  Future<void> _checkExistingAccount() async {
    final isRegistered = await UserService.isRegistered();
    if (mounted && isRegistered) {
      setState(() => _currentTab = 1);
    }
  }

  @override
  void dispose() {
    _registerEmailCtrl.dispose();
    _registerPasswordCtrl.dispose();
    _registerConfirmCtrl.dispose();
    _loginEmailCtrl.dispose();
    _loginPasswordCtrl.dispose();
    _regEmailFocus.dispose();
    _regPasswordFocus.dispose();
    _regConfirmFocus.dispose();
    _loginEmailFocus.dispose();
    _loginPasswordFocus.dispose();
    _fadeController.dispose();
    _errorController.dispose();
    super.dispose();
  }

  void _showError(String msg) {
    setState(() => _errorMessage = msg);
    _errorController.forward(from: 0);
    HapticFeedback.lightImpact();
  }

  void _clearError() {
    setState(() => _errorMessage = null);
    _errorController.reverse();
  }

  bool _validateEmail(String email) {
    final re = RegExp(r'^[\w\.-]+@[\w\.-]+\.\w{2,}$');
    return re.hasMatch(email.trim());
  }

  Future<void> _onRegister() async {
    _clearError();
    final email = _registerEmailCtrl.text.trim();
    final password = _registerPasswordCtrl.text;
    final confirm = _registerConfirmCtrl.text;

    if (email.isEmpty || password.isEmpty || confirm.isEmpty) {
      _showError('Completa todos los campos');
      return;
    }
    if (!_validateEmail(email)) {
      _showError('Ingresa un email válido');
      return;
    }
    if (password.length < 6) {
      _showError('La contraseña debe tener al menos 6 caracteres');
      return;
    }
    if (password != confirm) {
      _showError('Las contraseñas no coinciden');
      return;
    }

    setState(() => _loading = true);
    final result = await UserService.register(email, password);
    if (!mounted) return;
    setState(() => _loading = false);

    switch (result) {
      case RegisterResult.success:
        // Registro exitoso → pantalla de permisos
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const PermissionScreen()),
        );
      case RegisterResult.alreadyExists:
        _showError('Ya existe una cuenta. Inicia sesión.');
        setState(() => _currentTab = 1);
      case RegisterResult.error:
        _showError('Error al crear la cuenta. Intenta de nuevo.');
    }
  }

  Future<void> _onLogin() async {
    _clearError();
    final email = _loginEmailCtrl.text.trim();
    final password = _loginPasswordCtrl.text;

    if (email.isEmpty || password.isEmpty) {
      _showError('Completa todos los campos');
      return;
    }

    setState(() => _loading = true);
    final success = await UserService.login(email, password);
    if (!mounted) return;
    setState(() => _loading = false);

    if (success) {
      // Login exitoso → verificar si ya tiene seguridad configurada
      final method = await UserService.getSecurityMethod();
      if (!mounted) return;
      if (method != null) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const FileExplorerScreen()),
        );
      } else {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const PermissionScreen()),
        );
      }
    } else {
      final isRegistered = await UserService.isRegistered();
      if (!mounted) return;
      if (!isRegistered) {
        _showError('No existe ninguna cuenta. Crea una primero.');
        setState(() => _currentTab = 0);
      } else {
        _showError('Correo o contraseña incorrectos');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080810),
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          // Fondo animado con destellos
          _buildBackground(),
          // Contenido principal
          SafeArea(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  children: [
                    const SizedBox(height: 48),
                    _buildLogo(),
                    const SizedBox(height: 40),
                    _buildTabSelector(),
                    const SizedBox(height: 28),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.05),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      ),
                      child: _currentTab == 0
                          ? _buildRegisterForm()
                          : _buildLoginForm(),
                    ),
                    const SizedBox(height: 16),
                    if (_errorMessage != null) _buildError(),
                    const SizedBox(height: 16),
                    _buildSubmitButton(),
                    const SizedBox(height: 32),
                    _buildSecurityNote(),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackground() {
    return Positioned.fill(
      child: CustomPaint(
        painter: _BackgroundPainter(),
      ),
    );
  }

  Widget _buildLogo() {
    return Column(
      children: [
        Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0A84FF), Color(0xFF5E5CE6)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0A84FF).withOpacity(0.5),
                blurRadius: 28,
                spreadRadius: 2,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.asset(
              'assets/images/bunker_logo.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.security_rounded,
                size: 48,
                color: Colors.white,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'BunkerFile',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Tu almacenamiento privado y seguro',
          style: TextStyle(
            fontSize: 14,
            color: Colors.white.withOpacity(0.45),
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }

  Widget _buildTabSelector() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C2E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withOpacity(0.07),
        ),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          _buildTabItem(0, 'Crear cuenta', Icons.person_add_rounded),
          _buildTabItem(1, 'Iniciar sesión', Icons.login_rounded),
        ],
      ),
    );
  }

  Widget _buildTabItem(int index, String label, IconData icon) {
    final isSelected = _currentTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _currentTab = index;
            _clearError();
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF0A84FF) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: const Color(0xFF0A84FF).withOpacity(0.35),
                      blurRadius: 12,
                      spreadRadius: 1,
                    )
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: isSelected
                    ? Colors.white
                    : Colors.white.withOpacity(0.45),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: isSelected
                      ? Colors.white
                      : Colors.white.withOpacity(0.45),
                  fontSize: 13,
                  fontWeight:
                      isSelected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRegisterForm() {
    return Column(
      key: const ValueKey('register'),
      children: [
        _buildField(
          controller: _registerEmailCtrl,
          focusNode: _regEmailFocus,
          label: 'Correo electrónico',
          icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
          onSubmit: () => _regPasswordFocus.requestFocus(),
        ),
        const SizedBox(height: 14),
        _buildField(
          controller: _registerPasswordCtrl,
          focusNode: _regPasswordFocus,
          label: 'Contraseña',
          icon: Icons.lock_outline_rounded,
          obscureText: !_showRegPassword,
          suffixIcon: IconButton(
            icon: Icon(
              _showRegPassword
                  ? Icons.visibility_off_rounded
                  : Icons.visibility_rounded,
              color: Colors.white38,
              size: 20,
            ),
            onPressed: () =>
                setState(() => _showRegPassword = !_showRegPassword),
          ),
          onSubmit: () => _regConfirmFocus.requestFocus(),
        ),
        const SizedBox(height: 14),
        _buildField(
          controller: _registerConfirmCtrl,
          focusNode: _regConfirmFocus,
          label: 'Confirmar contraseña',
          icon: Icons.lock_outline_rounded,
          obscureText: !_showRegConfirm,
          suffixIcon: IconButton(
            icon: Icon(
              _showRegConfirm
                  ? Icons.visibility_off_rounded
                  : Icons.visibility_rounded,
              color: Colors.white38,
              size: 20,
            ),
            onPressed: () =>
                setState(() => _showRegConfirm = !_showRegConfirm),
          ),
          textInputAction: TextInputAction.done,
          onSubmit: () => _onRegister(),
        ),
      ],
    );
  }

  Widget _buildLoginForm() {
    return Column(
      key: const ValueKey('login'),
      children: [
        _buildField(
          controller: _loginEmailCtrl,
          focusNode: _loginEmailFocus,
          label: 'Correo electrónico',
          icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
          onSubmit: () => _loginPasswordFocus.requestFocus(),
        ),
        const SizedBox(height: 14),
        _buildField(
          controller: _loginPasswordCtrl,
          focusNode: _loginPasswordFocus,
          label: 'Contraseña',
          icon: Icons.lock_outline_rounded,
          obscureText: !_showLoginPassword,
          suffixIcon: IconButton(
            icon: Icon(
              _showLoginPassword
                  ? Icons.visibility_off_rounded
                  : Icons.visibility_rounded,
              color: Colors.white38,
              size: 20,
            ),
            onPressed: () =>
                setState(() => _showLoginPassword = !_showLoginPassword),
          ),
          textInputAction: TextInputAction.done,
          onSubmit: () => _onLogin(),
        ),
      ],
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String label,
    required IconData icon,
    bool obscureText = false,
    TextInputType keyboardType = TextInputType.text,
    Widget? suffixIcon,
    TextInputAction textInputAction = TextInputAction.next,
    VoidCallback? onSubmit,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C2E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        obscureText: obscureText,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        style: const TextStyle(color: Colors.white, fontSize: 15),
        onSubmitted: (_) => onSubmit?.call(),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(
            color: Colors.white.withOpacity(0.4),
            fontSize: 14,
          ),
          prefixIcon: Icon(icon, color: Colors.white30, size: 20),
          suffixIcon: suffixIcon,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          floatingLabelBehavior: FloatingLabelBehavior.never,
        ),
      ),
    );
  }

  Widget _buildError() {
    return FadeTransition(
      opacity: _errorAnim,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFF453A).withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: const Color(0xFFFF453A).withOpacity(0.3),
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: Color(0xFFFF453A),
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _errorMessage!,
                style: const TextStyle(
                  color: Color(0xFFFF453A),
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmitButton() {
    final isRegister = _currentTab == 0;
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0A84FF), Color(0xFF5E5CE6)],
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0A84FF).withOpacity(0.4),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _loading ? null : (isRegister ? _onRegister : _onLogin),
            child: Center(
              child: _loading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isRegister
                              ? Icons.person_add_rounded
                              : Icons.login_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          isRegister ? 'Crear mi cuenta' : 'Entrar',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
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

  Widget _buildSecurityNote() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.shield_outlined,
          size: 14,
          color: Colors.white.withOpacity(0.2),
        ),
        const SizedBox(width: 6),
        Text(
          'Tu cuenta se guarda solo en este dispositivo',
          style: TextStyle(
            fontSize: 12,
            color: Colors.white.withOpacity(0.2),
          ),
        ),
      ],
    );
  }
}

/// Pintor del fondo oscuro con destellos de color.
class _BackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    // Destello azul arriba-derecha
    paint.color = const Color(0xFF0A84FF).withOpacity(0.06);
    canvas.drawCircle(
      Offset(size.width * 0.85, size.height * 0.1),
      size.width * 0.55,
      paint,
    );

    // Destello morado abajo-izquierda
    paint.color = const Color(0xFF5E5CE6).withOpacity(0.06);
    canvas.drawCircle(
      Offset(size.width * 0.1, size.height * 0.85),
      size.width * 0.55,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
