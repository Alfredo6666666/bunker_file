/// Pantalla de autenticación para acceder a la bóveda privada.
/// En el primer uso: solicita crear una contraseña.
/// En accesos posteriores: primero intenta biometría, luego contraseña.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../auth/biometric_service.dart';
import '../private/encryption_service.dart';
import '../private/private_vault_screen.dart';
import '../private/vault_service.dart';
import '../shared/theme/app_theme.dart';
import '../shared/constants/app_constants.dart';

/// Pantalla de autenticación para la bóveda privada.
class PrivateAuthScreen extends StatefulWidget {
  /// Rutas de archivos a ocultar en la bóveda (opcional).
  /// Si se proporciona, los archivos se importan automáticamente tras autenticarse.
  final List<String>? filesToHide;

  const PrivateAuthScreen({super.key, this.filesToHide});

  @override
  State<PrivateAuthScreen> createState() => _PrivateAuthScreenState();
}

class _PrivateAuthScreenState extends State<PrivateAuthScreen>
    with SingleTickerProviderStateMixin {
  late BiometricService _biometricService;
  late EncryptionService _encryptionService;

  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  /// Controladores de los campos de contraseña
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// Modo actual de la pantalla
  _AuthMode _mode = _AuthMode.checking;

  /// Indica si la contraseña está oculta
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  /// Mensaje de error o estado
  String? _errorMessage;

  /// Indica si se está procesando una operación
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic));
    _animController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _biometricService = context.read<BiometricService>();
    _encryptionService = context.read<EncryptionService>();
    _initialize();
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _animController.dispose();
    super.dispose();
  }

  /// Inicializa la pantalla verificando si hay contraseña configurada.
  Future<void> _initialize() async {
    final hasPassword = await _encryptionService.hasVaultPassword();

    if (!mounted) return;

    if (!hasPassword) {
      // Primera vez: solicitar crear contraseña
      setState(() => _mode = _AuthMode.setupPassword);
    } else {
      // Hay contraseña: intentar biometría primero
      setState(() => _mode = _AuthMode.authenticating);
      await _tryBiometricAuth();
    }
  }

  /// Intenta autenticar con biometría.
  Future<void> _tryBiometricAuth() async {
    final hasBiometrics = await _biometricService.hasEnrolledBiometrics();

    if (!hasBiometrics || !mounted) {
      // Sin biometría disponible, ir directo a contraseña
      setState(() => _mode = _AuthMode.enterPassword);
      return;
    }

    final result = await _biometricService.authenticate();

    if (!mounted) return;

    switch (result) {
      case BiometricResult.success:
        _navigateToVault();
      case BiometricResult.cancelled:
        // El usuario canceló la biometría, ofrecer contraseña
        setState(() => _mode = _AuthMode.enterPassword);
      default:
        // Falló la biometría, ofrecer contraseña
        setState(() {
          _mode = _AuthMode.enterPassword;
          _errorMessage = 'Autenticación biométrica fallida. Ingresa tu contraseña.';
        });
    }
  }

  /// Configura la contraseña de la bóveda por primera vez.
  Future<void> _setupPassword() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _processing = true;
      _errorMessage = null;
    });

    final password = _passwordController.text;
    final success = await _encryptionService.setupVaultPassword(password);

    if (!mounted) return;

    if (success) {
      _navigateToVault();
    } else {
      setState(() {
        _processing = false;
        _errorMessage = 'Error al configurar la contraseña. Intenta de nuevo.';
      });
    }
  }

  /// Verifica la contraseña ingresada.
  Future<void> _verifyPassword() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _processing = true;
      _errorMessage = null;
    });

    final isValid = await _encryptionService.verifyPassword(
      _passwordController.text,
    );

    if (!mounted) return;

    if (isValid) {
      _navigateToVault();
    } else {
      setState(() {
        _processing = false;
        _errorMessage = 'Contraseña incorrecta. Intenta de nuevo.';
      });
    }
  }

  /// Navega a la bóveda o importa los archivos si vienen del explorador.
  void _navigateToVault() {
    if (widget.filesToHide != null && widget.filesToHide!.isNotEmpty) {
      // Modo "ocultar archivos": importar y cerrar
      _hideFilesAndClose(widget.filesToHide!);
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const PrivateVaultScreen()),
      );
    }
  }

  /// Importa los archivos a la bóveda y cierra la pantalla.
  Future<void> _hideFilesAndClose(List<String> filePaths) async {
    try {
      final vaultService = context.read<VaultService>();
      await vaultService.initialize();
      
      int successCount = 0;
      int failCount = 0;
      
      for (final filePath in filePaths) {
        final result = await vaultService.importFile(
          filePath,
          deleteOriginal: true,
        );
        if (result.success) {
          successCount++;
        } else {
          failCount++;
        }
      }
      
      if (mounted) {
        if (successCount > 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$successCount archivo(s) oculto(s) en la bóveda'),
              backgroundColor: AppTheme.success,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        if (failCount > 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$failCount archivo(s) fallaron al ocultar'),
              backgroundColor: AppTheme.error,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppTheme.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.of(context).pop();
      }
    }
  }

  /// Valida que la contraseña cumpla los requisitos.
  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'La contraseña no puede estar vacía';
    if (value.length < AppConstants.minPasswordLength) {
      return 'Mínimo ${AppConstants.minPasswordLength} caracteres';
    }
    if (!RegExp(r'[a-zA-Z]').hasMatch(value)) {
      return 'Debe incluir al menos una letra';
    }
    if (!RegExp(r'[0-9]').hasMatch(value)) {
      return 'Debe incluir al menos un número';
    }
    return null;
  }

  /// Valida la confirmación de la contraseña.
  String? _validateConfirmPassword(String? value) {
    if (value != _passwordController.text) {
      return 'Las contraseñas no coinciden';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Bóveda Privada'),
      ),
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: SlideTransition(
            position: _slideAnim,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: _buildContent(),
            ),
          ),
        ),
      ),
    );
  }

  /// Construye el contenido según el modo actual.
  Widget _buildContent() {
    switch (_mode) {
      case _AuthMode.checking:
      case _AuthMode.authenticating:
        return _buildLoadingState();
      case _AuthMode.setupPassword:
        return _buildSetupPasswordForm();
      case _AuthMode.enterPassword:
        return _buildEnterPasswordForm();
    }
  }

  /// Construye el estado de carga/verificación.
  Widget _buildLoadingState() {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.7,
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: AppTheme.primary, strokeWidth: 3),
          SizedBox(height: 20),
          Text(
            'Verificando acceso...',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 15),
          ),
        ],
      ),
    );
  }

  /// Construye el formulario de configuración inicial de contraseña.
  Widget _buildSetupPasswordForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 32),

          // Ícono de bóveda
          Center(
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppTheme.secondary, AppTheme.primary],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.security_rounded, color: Colors.white, size: 44),
            ),
          ),

          const SizedBox(height: 24),
          const Center(
            child: Text(
              'Configura tu bóveda',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Crea una contraseña segura para proteger tu bóveda privada.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withOpacity(0.5),
                fontSize: 15,
                height: 1.5,
              ),
            ),
          ),

          const SizedBox(height: 32),

          // Aviso importante de no recuperación
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.warning.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.warning.withOpacity(0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.warning_amber_rounded,
                    color: AppTheme.warning, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '⚠️ IMPORTANTE: Esta contraseña NO se puede recuperar si la olvidas. '
                    'Los archivos en la bóveda serán inaccesibles sin ella.',
                    style: TextStyle(
                      color: AppTheme.warning.withOpacity(0.9),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Campo de nueva contraseña
          const Text(
            'Contraseña',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            validator: _validatePassword,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Mínimo 8 caracteres (letras y números)',
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                  color: AppTheme.textSecondary,
                  size: 20,
                ),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Campo de confirmación
          const Text(
            'Confirmar contraseña',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _confirmPasswordController,
            obscureText: _obscureConfirm,
            validator: _validateConfirmPassword,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Repite la contraseña',
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirm ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                  color: AppTheme.textSecondary,
                  size: 20,
                ),
                onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
              ),
            ),
          ),

          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              style: const TextStyle(color: AppTheme.error, fontSize: 13),
            ),
          ],

          const SizedBox(height: 32),

          // Botón de crear bóveda
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: _processing ? null : _setupPassword,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.secondary,
              ),
              child: _processing
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2.5),
                    )
                  : const Text(
                      'Crear Bóveda Privada',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
            ),
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }

  /// Construye el formulario de ingreso de contraseña.
  Widget _buildEnterPasswordForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 32),

          // Ícono de candado
          Center(
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppTheme.secondary, AppTheme.primary],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.lock_rounded, color: Colors.white, size: 44),
            ),
          ),

          const SizedBox(height: 24),
          const Center(
            child: Text(
              'Acceder a la Bóveda',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Ingresa tu contraseña para acceder a los archivos protegidos.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withOpacity(0.5),
                fontSize: 15,
                height: 1.5,
              ),
            ),
          ),

          const SizedBox(height: 32),

          // Campo de contraseña
          const Text(
            'Contraseña de la bóveda',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            autofocus: true,
            validator: (v) => v?.isEmpty == true ? 'Ingresa tu contraseña' : null,
            style: const TextStyle(color: Colors.white),
            onFieldSubmitted: (_) => _verifyPassword(),
            decoration: InputDecoration(
              hintText: 'Tu contraseña de la bóveda',
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                  color: AppTheme.textSecondary,
                  size: 20,
                ),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),

          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              style: const TextStyle(color: AppTheme.error, fontSize: 13),
            ),
          ],

          const SizedBox(height: 32),

          // Botón de acceder
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: _processing ? null : _verifyPassword,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.secondary,
              ),
              child: _processing
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2.5),
                    )
                  : const Text(
                      'Acceder a la Bóveda',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
            ),
          ),

          const SizedBox(height: 16),

          // Opción de usar biometría
          Center(
            child: TextButton.icon(
              onPressed: () {
                setState(() => _mode = _AuthMode.authenticating);
                _tryBiometricAuth();
              },
              icon: const Icon(Icons.fingerprint, size: 20),
              label: const Text('Usar biometría en su lugar'),
            ),
          ),

          // Aviso de no recuperación
          const SizedBox(height: 24),
          Center(
            child: Text(
              '¿Olvidaste tu contraseña? Los archivos no son recuperables.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withOpacity(0.25),
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

/// Modos posibles de la pantalla de autenticación de la bóveda.
enum _AuthMode {
  checking,
  authenticating,
  setupPassword,
  enterPassword,
}
