/// Servicio de archivos del explorador.
/// Gestiona la lectura del sistema de archivos, navegación de directorios,
/// búsqueda y ordenamiento de archivos.

import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:mime/mime.dart';

import '../shared/utils/file_utils.dart';

/// Tipos de ordenamiento disponibles para los archivos.
enum SortType {
  nameAsc,
  nameDesc,
  dateAsc,
  dateDesc,
  sizeAsc,
  sizeDesc,
  typeAsc,
}

/// Modelo que representa un elemento del sistema de archivos.
class FileItem {
  /// Ruta completa del archivo o directorio
  final String fullPath;

  /// Nombre del archivo o directorio
  final String name;

  /// Indica si es un directorio
  final bool isDirectory;

  /// Tamaño en bytes (0 para directorios hasta que se calcule)
  final int size;

  /// Fecha de última modificación
  final DateTime lastModified;

  /// Extensión del archivo (vacía para directorios)
  final String extension;

  /// Tipo MIME del archivo
  final String? mimeType;

  /// Tipo de archivo para clasificación de íconos
  FileType get fileType => FileUtils.getFileType(extension, mimeType);

  const FileItem({
    required this.fullPath,
    required this.name,
    required this.isDirectory,
    required this.size,
    required this.lastModified,
    required this.extension,
    this.mimeType,
  });

  /// Crea un FileItem desde una entidad del sistema de archivos.
  static Future<FileItem> fromEntity(FileSystemEntity entity) async {
    final stat = await entity.stat();
    final name = path.basename(entity.path);
    final isDir = entity is Directory;
    final ext = isDir ? '' : path.extension(name).toLowerCase().replaceFirst('.', '');
    final mime = isDir ? null : lookupMimeType(entity.path);

    return FileItem(
      fullPath: entity.path,
      name: name,
      isDirectory: isDir,
      size: isDir ? 0 : stat.size,
      lastModified: stat.modified,
      extension: ext,
      mimeType: mime,
    );
  }
}

/// Servicio principal para el explorador de archivos.
/// Extiende ChangeNotifier para integrarse con Provider.
class FileService extends ChangeNotifier {
  /// Directorio actual que se está mostrando
  String _currentPath = '/';

  /// Lista de archivos y carpetas del directorio actual
  List<FileItem> _items = [];

  /// Historial de navegación para el botón "atrás"
  final List<String> _history = [];

  /// Tipo de ordenamiento actual
  SortType _sortType = SortType.nameAsc;

  /// Texto de búsqueda actual
  String _searchQuery = '';

  /// Indica si se está cargando el contenido
  bool _loading = false;

  /// Error actual (null si no hay error)
  String? _error;

  /// Almacenamiento disponible (interno + SD card)
  List<StorageInfo> _availableStorages = [];

  /// Flag para evitar doble inicialización
  bool _initialized = false;

  // Getters
  String get currentPath => _currentPath;
  List<FileItem> get items => _items;
  SortType get sortType => _sortType;
  String get searchQuery => _searchQuery;
  bool get loading => _loading;
  String? get error => _error;
  List<StorageInfo> get availableStorages => _availableStorages;
  bool get canGoBack => _history.isNotEmpty;
  bool get initialized => _initialized;

  /// Inicializa el servicio detectando los almacenamientos disponibles.
  /// FIX: notifyListeners() al final para forzar el rebuild inicial de la UI.
  Future<void> initialize() async {
    if (_initialized) return; // Evitar doble inicialización
    _initialized = true;
    await _detectAvailableStorages();
    if (_availableStorages.isNotEmpty) {
      await navigateTo(_availableStorages.first.path);
    }
    notifyListeners(); // FIX: asegurar que la UI se actualice
  }

