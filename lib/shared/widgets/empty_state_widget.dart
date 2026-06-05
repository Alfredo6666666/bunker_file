/// Widget de estado vacío reutilizable.
/// Muestra un ícono, título y descripción cuando no hay contenido.

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Widget que muestra un estado vacío con ícono, título y descripción.
class EmptyStateWidget extends StatelessWidget {
  /// Ícono a mostrar
  final IconData icon;

  /// Título principal del estado vacío
  final String title;

  /// Descripción opcional
  final String? description;

  /// Widget de acción opcional (por ejemplo, un botón)
  final Widget? action;

  const EmptyStateWidget({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Ícono con fondo circular
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: AppTheme.surfaceElevated,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 44,
                color: AppTheme.textTertiary,
              ),
            ),
            const SizedBox(height: 20),
            // Título
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            // Descripción
            if (description != null) ...[
              const SizedBox(height: 8),
              Text(
                description!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.textTertiary,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
            // Acción
            if (action != null) ...[
              const SizedBox(height: 24),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
