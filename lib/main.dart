/// Punto de entrada principal de BunkerFile.
/// Configura los providers de estado y lanza la aplicación.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'auth/biometric_service.dart';
import 'permissions/permission_service.dart';
import 'explorer/file_service.dart';
import 'explorer/file_operations_service.dart';
import 'explorer/clipboard_service.dart';
import 'private/vault_service.dart';
import 'private/encryption_service.dart';
import 'settings/settings_service.dart';
import 'favorites/favorites_service.dart';
import 'trash/trash_service.dart';
import 'cleaner/cleaner_service.dart';
import 'stats/storage_stats_service.dart';
import 'tools/compress_service.dart';
import 'tools/image_converter_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0D0D0D),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  runApp(
    MultiProvider(
      providers: [
        Provider<BiometricService>(
          create: (_) => BiometricService(),
        ),
        Provider<PermissionService>(
          create: (_) => PermissionService(),
        ),
        Provider<EncryptionService>(
          create: (_) => EncryptionService(),
        ),
        ChangeNotifierProvider<VaultService>(
          create: (ctx) => VaultService(ctx.read<EncryptionService>()),
        ),
        ChangeNotifierProvider<FileService>(
          create: (_) => FileService(),
        ),
        Provider<FileOperationsService>(
          create: (_) => FileOperationsService(),
        ),
        // Portapapeles de archivos — solo sesión actual
        ChangeNotifierProvider<ClipboardService>(
          create: (_) => ClipboardService(),
        ),
        ChangeNotifierProvider<SettingsService>(
          create: (_) => SettingsService(),
        ),
        ChangeNotifierProvider<FavoritesService>(
          create: (_) => FavoritesService(),
        ),
        ChangeNotifierProvider<CleanerService>(
          create: (_) => CleanerService(),
        ),
        ChangeNotifierProvider<StorageStatsService>(
          create: (_) => StorageStatsService(),
        ),
        ChangeNotifierProxyProvider<SettingsService, TrashService>(
          create: (ctx) => TrashService(ctx.read<SettingsService>()),
          update: (ctx, settings, prev) => prev ?? TrashService(settings),
        ),
        Provider<CompressService>(
          create: (_) => CompressService(),
        ),
        Provider<ImageConverterService>(
          create: (_) => ImageConverterService(),
        ),
      ],
      child: const BunkerFileApp(),
    ),
  );
}
