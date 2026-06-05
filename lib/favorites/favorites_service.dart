import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FavoritesService extends ChangeNotifier {
  static const String _favoritesKey = 'favorite_paths';
  static const String _recentsKey = 'recent_files';

  Set<String> _favoritePaths = {};
  List<String> _recentFiles = [];

  Set<String> get favoritePaths => _favoritePaths;
  List<String> get recentFiles => _recentFiles;

  FavoritesService() {
    _loadData();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    
    final favsStr = prefs.getStringList(_favoritesKey);
    if (favsStr != null) {
      _favoritePaths = favsStr.toSet();
    }

    final recentsStr = prefs.getStringList(_recentsKey);
    if (recentsStr != null) {
      _recentFiles = recentsStr;
    }

    notifyListeners();
  }

  Future<void> toggleFavorite(String path) async {
    if (_favoritePaths.contains(path)) {
      _favoritePaths.remove(path);
    } else {
      _favoritePaths.add(path);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_favoritesKey, _favoritePaths.toList());
  }

  bool isFavorite(String path) {
    return _favoritePaths.contains(path);
  }

  Future<void> addRecentFile(String path) async {
    _recentFiles.remove(path);
    _recentFiles.insert(0, path);
    if (_recentFiles.length > 20) {
      _recentFiles = _recentFiles.sublist(0, 20);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_recentsKey, _recentFiles);
  }
}
