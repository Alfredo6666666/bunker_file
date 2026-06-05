/// Pantalla de la bóveda privada de BunkerFile.
/// Muestra los archivos cifrados. El usuario selecciona archivos
/// desde el explorador con "Ocultar" — no ingresa rutas manualmente.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart' as fp;

import '../private/vault_service.dart';
import '../private/encryption_service.dart';
import '../auth/biometric_service.dart';
import '../shared/theme/app_theme.dart';
import '../shared/utils/file_utils.dart';
import '../shared/utils/dialog_utils.dart';

/// Pantalla principal de la bóveda privada cifrada.
class PrivateVaultScreen extends StatefulWidget {
  const PrivateVaultScreen({super.key});

  @override
  State<PrivateVaultScreen> createState() => _PrivateVaultScreenState();
}

class _PrivateVaultScreenState extends State<PrivateVaultScreen>
    with SingleTickerProviderStateMixin {
  late VaultService _vaultService;
  late EncryptionService _encryptionService;
  late BiometricService _biometricService;

  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  final Set<String> _selectedItems = {};
  bool get _isSelectionMode => _selectedItems.isNotEmpty;
  bool _vaultInitialized = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _animController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _vaultService = context.read<VaultService>();
    _encryptionService = context.read<EncryptionService>();
    _biometricService = context.read<BiometricService>();
    // Guard: solo inicializar una vez para evitar crashes por re-inicializaciones.
    if (!_vaultInitialized) {
      _vaultInitialized = true;
      _vaultService.initialize();
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  /// Pide autenticación antes de operaciones sensibles.
  Future<bool> _requestAuth() async {
    final hasBiometrics = await _biometricService.hasEnrolledBiometrics();
    if (hasBiometrics) {
      final result = await _biometricService.authenticate();
      if (result == BiometricResult.success) return true;
    }
    if (!mounted) return false;
    final password = await DialogUtils.showTextInput(
      context,
      title: 'Confirmar acceso',
      hint: 'Contraseña de la bóveda',
      obscureText: true,
    );
    if (password == null || password.isEmpty) return false;
    return await _encryptionService.verifyPassword(password);
  }

  /// Selecciona archivo(s) con file_picker y los oculta en la bóveda.
  Future<void> _pickAndHideFiles() async {
    final authenticated = await _requestAuth();
    if (!authenticated || !mounted) {
      if (mounted) DialogUtils.showError(context, 'Autenticación fallida');
      return;
    }

    // Seleccionar archivos con file_picker
    final result = await fp.FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: fp.FileType.any,
    );

    if (result == null || result.files.isEmpty || !mounted) return;

    _showProgressDialog('Cifrando y ocultando archivos...');

    int success = 0;
    int failed = 0;

    for (final file in result.files) {
      if (file.path == null) continue;
      final importResult = await _vaultService.importFile(
        file.path!,
        deleteOriginal: true, // Eliminar original → archivo queda oculto
      );
      if (importResult.success) {
        success++;
      } else {
        failed++;
      }
    }

    if (mounted) Navigator.of(context).pop(); // Cerrar progress dialog

    if (mounted) {
      if (success > 0) {
        DialogUtils.showSuccess(
          context,
          '$success archivo(s) ocultado(s) en la bóveda.',
        );
      }
      if (failed > 0) {
        DialogUtils.showError(
          context,
          '$failed archivo(s) no pudieron ocultarse.',
        );
      }
    }
  }

  /// Exporta un archivo de la bóveda.
  Future<void> _exportFile(VaultFileMetadata metadata) async {
    final authenticated = await _requestAuth();
    if (!authenticated || !mounted) {
      if (mounted) DialogUtils.showError(context, 'Autenticación fallida');
      return;
    }

    // Seleccionar carpeta destino
    final destDir = await fp.FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Seleccionar carpeta de destino',
    );
    if (destDir == null || !mounted) return;

    _showProgressDialog('Descifrando archivo...');

    final result = await _vaultService.exportFile(metadata, destDir);

    if (mounted) Navigator.of(context).pop();

    if (mounted) {
      if (result.success) {
        DialogUtils.showSuccess(context, result.message);
      } else {
        DialogUtils.showError(context, result.message);
      }
    }
  }

  /// Elimina un archivo de la bóveda.
  Future<void> _deleteFile(VaultFileMetadata metadata) async {
    final confirmFirst = await DialogUtils.showConfirmation(
      context,
      title: 'Eliminar de la bóveda',
      message:
          '¿Eliminar permanentemente "${metadata.originalName}" de la bóveda?\n\nEsta acción NO se puede deshacer.',
      confirmText: 'Continuar',
      isDangerous: true,
    );
    if (!confirmFirst || !mounted) return;

    final confirmFinal = await DialogUtils.showConfirmation(
      context,
      title: '⚠️ Confirmación final',
      message: 'El archivo cifrado será eliminado permanentemente. ¿Continuar?',
      confirmText: 'Eliminar',
      isDangerous: true,
    );
    if (!confirmFinal || !mounted) return;

    final authenticated = await _requestAuth();
    if (!authenticated || !mounted) {
      if (mounted) DialogUtils.showError(context, 'Autenticación fallida');
      return;
    }

    final result = await _vaultService.deleteFile(metadata);
    if (mounted) {
      if (result.success) {
        DialogUtils.showSuccess(context, result.message);
        setState(() => _selectedItems.remove(metadata.encryptedFileName));
      } else {
        DialogUtils.showError(context, result.message);
      }
    }
  }

  void _showProgressDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Row(
          children: [
            const CircularProgressIndicator(
                color: AppTheme.primary, strokeWidth: 3),
            const SizedBox(width: 20),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Colors.white, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: _buildAppBar(),
      body: FadeTransition(
        opacity: _fadeAnim,
        child: Column(
          children: [
            _buildVaultBanner(),
            Expanded(child: _buildFileList()),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    if (_isSelectionMode) {
      return AppBar(
        backgroundColor: AppTheme.secondary.withOpacity(0.15),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: AppTheme.secondary),
          onPressed: () => setState(() => _selectedItems.clear()),
        ),
        title: Text(
          '${_selectedItems.length} seleccionado(s)',
          style: const TextStyle(color: AppTheme.secondary),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.error),
            onPressed: () async {
              for (final fileName in _selectedItems.toList()) {
                final metadata = _vaultService.files.firstWhere(
                  (f) => f.encryptedFileName == fileName,
                  orElse: () => throw Exception('No encontrado'),
                );
                await _deleteFile(metadata);
              }
            },
          ),
        ],
      );
    }

    return AppBar(
      backgroundColor: AppTheme.background,
      title: const Text('Bóveda Privada'),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh_rounded),
          tooltip: 'Actualizar',
          onPressed: () => _vaultService.refresh(),
        ),
      ],
    );
  }

  Widget _buildVaultBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.secondary.withOpacity(0.18),
            AppTheme.primary.withOpacity(0.10),
          ],
        ),
        border: const Border(
          bottom: BorderSide(color: AppTheme.divider, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppTheme.secondary.withOpacity(0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.shield_rounded,
                color: AppTheme.secondary, size: 16),
          ),
          const SizedBox(width: 10),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'BÓVEDA PRIVADA',
                style: TextStyle(
                  color: AppTheme.secondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              Text(
                'Cifrado AES-256 · Los archivos originales son eliminados',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const Spacer(),
          Consumer<VaultService>(
            builder: (ctx, vs, _) => Text(
              '${vs.files.length} archivo(s)',
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFileList() {
    return Consumer<VaultService>(
      builder: (ctx, vs, _) {
        if (vs.loading) {
          return const Center(
            child: CircularProgressIndicator(
                color: AppTheme.secondary, strokeWidth: 3),
          );
        }
        if (vs.files.isEmpty) return _buildEmptyState();

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          itemCount: vs.files.length,
          itemBuilder: (ctx, index) => _buildVaultFileItem(vs.files[index]),
        );
      },
    );
  }

  Widget _buildVaultFileItem(VaultFileMetadata metadata) {
    final isSelected = _selectedItems.contains(metadata.encryptedFileName);
    final fileType =
        FileUtils.getFileType(metadata.originalExtension, metadata.mimeType);
    final iconColor = FileUtils.getFileColor(fileType);
    final icon = FileUtils.getFileIcon(fileType);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected
            ? AppTheme.secondary.withOpacity(0.15)
            : AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSelected
              ? AppTheme.secondary.withOpacity(0.4)
              : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _isSelectionMode
              ? () => setState(() {
                    if (isSelected) {
                      _selectedItems.remove(metadata.encryptedFileName);
                    } else {
                      _selectedItems.add(metadata.encryptedFileName);
                    }
                  })
              : null,
          onLongPress: () =>
              setState(() => _selectedItems.add(metadata.encryptedFileName)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                // Ícono con candado
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: iconColor.withOpacity(0.15),
                      ),
                      child: Icon(icon, color: iconColor, size: 26),
                    ),
                    Positioned(
                      right: -4,
                      bottom: -4,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: AppTheme.secondary,
                          shape: BoxShape.circle,
                          border:
                              Border.all(color: AppTheme.surface, width: 2),
                        ),
                        child: const Icon(Icons.lock_rounded,
                            size: 9, color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),

                // Info del archivo
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        metadata.originalName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Text(
                            FileUtils.formatFileSize(metadata.originalSize),
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.4),
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            ' · ',
                            style: TextStyle(
                                color: Colors.white.withOpacity(0.25),
                                fontSize: 12),
                          ),
                          Expanded(
                            child: Text(
                              'Oculto ${FileUtils.formatDate(metadata.importDate)}',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.4),
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Menú de acciones
                if (!_isSelectionMode)
                  PopupMenuButton<_VaultAction>(
                    icon: Icon(Icons.more_vert_rounded,
                        color: Colors.white.withOpacity(0.3), size: 20),
                    onSelected: (action) {
                      switch (action) {
                        case _VaultAction.export:
                          _exportFile(metadata);
                        case _VaultAction.delete:
                          _deleteFile(metadata);
                      }
                    },
                    itemBuilder: (ctx) => [
                      PopupMenuItem(
                        value: _VaultAction.export,
                        child: Row(
                          children: [
                            const Icon(Icons.lock_open_rounded,
                                color: AppTheme.primary, size: 20),
                            const SizedBox(width: 12),
                            const Text('Restaurar archivo',
                                style: TextStyle(color: Colors.white)),
                          ],
                        ),
                      ),
                      const PopupMenuDivider(),
                      PopupMenuItem(
                        value: _VaultAction.delete,
                        child: Row(
                          children: [
                            const Icon(Icons.delete_forever_rounded,
                                color: AppTheme.error, size: 20),
                            const SizedBox(width: 12),
                            const Text('Eliminar permanentemente',
                                style: TextStyle(color: AppTheme.error)),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.secondary.withOpacity(0.2),
                  AppTheme.primary.withOpacity(0.15),
                ],
              ),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.lock_rounded,
              size: 48,
              color: AppTheme.secondary,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Tu bóveda está vacía',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Toca "Ocultar archivos" para seleccionar\narchivos y cifrarlos con AES-256.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withOpacity(0.5),
              fontSize: 15,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.secondary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.secondary.withOpacity(0.3)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.info_outline_rounded,
                    color: AppTheme.secondary, size: 16),
                SizedBox(width: 8),
                Text(
                  'El archivo original se elimina al ocultarlo',
                  style: TextStyle(
                    color: AppTheme.secondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _VaultAction { export, delete }
