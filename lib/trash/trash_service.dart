import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path/path.dart' as p;
import '../settings/settings_service.dart';

class TrashItem {
  final String originalPath;
  final String trashPath;
  final DateTime deletedAt;
  final int retentionDays;

  TrashItem({
    required this.originalPath,
    required this.trashPath,
    required this.deletedAt,
    required this.retentionDays,
  });

  String get name => p.basename(originalPath);
  int get size {
    final entity = FileSystemEntity.typeSync(trashPath) == FileSystemEntityType.directory
        ? Directory(trashPath)
        : File(trashPath);
    if (entity is File) {
      return entity.existsSync() ? entity.statSync().size : 0;
    }
    // Para simplificar, tamaño de directorios = 0
    return 0;
  }

  int get daysRemaining {
    final expiration = deletedAt.add(Duration(days: retentionDays));
    return expiration.difference(DateTime.now()).inDays.clamp(0, retentionDays);
  }

  double get retentionProgress {
    if (retentionDays == 0) return 0.0;
    final remaining = daysRemaining;
    return 1.0 - (remaining / retentionDays).clamp(0.0, 1.0);
  }

  Map<String, dynamic> toJson() => {
        'originalPath': originalPath,
        'trashPath': trashPath,
        'deletedAt': deletedAt.toIso8601String(),
        'retentionDays': retentionDays,
      };

  factory TrashItem.fromJson(Map<String, dynamic> json) => TrashItem(
        originalPath: json['originalPath'],
        trashPath: json['trashPath'],
        deletedAt: DateTime.parse(json['deletedAt']),
        retentionDays: json['retentionDays'] ?? 30,
      );
}

class TrashService extends ChangeNotifier {
  static const String _trashItemsKey = 'trash_items';
  final SettingsService _settingsService;
  List<TrashItem> _items = [];

  List<TrashItem> get items => _items;
  int get itemCount => _items.length;

  TrashService(this._settingsService) {
    _loadItems();
  }

  Future<void> _loadItems() async {
    final prefs = await SharedPreferences.getInstance();
    final itemsStr = prefs.getStringList(_trashItemsKey);
    if (itemsStr != null) {
      _items = itemsStr
          .map((e) => TrashItem.fromJson(jsonDecode(e)))
          .where((item) => File(item.trashPath).existsSync() || Directory(item.trashPath).existsSync())
          .toList();
    }
    await _cleanExpiredItems();
    notifyListeners();
  }

  Future<void> _saveItems() async {
    final prefs = await SharedPreferences.getInstance();
    final itemsStr = _items.map((e) => jsonEncode(e.toJson())).toList();
    await prefs.setStringList(_trashItemsKey, itemsStr);
  }

  Future<void> moveToTrash(String path) async {
    final fileSystemEntity = FileSystemEntity.typeSync(path) == FileSystemEntityType.directory
        ? Directory(path)
        : File(path);

    if (!fileSystemEntity.existsSync()) return;

    final trashDir = Directory(p.join(p.dirname(path), '.trash'));
    if (!await trashDir.exists()) {
      await trashDir.create();
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final newPath = p.join(trashDir.path, '${p.basename(path)}_$timestamp');
    
    await fileSystemEntity.rename(newPath);

    final trashItem = TrashItem(
      originalPath: path,
      trashPath: newPath,
      deletedAt: DateTime.now(),
      retentionDays: _settingsService.defaultTrashRetentionDays,
    );

    _items.add(trashItem);
    await _saveItems();
    notifyListeners();
  }

  Future<void> restore(TrashItem item) async {
    final fileSystemEntity = FileSystemEntity.typeSync(item.trashPath) == FileSystemEntityType.directory
        ? Directory(item.trashPath)
        : File(item.trashPath);

    if (await fileSystemEntity.exists()) {
      // Ensure the original directory exists
      final origDir = Directory(p.dirname(item.originalPath));
      if (!await origDir.exists()) {
        await origDir.create(recursive: true);
      }
      
      // Attempt to rename back
      String targetPath = item.originalPath;
      if (await FileSystemEntity.type(targetPath) != FileSystemEntityType.notFound) {
         targetPath = p.join(p.dirname(targetPath), 'Restored_${p.basename(targetPath)}');
      }

      await fileSystemEntity.rename(targetPath);
    }

    _items.remove(item);
    await _saveItems();
    notifyListeners();
  }

  Future<void> permanentDelete(TrashItem item) async {
    final fileSystemEntity = FileSystemEntity.typeSync(item.trashPath) == FileSystemEntityType.directory
        ? Directory(item.trashPath)
        : File(item.trashPath);

    if (await fileSystemEntity.exists()) {
      await fileSystemEntity.delete(recursive: true);
    }

    _items.remove(item);
    await _saveItems();
    notifyListeners();
  }

  Future<void> empty() async {
    for (final item in _items) {
      final fileSystemEntity = FileSystemEntity.typeSync(item.trashPath) == FileSystemEntityType.directory
          ? Directory(item.trashPath)
          : File(item.trashPath);
      if (await fileSystemEntity.exists()) {
        await fileSystemEntity.delete(recursive: true);
      }
    }
    _items.clear();
    await _saveItems();
    notifyListeners();
  }

  Future<void> _cleanExpiredItems() async {
    final now = DateTime.now();
    final expiredItems = _items.where((item) {
      final expirationDate = item.deletedAt.add(Duration(days: item.retentionDays));
      return now.isAfter(expirationDate);
    }).toList();

    for (final item in expiredItems) {
      await permanentDelete(item);
    }
  }
}
