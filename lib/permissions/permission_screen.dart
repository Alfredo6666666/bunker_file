/// Pantalla de solicitud de permisos.
/// Se muestra después del registro si faltan permisos.
/// Explica claramente qué permisos se necesitan y por qué.

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:provider/provider.dart';

import 'permission_service.dart';
import '../auth/security_setup_screen.dart';

/// Pantalla que gestiona la solicitud de permisos necesarios para la app.
class PermissionScreen extends StatefulWidget {
  const PermissionScreen({super.key});

  @override
  State<PermissionScreen> createState() => _PermissionScreenState();
}

class _PermissionScreenState extends State<PermissionScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late PermissionService _permissionService;
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  /// Estado actual de la verificación de permisos
  bool _checking = true;
  bool _requesting = false;
  bool _hasPermanentlyDenied = false;
  PermissionCheckResult? _checkResult;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _animController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _permissionService = context.read<PermissionService>();
    _checkPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _animController.dispose();
    super.dispose();
  }

  /// Auto-verifica permisos cuando el usuario regresa de la configuración del sistema.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_checking) {
      _checkPermissions();
    }
  }

  /// Verifica el estado actual de los permisos.
  Future<void> _checkPermissions() async {
    setState(() => _checking = true);

    final result = await _permissionService.checkPermissions();

    if (!mounted) return;

    if (result.allGranted) {
      // Todos los permisos concedidos, navegar a configuración de seguridad
      _navigateToNextScreen();
      return;
    }

    setState(() {
      _checking = false;
      _checkResult = result;
      _hasPermanentlyDenied = result.permanentlyDeniedPermissions.isNotEmpty;
    });
  }

  /// Solicita los permisos necesarios al usuario.
  Future<void> _requestPermissions() async {
    setState(() => _requesting = true);

    final granted = await _permissionService.requestPermissions();

    if (!mounted) return;

    if (granted) {
      _navigateToNextScreen();
    } else {
      // Verificar de nuevo para actualizar el estado
      await _checkPermissions();
    }

    if (mounted) setState(() => _requesting = false);
  }

  /// Abre la configuración del sistema para permisos denegados permanentemente.
  Future<void> _openSettings() async {
    await ph.openAppSettings();
    // Esperar y verificar de nuevo cuando el usuario regrese
    await Future.delayed(const Duration(seconds: 1));
    if (mounted) await _checkPermissions();
  }

  /// Navega a la pantalla de configuración de seguridad.
  void _navigateToNextScreen() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const SecuritySetupScreen()),
    );
  }

  /// Obtiene el ícono para un tipo de permiso.
  IconData _getPermissionIcon(String iconName) {
    switch (iconName) {
      case 'storage':
        return Icons.storage_rounded;
      case 'folder':
        return Icons.folder_rounded;
      case 'photo':
        return Icons.photo_library_rounded;
      case 'video':
        return Icons.video_library_rounded;
      case 'audio':
        return Icons.library_music_rounded;
      default:
        return Icons.security_rounded;
    }
  }

  /// Construye la tarjeta de un permiso individual.
  Widget _buildPermissionCard(PermissionInfo info, bool isDenied) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDenied
              ? const Color(0xFFFF453A).withOpacity(0.3)
              : const Color(0xFF30D158).withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          // Ícono del permiso
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: isDenied
                  ? const Color(0xFFFF453A).withOpacity(0.1)
                  : const Color(0xFF30D158).withOpacity(0.1),
            ),
            child: Icon(
              _getPermissionIcon(info.iconName),
              color: isDenied
                  ? const Color(0xFFFF453A)
                  : const Color(0xFF30D158),
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          // Información del permiso
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  info.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  info.description,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.5),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          // Indicador de estado
          Icon(
            isDenied ? Icons.cancel_rounded : Icons.check_circle_rounded,
            color: isDenied
                ? const Color(0xFFFF453A)
                : const Color(0xFF30D158),
            size: 22,
          ),
        ],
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
          child: _checking
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(
                        color: Color(0xFF0A84FF),
                        strokeWidth: 3,
                      ),
                      SizedBox(height: 20),
                      Text(
                        'Verificando permisos...',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                )
              : _buildPermissionsContent(),
        ),
      ),
    );
  }

  Widget _buildPermissionsContent() {
    final result = _checkResult;
    if (result == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 40),

          // Encabezado
          const Text(
            'Permisos requeridos',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _hasPermanentlyDenied
                ? 'Algunos permisos fueron denegados permanentemente. Ve a Configuración para habilitarlos.'
                : 'FileVault Explorer necesita los siguientes permisos para funcionar correctamente.',
            style: TextStyle(
              color: Colors.white.withOpacity(0.6),
              fontSize: 15,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 32),

          // Lista de permisos denegados
          if (result.permanentlyDeniedPermissions.isNotEmpty) ...[
            Text(
              'DENEGADOS PERMANENTEMENTE',
              style: TextStyle(
                color: const Color(0xFFFF453A).withOpacity(0.8),
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 12),
            ...result.permanentlyDeniedPermissions
                .map((p) => _buildPermissionCard(p, true)),
            const SizedBox(height: 20),
          ],

          if (result.deniedPermissions.isNotEmpty) ...[
            Text(
              'PERMISOS NECESARIOS',
              style: TextStyle(
                color: Colors.white.withOpacity(0.4),
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 12),
            ...result.deniedPermissions
                .map((p) => _buildPermissionCard(p, true)),
          ],

          const Spacer(),

          // Nota importante sobre el permiso de gestión
          if (_hasPermanentlyDenied)
            Container(
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: const Color(0xFFFF9F0A).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFFF9F0A).withOpacity(0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: Color(0xFFFF9F0A),
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Abre Configuración > Aplicaciones > FileVault Explorer > Permisos',
                      style: TextStyle(
                        color: const Color(0xFFFF9F0A).withOpacity(0.9),
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Botón principal
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: _requesting
                  ? null
                  : _hasPermanentlyDenied
                      ? _openSettings
                      : _requestPermissions,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0A84FF),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              child: _requesting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : Text(
                      _hasPermanentlyDenied
                          ? 'Abrir Configuración del Sistema'
                          : 'Otorgar Permisos',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),

          const SizedBox(height: 16),

          // Botón secundario para verificar de nuevo
          Center(
            child: TextButton(
              onPressed: _checkPermissions,
              child: Text(
                'Verificar de nuevo',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.5),
                  fontSize: 14,
                ),
              ),
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
