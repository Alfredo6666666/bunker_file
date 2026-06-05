import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:path/path.dart' as p;
import '../trash/trash_service.dart';
import '../shared/utils/file_utils.dart';
import '../settings/settings_service.dart';

class TrashScreen extends StatelessWidget {
  const TrashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final trash = context.watch<TrashService>();
    final settings = context.watch<SettingsService>();
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final items = List.of(trash.items)
      ..sort((a, b) => b.deletedAt.compareTo(a.deletedAt));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Papelera'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        elevation: 0,
        actions: [
          if (items.isNotEmpty)
            TextButton(
              onPressed: () => _confirmEmpty(context, trash),
              child: Text(
                'Vaciar',
                style: TextStyle(
                  color: colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
      body: items.isEmpty
          ? _buildEmptyState(context, colorScheme, textTheme)
          : ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              itemCount: items.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _buildInfoCard(context, trash, settings, colorScheme, textTheme);
                }
                final item = items[index - 1];
                return _buildTrashItem(context, item, trash, colorScheme, textTheme);
              },
            ),
    );
  }

  // ── INFO CARD ───────────────────────────────────────────────────────────────

  Widget _buildInfoCard(
    BuildContext context,
    TrashService trash,
    SettingsService settings,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final totalSize = trash.items.fold<int>(0, (sum, i) => sum + i.size);
    final count = trash.items.length;
    final retention = settings.trashRetentionDays;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        color: colorScheme.surfaceVariant.withOpacity(0.5),
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _InfoStat(
                icon: Icons.delete_outline_rounded,
                value: '$count',
                label: count == 1 ? 'archivo' : 'archivos',
                colorScheme: colorScheme,
                textTheme: textTheme,
              ),
              _VerticalDivider(colorScheme: colorScheme),
              _InfoStat(
                icon: Icons.storage_rounded,
                value: FileUtils.formatFileSize(totalSize),
                label: 'en uso',
                colorScheme: colorScheme,
                textTheme: textTheme,
              ),
              _VerticalDivider(colorScheme: colorScheme),
              _InfoStat(
                icon: Icons.timer_outlined,
                value: '$retention días',
                label: 'retención',
                colorScheme: colorScheme,
                textTheme: textTheme,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── TRASH ITEM ──────────────────────────────────────────────────────────────

  Widget _buildTrashItem(
    BuildContext context,
    TrashItem item,
    TrashService trash,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final ext = p.extension(item.name).toLowerCase().replaceFirst('.', '');
    final fileType = FileUtils.getFileType(ext, null);
    final fileIcon = FileUtils.getFileIcon(fileType);
    final fileColor = FileUtils.getFileColor(fileType);
    final progress = item.retentionProgress.clamp(0.0, 1.0);
    final progressColor = _retentionColor(progress);
    final daysLeft = item.daysRemaining;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 1,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // File icon
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: fileColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(fileIcon, color: fileColor, size: 24),
              ),
              const SizedBox(width: 12),
              // File info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.originalPath,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    // Retention progress bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        backgroundColor: colorScheme.surfaceVariant,
                        valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                        minHeight: 4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$daysLeft días restantes',
                      style: textTheme.labelSmall?.copyWith(
                        color: progressColor,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              // Action buttons
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.restore_rounded,
                      color: colorScheme.primary,
                      size: 20,
                    ),
                    tooltip: 'Restaurar',
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    padding: const EdgeInsets.all(6),
                    onPressed: () => _confirmRestore(context, item, trash),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.delete_forever_rounded,
                      color: colorScheme.error,
                      size: 20,
                    ),
                    tooltip: 'Eliminar permanentemente',
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    padding: const EdgeInsets.all(6),
                    onPressed: () => _confirmDelete(context, item, trash),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── EMPTY STATE ─────────────────────────────────────────────────────────────

  Widget _buildEmptyState(
    BuildContext context,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.delete_outline_rounded,
              size: 80,
              color: colorScheme.onSurfaceVariant.withOpacity(0.35),
            ),
            const SizedBox(height: 20),
            Text(
              'Papelera vacía',
              style: textTheme.titleLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Los archivos eliminados aparecen aquí',
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant.withOpacity(0.7),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // ── DIALOGS & ACTIONS ───────────────────────────────────────────────────────

  void _confirmEmpty(BuildContext context, TrashService trash) {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Vaciar papelera?'),
        content: const Text(
          'Esta acción eliminará permanentemente todos los archivos de la papelera. No se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Vaciar',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed == true) trash.empty();
    });
  }

  void _confirmRestore(BuildContext context, TrashItem item, TrashService trash) {
    trash.restore(item).then((_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"${item.name}" restaurado correctamente'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    });
  }

  void _confirmDelete(BuildContext context, TrashItem item, TrashService trash) {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar permanentemente?'),
        content: Text(
          '"${item.name}" se eliminará de forma permanente y no podrá recuperarse.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Eliminar',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed == true) trash.permanentDelete(item);
    });
  }

  // ── HELPERS ─────────────────────────────────────────────────────────────────

  Color _retentionColor(double progress) {
    if (progress < 0.5) {
      return Color.lerp(Colors.green, Colors.orange, progress * 2)!;
    } else {
      return Color.lerp(Colors.orange, Colors.red, (progress - 0.5) * 2)!;
    }
  }
}

// ── HELPER WIDGETS ────────────────────────────────────────────────────────────

class _InfoStat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final ColorScheme colorScheme;
  final TextTheme textTheme;

  const _InfoStat({
    required this.icon,
    required this.value,
    required this.label,
    required this.colorScheme,
    required this.textTheme,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: colorScheme.primary, size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _VerticalDivider extends StatelessWidget {
  final ColorScheme colorScheme;

  const _VerticalDivider({required this.colorScheme});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      width: 1,
      color: colorScheme.outlineVariant.withOpacity(0.5),
    );
  }
}
