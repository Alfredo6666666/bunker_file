/// Widget de elemento de archivo — BunkerFile.
/// Diferencia claramente archivos de carpetas visualmente.
/// Incluye acciones de portapapeles (copiar/cortar) y ocultar en bóveda.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../explorer/file_service.dart';
import '../explorer/file_operations_service.dart';
import '../explorer/clipboard_service.dart';
import '../private/private_auth_screen.dart';
import '../shared/utils/file_utils.dart';
import '../shared/utils/dialog_utils.dart';
import '../shared/theme/app_theme.dart';

/// Widget que representa un ítem del explorador de archivos.
class FileItemWidget extends StatelessWidget {
  final FileItem item;
  final bool isSelected;
  final bool isSelectionMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool isGridView;
  final VoidCallback? onDeleted;
  final Function(String)? onRenamed;

  const FileItemWidget({
    super.key,
    required this.item,
    required this.isSelected,
    required this.isSelectionMode,
    this.onTap,
    this.onLongPress,
    this.isGridView = false,
    this.onDeleted,
    this.onRenamed,
  });

  Color get _iconColor => item.isDirectory
      ? _folderColor
      : FileUtils.getFileColor(item.fileType);

  IconData get _icon =>
      item.isDirectory ? Icons.folder_rounded : FileUtils.getFileIcon(item.fileType);

  /// Color diferenciado para carpetas (más cálido/llamativo).
  Color get _folderColor => const Color(0xFFFF9F0A);

  @override
  Widget build(BuildContext context) {
    return isGridView ? _buildGridItem(context) : _buildListItem(context);
  }

  // ── Vista Lista ────────────────────────────────────────────────────────────

  Widget _buildListItem(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: isSelected
            ? (item.isDirectory
                ? _folderColor.withOpacity(0.12)
                : AppTheme.primary.withOpacity(0.12))
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: isSelected
            ? Border.all(
                color: item.isDirectory
                    ? _folderColor.withOpacity(0.4)
                    : AppTheme.primary.withOpacity(0.4),
                width: 1,
              )
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                // Checkbox o ícono
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: isSelectionMode
                      ? Checkbox(
                          key: const ValueKey('checkbox'),
                          value: isSelected,
                          onChanged: (_) => onTap?.call(),
                          activeColor: item.isDirectory
                              ? _folderColor
                              : AppTheme.primary,
                        )
                      : _buildFileIcon(size: 40),
                ),
                const SizedBox(width: 14),

