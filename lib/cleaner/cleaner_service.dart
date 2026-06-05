import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

class CleanableFile {
  final String path;
  final int size;
  
  CleanableFile({required this.path, required this.size});
}

class DuplicateGroup {
  final String fileName;
  final int fileSize;
  final List<String> paths;
  
  DuplicateGroup({required this.fileName, required this.fileSize, required this.paths});
}

class CleanerResult {
  final List<DuplicateGroup> duplicates;
  final List<String> emptyFiles;
  final List<CleanableFile> thumbnails;
  final List<CleanableFile> caches;
  
  CleanerResult({
    required this.duplicates,
    required this.emptyFiles,
    required this.thumbnails,
    required this.caches,
  });

  int get totalReclaimableBytes {
    int total = 0;
    for (var g in duplicates) {
      if (g.paths.length > 1) {
        total += g.fileSize * (g.paths.length - 1);
      }
    }
    for (var f in thumbnails) {
      total += f.size;
    }
    for (var c in caches) {
      total += c.size;
    }
    return total;
  }

  List<String> get duplicatePaths {
    List<String> paths = [];
    for (var g in duplicates) {
      paths.addAll(g.paths);
    }
    return paths;
  }
}

class CleanerService extends ChangeNotifier {
  CleanerResult? _result;
  bool _isScanning = false;
  
  CleanerResult? get result => _result;
  bool get isScanning => _isScanning;
  
  void reset() {
    _result = null;
    _isScanning = false;
    notifyListeners();
  }
  
  Future<void> scan(String rootPath) async {
    _isScanning = true;
    _result = null;
    notifyListeners();

    List<String> emptyFiles = [];
    List<CleanableFile> thumbnails = [];
    List<CleanableFile> caches = [];
    
    // Para simplificar la búsqueda de duplicados: por nombre y tamaño
    Map<String, List<String>> possibleDuplicates = {};
    Map<String, int> fileSizes = {};

    Future<void> traverse(Directory dir) async {
      final name = p.basename(dir.path);
      if (name == 'Android' || dir.path.contains('/Android/') || dir.path.endsWith('/Android')) {
        return;
      }
      try {
        final List<FileSystemEntity> entities = await dir.list(recursive: false, followLinks: false).toList();
        for (final entity in entities) {
          if (entity is File) {
            try {
              final stat = await entity.stat();
              final nameLower = p.basename(entity.path).toLowerCase();
              
              if (stat.size == 0) {
                emptyFiles.add(entity.path);
              } else {
                // Thumbnails (ej: .thumb, .nomedia, thmb)
                if (nameLower.endsWith('.thumb') || nameLower == '.nomedia') {
                  thumbnails.add(CleanableFile(path: entity.path, size: stat.size));
                }
                // Caches (ej: .tmp, carpetas llamadas cache)
                else if (nameLower.endsWith('.tmp') || nameLower.endsWith('.log') || entity.path.toLowerCase().contains('/cache/')) {
                  caches.add(CleanableFile(path: entity.path, size: stat.size));
                }
                
                // Duplicados
                final key = '${nameLower}_${stat.size}';
                possibleDuplicates.putIfAbsent(key, () => []);
                possibleDuplicates[key]!.add(entity.path);
                fileSizes[key] = stat.size;
              }
            } catch (_) {}
          } else if (entity is Directory) {
            await traverse(entity);
          }
        }
      } catch (_) {}
    }

    try {
      final dir = Directory(rootPath);
      if (await dir.exists()) {
        await traverse(dir);
      }
    } catch (e) {
      // Ignorar errores generales
    }

    List<DuplicateGroup> duplicates = [];
    for (var entry in possibleDuplicates.entries) {
      if (entry.value.length > 1) {
        // Encontramos duplicados
        final size = fileSizes[entry.key] ?? 0;
        final parts = entry.key.split('_');
        final fileName = parts.first;
        duplicates.add(DuplicateGroup(
          fileName: fileName,
          fileSize: size,
          paths: entry.value,
        ));
      }
    }

    _result = CleanerResult(
      duplicates: duplicates,
      emptyFiles: emptyFiles,
      thumbnails: thumbnails,
      caches: caches,
    );
    _isScanning = false;
    notifyListeners();
  }
}