  /// Detecta los almacenamientos disponibles en el dispositivo.
  Future<void> _detectAvailableStorages() async {
    final storages = <StorageInfo>[];

    // ── Estrategia 1: rutas directas conocidas de Android (más confiable) ──
    const knownInternalPaths = ['/storage/emulated/0', '/sdcard'];
    for (final p in knownInternalPaths) {
      try {
        if (await Directory(p).exists()) {
          storages.add(StorageInfo(
            name: 'Almacenamiento interno',
            path: p,
            isRemovable: false,
          ));
          break;
        }
      } catch (_) {}
    }

    // ── Estrategia 2: getExternalStorageDirectories (para SD card y fallback) ──
    try {
      final externalDirs = await getExternalStorageDirectories();
      if (externalDirs != null && externalDirs.isNotEmpty) {
        // Almacenamiento interno si la estrategia 1 no funcionó
        if (storages.isEmpty) {
          String internalPath = externalDirs.first.path;
          while (!internalPath.endsWith('/0') &&
              !internalPath.endsWith('/emulated/0') &&
              internalPath.length > 1 &&
              internalPath != '/') {
            internalPath = path.dirname(internalPath);
          }
          if (await Directory(internalPath).exists()) {
            storages.add(StorageInfo(
              name: 'Almacenamiento interno',
              path: internalPath,
              isRemovable: false,
            ));
          }
        }

        // Detección de tarjeta SD (segundo directorio o más)
        for (int i = 1; i < externalDirs.length; i++) {
          String sdPath = externalDirs[i].path;
          while (sdPath.split('/').length > 4 && sdPath != '/') {
            sdPath = path.dirname(sdPath);
          }
          if (await Directory(sdPath).exists() &&
              !storages.any((s) => s.path == sdPath)) {
            storages.add(StorageInfo(
              name: 'Tarjeta SD',
              path: sdPath,
              isRemovable: true,
            ));
          }
        }
      }
    } catch (_) {}

    // ── Estrategia 3: directorio de documentos de la app como último recurso ──
    if (storages.isEmpty) {
      try {
        final appDir = await getApplicationDocumentsDirectory();
        storages.add(StorageInfo(
          name: 'Documentos',
          path: appDir.path,
          isRemovable: false,
        ));
      } catch (_) {}
    }

    _availableStorages = storages;
  }

  /// Navega a un directorio específico.
  ///
  /// [dirPath] - Ruta del directorio a mostrar.
  /// [addToHistory] - Si se debe agregar la ruta actual al historial.
  Future<void> navigateTo(String dirPath, {bool addToHistory = true}) async {
    _setLoading(true);
    _error = null;

    try {
      // Verificar que el directorio existe
      final dir = Directory(dirPath);
      if (!await dir.exists()) {
        throw Exception('El directorio no existe: $dirPath');
      }

      // Agregar ruta actual al historial
      if (addToHistory && _currentPath != dirPath && _currentPath.isNotEmpty) {
        _history.add(_currentPath);
      }

      _currentPath = dirPath;
      _searchQuery = ''; // Resetear búsqueda al navegar

      await _loadDirectory(dirPath);
    } catch (e) {
      _error = 'No se puede acceder a este directorio: ${e.toString()}';
    } finally {
      _setLoading(false);
    }
  }

  /// Carga el contenido de un directorio.
  Future<void> _loadDirectory(String dirPath) async {
    try {
      final dir = Directory(dirPath);
      final entities = await dir.list().toList();

      final items = <FileItem>[];
      for (final entity in entities) {
        try {
          // Omitir archivos ocultos
          final name = path.basename(entity.path);
          if (name.startsWith('.')) continue;

          final item = await FileItem.fromEntity(entity);
          items.add(item);
        } catch (_) {
          // Ignorar archivos que no se pueden leer
        }
      }

      _items = _sortItems(items);
    } catch (e) {
      rethrow;
    }
  }

  /// Retrocede al directorio anterior en el historial.
  Future<void> goBack() async {
    if (_history.isNotEmpty) {
      final previous = _history.removeLast();
      await navigateTo(previous, addToHistory: false);
    }
  }

  /// Navega al directorio raíz del almacenamiento.
  Future<void> goToRoot() async {
    if (_availableStorages.isNotEmpty) {
      _history.clear();
      await navigateTo(_availableStorages.first.path);
    }
  }

  /// Cambia el tipo de ordenamiento y recarga la lista.
  void changeSortType(SortType type) {
    _sortType = type;
    _items = _sortItems(List.from(_items));
    notifyListeners();
  }

