/// Servicio de portapapeles para operaciones de archivos.
/// Solo persiste en la sesión actual (no sobrevive al cierre de la app).

import 'package:flutter/foundation.dart';

/// Tipo de operación en el portapapeles.
enum ClipboardOperation { copy, cut }

/// Entrada del portapapeles.
class ClipboardEntry {
  final String path;
  final String name;
  final bool isDirectory;
  final ClipboardOperation operation;

  const ClipboardEntry({
    required this.path,
    required this.name,
    required this.isDirectory,
    required this.operation,
  });
}

/// Servicio de portapapeles de archivos.
/// Almacena los archivos copiados/cortados para pegar en otro directorio.
class ClipboardService extends ChangeNotifier {
  final List<ClipboardEntry> _entries = [];

  /// Entradas actuales en el portapapeles.
  List<ClipboardEntry> get entries => List.unmodifiable(_entries);

  /// Indica si hay algo en el portapapeles.
  bool get hasContent => _entries.isNotEmpty;

  /// Tipo de la operación actual (copy o cut).
  ClipboardOperation? get operation =>
      _entries.isEmpty ? null : _entries.first.operation;

  /// Pone archivos/carpetas en el portapapeles como COPIAR.
  void copy(List<ClipboardEntry> items) {
    _entries.clear();
    _entries.addAll(items.map((e) => ClipboardEntry(
          path: e.path,
          name: e.name,
          isDirectory: e.isDirectory,
          operation: ClipboardOperation.copy,
        )));
    notifyListeners();
  }

  /// Pone archivos/carpetas en el portapapeles como CORTAR.
  void cut(List<ClipboardEntry> items) {
    _entries.clear();
    _entries.addAll(items.map((e) => ClipboardEntry(
          path: e.path,
          name: e.name,
          isDirectory: e.isDirectory,
          operation: ClipboardOperation.cut,
        )));
    notifyListeners();
  }

  /// Limpia el portapapeles.
  void clear() {
    _entries.clear();
    notifyListeners();
  }

  /// Descripción legible del contenido del portapapeles.
  String get description {
    if (_entries.isEmpty) return '';
    final action = operation == ClipboardOperation.copy ? 'Copiar' : 'Mover';
    final count = _entries.length;
    return '$action $count elemento${count == 1 ? '' : 's'}';
  }
}
