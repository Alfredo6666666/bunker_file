/// Utilidades de archivos.
/// Funciones helper para formato de tamaño, fecha, iconos y tipos de archivo.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Tipos de archivo para clasificación visual.
/// Definidos aquí para evitar dependencias circulares con file_service.dart.
enum FileType {
  directory,
  image,
  video,
  audio,
  document,
  pdf,
  apk,
  archive,
  code,
  other,
}

/// Clase de utilidades estáticas para archivos.
class FileUtils {
  FileUtils._(); // Clase no instanciable

  /// Formatea un tamaño en bytes a una representación legible.
  ///
  /// Ejemplos:
  /// - 500 → "500 B"
  /// - 1536 → "1.5 KB"
  /// - 2097152 → "2.0 MB"
  static String formatFileSize(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  /// Formatea una fecha a formato legible en español.
  ///
  /// Ejemplo: "24 may. 2026, 22:30"
  static String formatDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final fileDay = DateTime(date.year, date.month, date.day);

    if (fileDay == today) {
      return 'Hoy, ${DateFormat('HH:mm').format(date)}';
    }

    final yesterday = today.subtract(const Duration(days: 1));
    if (fileDay == yesterday) {
      return 'Ayer, ${DateFormat('HH:mm').format(date)}';
    }

    if (date.year == now.year) {
      return DateFormat('d MMM, HH:mm', 'es').format(date);
    }

    return DateFormat('d MMM yyyy', 'es').format(date);
  }

  /// Retorna el ícono apropiado para un tipo de archivo.
  static IconData getFileIcon(FileType type) {
    switch (type) {
      case FileType.directory:
        return Icons.folder_rounded;
      case FileType.image:
        return Icons.image_rounded;
      case FileType.video:
        return Icons.play_circle_rounded;
      case FileType.audio:
        return Icons.music_note_rounded;
      case FileType.document:
        return Icons.article_rounded;
      case FileType.pdf:
        return Icons.picture_as_pdf_rounded;
      case FileType.apk:
        return Icons.android_rounded;
      case FileType.archive:
        return Icons.archive_rounded;
      case FileType.code:
        return Icons.code_rounded;
      case FileType.other:
        return Icons.insert_drive_file_rounded;
    }
  }

  /// Retorna el color asociado al tipo de archivo.
  static Color getFileColor(FileType type) {
    switch (type) {
      case FileType.directory:
        return const Color(0xFFFF9F0A);
      case FileType.image:
        return const Color(0xFF30D158);
      case FileType.video:
        return const Color(0xFFFF375F);
      case FileType.audio:
        return const Color(0xFF5E5CE6);
      case FileType.document:
        return const Color(0xFF0A84FF);
      case FileType.pdf:
        return const Color(0xFFFF453A);
      case FileType.apk:
        return const Color(0xFF32D74B);
      case FileType.archive:
        return const Color(0xFFFF9F0A);
      case FileType.code:
        return const Color(0xFF64D2FF);
      case FileType.other:
        return const Color(0xFF8E8E93);
    }
  }

  /// Determina el tipo de archivo basado en la extensión y el tipo MIME.
  static FileType getFileType(String extension, String? mimeType) {
    final ext = extension.toLowerCase();

    // Imágenes
    if (['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp', 'heic', 'heif', 'svg', 'ico']
        .contains(ext)) {
      return FileType.image;
    }
    if (mimeType?.startsWith('image/') == true) return FileType.image;

    // Videos
    if (['mp4', 'avi', 'mkv', 'mov', 'wmv', 'flv', '3gp', 'webm', 'm4v']
        .contains(ext)) {
      return FileType.video;
    }
    if (mimeType?.startsWith('video/') == true) return FileType.video;

    // Audio
    if (['mp3', 'wav', 'flac', 'aac', 'ogg', 'm4a', 'wma', 'opus'].contains(ext)) {
      return FileType.audio;
    }
    if (mimeType?.startsWith('audio/') == true) return FileType.audio;

    // PDF
    if (ext == 'pdf') return FileType.pdf;

    // Documentos
    if (['doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt', 'rtf', 'odt',
        'ods', 'odp', 'csv'].contains(ext)) {
      return FileType.document;
    }

    // APK de Android
    if (ext == 'apk') return FileType.apk;

    // Archivos comprimidos
    if (['zip', 'rar', '7z', 'tar', 'gz', 'bz2', 'xz', 'zst'].contains(ext)) {
      return FileType.archive;
    }

    // Código fuente
    if (['dart', 'java', 'kt', 'py', 'js', 'ts', 'html', 'css', 'json',
        'xml', 'yaml', 'yml', 'sh', 'md', 'sql', 'c', 'cpp', 'h'].contains(ext)) {
      return FileType.code;
    }

    return FileType.other;
  }

  /// Retorna el nombre legible del tipo de archivo.
  static String getFileTypeName(FileType type) {
    switch (type) {
      case FileType.directory:
        return 'Carpeta';
      case FileType.image:
        return 'Imagen';
      case FileType.video:
        return 'Video';
      case FileType.audio:
        return 'Audio';
      case FileType.document:
        return 'Documento';
      case FileType.pdf:
        return 'PDF';
      case FileType.apk:
        return 'Aplicación';
      case FileType.archive:
        return 'Archivo comprimido';
      case FileType.code:
        return 'Código fuente';
      case FileType.other:
        return 'Archivo';
    }
  }
}