  /// Actualiza el texto de búsqueda y recarga la lista filtrada.
  Future<void> setSearchQuery(String query) async {
    _searchQuery = query;
    if (query.isEmpty) {
      await _loadDirectory(_currentPath);
    } else {
      await _searchInDirectory(query, _currentPath, recursive: false);
    }
    notifyListeners();
  }

  /// Realiza búsqueda recursiva en el directorio actual.
  Future<void> searchRecursive(String query) async {
    _setLoading(true);
    await _searchInDirectory(query, _currentPath, recursive: true);
    _setLoading(false);
  }

  /// Busca archivos que coincidan con la consulta.
  Future<void> _searchInDirectory(
    String query,
    String dirPath, {
    required bool recursive,
  }) async {
    try {
      final results = <FileItem>[];
      final dir = Directory(dirPath);

      await for (final entity in dir.list(recursive: recursive)) {
        try {
          final name = path.basename(entity.path).toLowerCase();
          if (name.contains(query.toLowerCase())) {
            final item = await FileItem.fromEntity(entity);
            results.add(item);
          }
        } catch (_) {}
      }

      _items = _sortItems(results);
    } catch (e) {
      _error = 'Error en búsqueda: ${e.toString()}';
    }
  }

  /// Ordena la lista de items según el tipo de ordenamiento actual.
  List<FileItem> _sortItems(List<FileItem> items) {
    // Separar directorios y archivos
    final dirs = items.where((i) => i.isDirectory).toList();
    final files = items.where((i) => !i.isDirectory).toList();

    // Función de comparación según el tipo de ordenamiento
    Comparator<FileItem> comparator;
    switch (_sortType) {
      case SortType.nameAsc:
        comparator = (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase());
      case SortType.nameDesc:
        comparator = (a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase());
      case SortType.dateAsc:
        comparator = (a, b) => a.lastModified.compareTo(b.lastModified);
      case SortType.dateDesc:
        comparator = (a, b) => b.lastModified.compareTo(a.lastModified);
      case SortType.sizeAsc:
        comparator = (a, b) => a.size.compareTo(b.size);
      case SortType.sizeDesc:
        comparator = (a, b) => b.size.compareTo(a.size);
      case SortType.typeAsc:
        comparator = (a, b) => a.extension.compareTo(b.extension);
    }

    dirs.sort(comparator);
    files.sort(comparator);

    // Los directorios siempre van primero
    return [...dirs, ...files];
  }

  /// Calcula el tamaño total de una carpeta de forma asíncrona.
  Future<int> calculateFolderSize(String dirPath) async {
    return compute(_calculateFolderSizeIsolate, dirPath);
  }

  /// Recarga el directorio actual.
  Future<void> refresh() async {
    await _loadDirectory(_currentPath);
    notifyListeners();
  }

  /// Actualiza el estado de carga.
  void _setLoading(bool loading) {
    _loading = loading;
    notifyListeners();
  }

  /// Obtiene la ruta de los segmentos para el breadcrumb.
  List<PathSegment> get pathSegments {
    if (_currentPath.isEmpty) return [];

    final segments = <PathSegment>[];
    final parts = _currentPath.split('/').where((p) => p.isNotEmpty).toList();

    String cumPath = '';
    for (int i = 0; i < parts.length; i++) {
      cumPath += '/${parts[i]}';
      segments.add(PathSegment(name: parts[i], path: cumPath));
    }

    return segments;
  }
}

/// Función aislada para calcular tamaño de carpeta (no bloquea el UI).
int _calculateFolderSizeIsolate(String dirPath) {
  int total = 0;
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
            total += entity.lengthSync();
          } catch (_) {}
        } else if (entity is Directory) {
          traverse(entity);
        }
      }
    } catch (_) {}
  }

  try {
    traverse(Directory(dirPath));
  } catch (_) {}
  return total;
}

/// Modelo de información de almacenamiento.
class StorageInfo {
  final String name;
  final String path;
  final bool isRemovable;

  const StorageInfo({
    required this.name,
    required this.path,
    required this.isRemovable,
  });
}

/// Segmento de ruta para el breadcrumb.
class PathSegment {
  final String name;
  final String path;

  const PathSegment({required this.name, required this.path});
}
