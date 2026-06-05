/// Servicio de estadísticas de almacenamiento.
/// Usa disk_space para obtener el espacio real del dispositivo y
/// analiza los tipos de archivo en el almacenamiento interno.

import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:disk_space_2/disk_space_2.dart';

/// Datos completos de almacenamiento del dispositivo.
class DeviceStorageInfo {
  /// Espacio total en MB
  final double totalMB;

  /// Espacio libre en MB
  final double freeMB;

  /// Espacio usado en MB
  double get usedMB => totalMB - freeMB;

  /// Porcentaje de uso (0.0 a 1.0)
  double get usageRatio => totalMB > 0 ? usedMB / totalMB : 0;

  /// Espacio total en GB con 1 decimal
  String get totalGB => '${(totalMB / 1024).toStringAsFixed(1)} GB';

  /// Espacio libre en GB con 1 decimal
  String get freeGB => '${(freeMB / 1024).toStringAsFixed(1)} GB';

  /// Espacio usado en GB con 1 decimal
  String get usedGB => '${(usedMB / 1024).toStringAsFixed(1)} GB';

  /// Porcentaje de uso como entero
  int get usagePercent => (usageRatio * 100).round();

  const DeviceStorageInfo({
    required this.totalMB,
    required this.freeMB,
  });
}

/// Servicio de estadísticas de almacenamiento del dispositivo.
class StorageStatsService extends ChangeNotifier {
  bool _isLoading = false;
  String? _error;
  DeviceStorageInfo? _deviceInfo;
  Map<String, int> _categorySizes = {};
  int _totalCategorySize = 0;

  bool get isLoading => _isLoading;
  String? get error => _error;
  DeviceStorageInfo? get deviceInfo => _deviceInfo;
  Map<String, int> get categorySizes => _categorySizes;
  int get totalCategorySize => _totalCategorySize;

  // Legacy getters para compatibilidad con código existente
  int get totalSize => _totalCategorySize;

  /// Carga las estadísticas del dispositivo y analiza el almacenamiento.
  Future<void> loadDeviceStats(String scanPath) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Obtener espacio del dispositivo con disk_space
      final totalMB = await DiskSpace.getTotalDiskSpace ?? 0;
      final freeMB = await DiskSpace.getFreeDiskSpace ?? 0;

      _deviceInfo = DeviceStorageInfo(
        totalMB: totalMB.toDouble(),
        freeMB: freeMB.toDouble(),
      );

      // Analizar tipos de archivo en background
      final categories = await compute(_analyzeFileCategoriesIsolate, scanPath);
      _categorySizes = categories;
      _totalCategorySize =
          categories.values.fold(0, (sum, size) => sum + size);
    } catch (e) {
      _error = e.toString();
      // Fallback: valores aproximados
      _deviceInfo = const DeviceStorageInfo(totalMB: 0, freeMB: 0);
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Método legacy para compatibilidad.
  Future<void> calculateStats(String dirPath) => loadDeviceStats(dirPath);
}

/// Función aislada para analizar categorías de archivos.
Map<String, int> _analyzeFileCategoriesIsolate(String dirPath) {
  final categories = <String, int>{
    'Imágenes': 0,
    'Audio': 0,
    'Video': 0,
    'Documentos': 0,
    'Comprimidos': 0,
    'APKs': 0,
    'Otros': 0,
  };

  void traverse(Directory dir) {
    final name = path.basename(dir.path);
    if (name == 'Android' || dir.path.contains('/Android/') || dir.path.endsWith('/Android')) {
      return;
    }
    try {
      final entities = dir.listSync(recursive: false, followLinks: false);
      for (final entity in entities) {
        if (entity is File) {
          try {
            final name = path.basename(entity.path);
            if (name.startsWith('.')) continue;

            final ext = path.extension(name).toLowerCase().replaceFirst('.', '');
            final size = entity.lengthSync();

            final category = _getCategory(ext);
            categories[category] = (categories[category] ?? 0) + size;
          } catch (_) {}
        } else if (entity is Directory) {
          traverse(entity);
        }
      }
    } catch (_) {}
  }

  try {
    final dir = Directory(dirPath);
    if (dir.existsSync()) {
      traverse(dir);
    }
  } catch (_) {}

  return categories;
}

String _getCategory(String ext) {
  const images = {
    'jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'svg', 'heic', 'raw'
  };
  const audio = {
    'mp3', 'wav', 'flac', 'aac', 'ogg', 'm4a', 'wma', 'opus'
  };
  const video = {
    'mp4', 'mkv', 'avi', 'mov', 'wmv', 'flv', '3gp', 'webm', 'm4v'
  };
  const documents = {
    'pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx',
    'txt', 'odt', 'csv', 'rtf', 'md'
  };
  const archives = {
    'zip', 'rar', '7z', 'tar', 'gz', 'bz2', 'xz', 'tar.gz'
  };
  const apks = {'apk', 'aab'};

  if (images.contains(ext)) return 'Imágenes';
  if (audio.contains(ext)) return 'Audio';
  if (video.contains(ext)) return 'Video';
  if (documents.contains(ext)) return 'Documentos';
  if (archives.contains(ext)) return 'Comprimidos';
  if (apks.contains(ext)) return 'APKs';
  return 'Otros';
}
