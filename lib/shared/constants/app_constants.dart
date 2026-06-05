/// Constantes globales de la aplicación FileVault Explorer.

class AppConstants {
  AppConstants._();

  // ─── Configuración de seguridad ───────────────────────────────────────────

  /// Nombre de la clave en flutter_secure_storage para el hash de la contraseña
  static const String vaultPasswordKey = 'vault_password_hash';

  /// Nombre de la clave en flutter_secure_storage para el salt de PBKDF2
  static const String vaultSaltKey = 'vault_pbkdf2_salt';

  /// Nombre de la clave en flutter_secure_storage para la clave AES derivada
  static const String vaultDerivedKeyKey = 'vault_derived_key';

  /// Número de iteraciones de PBKDF2
  static const int pbkdf2Iterations = 100000;

  /// Longitud de la clave AES en bytes (256 bits)
  static const int aesKeyLength = 32;

  /// Longitud del IV de AES en bytes (128 bits)
  static const int aesIvLength = 16;

  /// Longitud mínima de la contraseña de la bóveda
  static const int minPasswordLength = 8;

  // ─── Configuración de la bóveda ──────────────────────────────────────────

  /// Nombre del directorio de la bóveda dentro del almacenamiento interno de la app
  static const String vaultDirectoryName = '.vault';

  /// Extensión de los archivos cifrados de la bóveda
  static const String encryptedExtension = '.fve';

  /// Nombre del archivo de metadata de la bóveda
  static const String vaultMetadataFile = '.metadata.json';

  // ─── Configuración de la UI ───────────────────────────────────────────────

  /// Número máximo de ítems a mostrar en la cuadrícula por fila
  static const int gridCrossAxisCount = 3;

  /// Duración de animaciones estándar
  static const Duration animationDuration = Duration(milliseconds: 300);

  /// Duración de animaciones lentas
  static const Duration animationDurationSlow = Duration(milliseconds: 500);

  // ─── Mensajes de la app ───────────────────────────────────────────────────

  static const String appName = 'FileVault Explorer';
  static const String appTagline = 'Explorador de archivos seguro';
}