                // Información
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: item.isDirectory
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (item.isDirectory)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: _folderColor.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'CARPETA',
                                style: TextStyle(
                                  color: _folderColor,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            )
                          else
                            Text(
                              FileUtils.formatFileSize(item.size),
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
                              FileUtils.formatDate(item.lastModified),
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

                // Chevron para carpetas, menú para archivos
                if (!isSelectionMode)
                  item.isDirectory
                      ? Icon(
                          Icons.chevron_right_rounded,
                          color: _folderColor.withOpacity(0.5),
                          size: 20,
                        )
                      : _buildContextMenuButton(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Vista Cuadrícula ───────────────────────────────────────────────────────

  Widget _buildGridItem(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: isSelected
            ? (item.isDirectory
                ? _folderColor.withOpacity(0.15)
                : AppTheme.primary.withOpacity(0.15))
            : AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSelected
              ? (item.isDirectory
                  ? _folderColor.withOpacity(0.5)
                  : AppTheme.primary.withOpacity(0.5))
              : item.isDirectory
                  ? _folderColor.withOpacity(0.15)
                  : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  children: [
                    _buildFileIcon(size: item.isDirectory ? 52 : 44),
                    if (isSelectionMode)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected
                                ? (item.isDirectory
                                    ? _folderColor
                                    : AppTheme.primary)
                                : AppTheme.surfaceHighest,
                            border:
                                Border.all(color: Colors.white, width: 2),
                          ),
                          child: isSelected
                              ? const Icon(Icons.check,
                                  color: Colors.white, size: 12)
                              : null,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  item.name,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: item.isDirectory
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
                if (!item.isDirectory) ...[
                  const SizedBox(height: 3),
                  Text(
                    FileUtils.formatFileSize(item.size),
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.4),
                      fontSize: 10,
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 3),
                  Text(
                    'Carpeta',
                    style: TextStyle(
                      color: _folderColor.withOpacity(0.7),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Ícono ──────────────────────────────────────────────────────────────────

  Widget _buildFileIcon({double size = 40}) {
    if (item.isDirectory) {
      // Carpeta: diseño especial más grande y cálido
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.22),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              _folderColor.withOpacity(0.3),
              _folderColor.withOpacity(0.15),
            ],
          ),
          border: Border.all(
            color: _folderColor.withOpacity(0.35),
            width: 1.5,
          ),
        ),
        child: Icon(
          Icons.folder_rounded,
          color: _folderColor,
          size: size * 0.56,
        ),
      );
    }

    // Archivo: fondo de color según tipo
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.22),
        color: _iconColor.withOpacity(0.13),
      ),
      child: Icon(
        _icon,
        color: _iconColor,
        size: size * 0.54,
      ),
    );
  }

  // ── Menú Contextual ────────────────────────────────────────────────────────

  Widget _buildContextMenuButton(BuildContext context) {
    return PopupMenuButton<_FileAction>(
      icon: Icon(
        Icons.more_vert_rounded,
        color: Colors.white.withOpacity(0.3),
        size: 20,
      ),
      onSelected: (action) => _handleAction(context, action),
      itemBuilder: (ctx) => [
        if (!item.isDirectory)
          _buildMenuItem(_FileAction.open, Icons.open_in_new_rounded, 'Abrir'),
        _buildMenuItem(_FileAction.rename, Icons.edit_rounded, 'Renombrar'),
        _buildMenuItem(_FileAction.copy, Icons.copy_rounded, 'Copiar'),
        _buildMenuItem(
            _FileAction.cut, Icons.content_cut_rounded, 'Cortar'),
        if (!item.isDirectory)
          _buildMenuItem(
              _FileAction.share, Icons.share_rounded, 'Compartir'),
        if (!item.isDirectory)
          _buildMenuItem(
            _FileAction.hideInVault,
            Icons.lock_rounded,
            'Ocultar en bóveda',
            color: const Color(0xFF5E5CE6),
          ),
        _buildMenuItem(
            _FileAction.properties, Icons.info_outline_rounded, 'Propiedades'),
        const PopupMenuDivider(),
        _buildMenuItem(
          _FileAction.delete,
          Icons.delete_outline_rounded,
          'Eliminar',
          color: AppTheme.error,
        ),
      ],
    );
  }

  PopupMenuItem<_FileAction> _buildMenuItem(
    _FileAction action,
    IconData icon,
    String label, {
    Color? color,
  }) {
    final itemColor = color ?? Colors.white;
    return PopupMenuItem<_FileAction>(
      value: action,
      child: Row(
        children: [
          Icon(icon, color: itemColor, size: 20),
          const SizedBox(width: 12),
          Text(label, style: TextStyle(color: itemColor, fontSize: 14)),
        ],
      ),
    );
  }

  Future<void> _handleAction(BuildContext context, _FileAction action) async {
    final ops = context.read<FileOperationsService>();
    final clipboard = context.read<ClipboardService>();

    switch (action) {
      case _FileAction.open:
        final result = await ops.openFile(item.fullPath);
        if (!result.success && context.mounted) {
          DialogUtils.showError(context, result.message);
        }

      case _FileAction.rename:
        final newName = await DialogUtils.showTextInput(
          context,
          title: 'Renombrar',
          hint: 'Nuevo nombre',
          initialValue: item.name,
          validator: (value) {
            if (value == null || value.isEmpty) return 'El nombre no puede estar vacío';
            if (value.contains('/')) return 'Nombre inválido';
            return null;
          },
        );
        if (newName != null && newName != item.name && context.mounted) {
          final result = await ops.rename(item.fullPath, newName);
          if (context.mounted) {
            if (result.success) {
              onRenamed?.call(newName);
              DialogUtils.showSuccess(context, 'Renombrado exitosamente');
            } else {
              DialogUtils.showError(context, result.message);
            }
          }
        }

      case _FileAction.copy:
        clipboard.copy([
          ClipboardEntry(
            path: item.fullPath,
            name: item.name,
            isDirectory: item.isDirectory,
            operation: ClipboardOperation.copy,
          )
        ]);
        if (context.mounted) {
          DialogUtils.showSuccess(context, '"${item.name}" copiado al portapapeles');
        }

      case _FileAction.cut:
        clipboard.cut([
          ClipboardEntry(
            path: item.fullPath,
            name: item.name,
            isDirectory: item.isDirectory,
            operation: ClipboardOperation.cut,
          )
        ]);
        if (context.mounted) {
          DialogUtils.showSuccess(context, '"${item.name}" cortado. Ve a la carpeta destino y pega.');
        }

      case _FileAction.delete:
        final confirm = await DialogUtils.showConfirmation(
          context,
          title: 'Eliminar',
          message: '¿Eliminar "${item.name}"?',
          confirmText: 'Eliminar',
          isDangerous: true,
        );
        if (confirm && context.mounted) {
          final result = await ops.delete(item.fullPath);
          if (context.mounted) {
            if (result.success) {
              onDeleted?.call();
              DialogUtils.showSuccess(context, result.message);
            } else {
              DialogUtils.showError(context, result.message);
            }
          }
        }

      case _FileAction.share:
        final result = await ops.shareFile(item.fullPath);
        if (!result.success && context.mounted) {
          DialogUtils.showError(context, result.message);
        }

      case _FileAction.hideInVault:
        // Ocultar archivo en la bóveda: requiere autenticación
        if (!context.mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PrivateAuthScreen(filesToHide: [item.fullPath]),
          ),
        ).then((_) => onDeleted?.call());

      case _FileAction.properties:
        _showProperties(context);
    }
  }

  void _showProperties(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: AppTheme.textTertiary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                _buildFileIcon(size: 52),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        item.isDirectory
                            ? 'Carpeta'
                            : FileUtils.getFileTypeName(item.fileType),
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.5),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Divider(color: AppTheme.divider),
            const SizedBox(height: 16),
            _buildPropertyRow('Ruta', item.fullPath),
            _buildPropertyRow(
              'Tamaño',
              item.isDirectory
                  ? '—'
                  : FileUtils.formatFileSize(item.size),
            ),
            _buildPropertyRow(
                'Modificado', FileUtils.formatDate(item.lastModified)),
            if (!item.isDirectory && item.extension.isNotEmpty)
              _buildPropertyRow('Extensión', '.${item.extension}'),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildPropertyRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white.withOpacity(0.4),
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _FileAction {
  open,
  rename,
  copy,
  cut,
  share,
  hideInVault,
  properties,
  delete,
}
