/// Servicio de gestión de permisos de Android.
/// Maneja la solicitud y verificación de todos los permisos
/// necesarios para el funcionamiento de FileVault Explorer.

import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:permission_handler/permission_handler.dart';

/// Resultado del proceso de verificación de permisos.
class PermissionCheckResult {
  /// Indica si todos los permisos necesarios están concedidos
  final bool allGranted;

  /// Lista de permisos que faltan o están denegados
  final List<PermissionInfo> deniedPermissions;

  /// Lista de permisos denegados permanentemente
  final List<PermissionInfo> permanentlyDeniedPermissions;

  const PermissionCheckResult({
    required this.allGranted,
    required this.deniedPermissions,
    required this.permanentlyDeniedPermissions,
  });
}

/// Información sobre un permiso específico.
class PermissionInfo {
  /// El permiso de Android
  final Permission permission;

  /// Nombre legible del permiso
  final String name;

  /// Descripción de por qué se necesita este permiso
  final String description;

  /// Ícono representativo del permiso
  final String iconName;

  const PermissionInfo({
    required this.permission,
    required this.name,
    required this.description,
    required this.iconName,
  });
}

/// Servicio para gestionar todos los permisos de la aplicación.
class PermissionService {
  /// Obtiene la lista de permisos requeridos según la versión de Android.
  ///
  /// Los permisos varían entre versiones de Android:
  /// - Android < 10 (SDK < 29): READ/WRITE_EXTERNAL_STORAGE
  /// - Android 10 (SDK 29): Solo READ_EXTERNAL_STORAGE
  /// - Android 11+ (SDK 30+): MANAGE_EXTERNAL_STORAGE + media permissions
  /// - Android 13+ (SDK 33+): Permisos individuales de media
  List<PermissionInfo> getRequiredPermissions() {
    return [
      const PermissionInfo(
        permission: Permission.manageExternalStorage,
        name: 'Gestionar almacenamiento',
        description:
            'Necesario para acceder a todos los archivos y carpetas del dispositivo',
        iconName: 'storage',
      ),
      const PermissionInfo(
        permission: Permission.storage,
        name: 'Almacenamiento',
        description: 'Necesario para leer y escribir archivos en el almacenamiento',
        iconName: 'folder',
      ),
      const PermissionInfo(
        permission: Permission.photos,
        name: 'Imágenes',
        description: 'Necesario para acceder a tus fotos e imágenes',
        iconName: 'photo',
      ),
      const PermissionInfo(
        permission: Permission.videos,
        name: 'Videos',
        description: 'Necesario para acceder a tus videos',
        iconName: 'video',
      ),
      const PermissionInfo(
        permission: Permission.audio,
        name: 'Audio',
        description: 'Necesario para acceder a tus archivos de audio y música',
        iconName: 'audio',
      ),
    ];
  }

  /// Verifica el estado actual de todos los permisos requeridos.
  ///
  /// Retorna un [PermissionCheckResult] con el estado de cada permiso.
  Future<PermissionCheckResult> checkPermissions() async {
    final List<PermissionInfo> denied = [];
    final List<PermissionInfo> permanentlyDenied = [];

    // Verificar MANAGE_EXTERNAL_STORAGE (clave principal)
    final manageStatus = await Permission.manageExternalStorage.status;

    // Si tenemos MANAGE_EXTERNAL_STORAGE, consideramos que tenemos acceso completo
    if (manageStatus.isGranted) {
      return const PermissionCheckResult(
        allGranted: true,
        deniedPermissions: [],
        permanentlyDeniedPermissions: [],
      );
    }

    // Verificar permiso de almacenamiento estándar
    final storageStatus = await Permission.storage.status;

    // Verificar permisos de media (Android 13+)
    final photosStatus = await Permission.photos.status;
    final videosStatus = await Permission.videos.status;
    final audioStatus = await Permission.audio.status;

    // Si al menos storage o media permissions están concedidos, es suficiente
    final hasBasicStorage = storageStatus.isGranted ||
        (photosStatus.isGranted && videosStatus.isGranted && audioStatus.isGranted);

    if (hasBasicStorage) {
      return const PermissionCheckResult(
        allGranted: true,
        deniedPermissions: [],
        permanentlyDeniedPermissions: [],
      );
    }

    // Construir lista de permisos faltantes
    final requiredPermissions = getRequiredPermissions();
    for (final permInfo in requiredPermissions) {
      final status = await permInfo.permission.status;
      if (status.isPermanentlyDenied) {
        permanentlyDenied.add(permInfo);
      } else if (!status.isGranted) {
        denied.add(permInfo);
      }
    }

    return PermissionCheckResult(
      allGranted: denied.isEmpty && permanentlyDenied.isEmpty,
      deniedPermissions: denied,
      permanentlyDeniedPermissions: permanentlyDenied,
    );
  }

  /// Solicita todos los permisos necesarios.
  ///
  /// Primero intenta MANAGE_EXTERNAL_STORAGE. Si no está disponible
  /// o es denegado, solicita los permisos individuales.
  ///
  /// Retorna [true] si se obtuvieron los permisos mínimos necesarios.
  Future<bool> requestPermissions() async {
    try {
      // Intentar primero MANAGE_EXTERNAL_STORAGE (acceso completo)
      if (await Permission.manageExternalStorage.isGranted) {
        return true;
      }

      // Solicitar MANAGE_EXTERNAL_STORAGE
      // Nota: En Android 11+ esto abre una página de configuración del sistema
      final manageStatus = await Permission.manageExternalStorage.request();
      if (manageStatus.isGranted) {
        return true;
      }

      // Si no se otorgó MANAGE_EXTERNAL_STORAGE, solicitar permisos individuales
      final Map<Permission, PermissionStatus> statuses = await [
        Permission.storage,
        Permission.photos,
        Permission.videos,
        Permission.audio,
      ].request();

      // Verificar si obtuvimos al menos permisos básicos
      final storageGranted = statuses[Permission.storage]?.isGranted ?? false;
      final photosGranted = statuses[Permission.photos]?.isGranted ?? false;

      return storageGranted || photosGranted;
    } catch (e) {
      // Manejar error de solicitud de permisos
      return false;
    }
  }

  /// Abre la configuración del sistema para que el usuario pueda
  /// habilitar los permisos manualmente.
  Future<bool> openSystemAppSettings() async {
    try {
      return await ph.openAppSettings();
    } catch (e) {
      return false;
    }
  }

  /// Abre específicamente la configuración de MANAGE_EXTERNAL_STORAGE.
  /// En Android 11+ este permiso requiere una acción especial del usuario.
  Future<void> openManageStorageSettings() async {
    await Permission.manageExternalStorage.request();
  }
}
