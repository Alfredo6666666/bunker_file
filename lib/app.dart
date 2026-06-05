/// Configuración principal de BunkerFile.
/// Define el tema, las rutas y el flujo de navegación.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'auth/splash_router.dart';
import 'shared/theme/app_theme.dart';
import 'settings/settings_service.dart';

/// Widget raíz de la aplicación BunkerFile.
class BunkerFileApp extends StatelessWidget {
  const BunkerFileApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SettingsService>(
      builder: (context, settings, _) {
        return MaterialApp(
          title: 'BunkerFile',
          debugShowCheckedModeBanner: false,

          // Temas
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: settings.themeMode,

          // SplashRouter decide la primera pantalla según el estado del usuario
          home: const SplashRouter(),
        );
      },
    );
  }
}
