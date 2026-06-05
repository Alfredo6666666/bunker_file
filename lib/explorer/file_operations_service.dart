/// Servicio de operaciones de archivos.
/// Implementa copiar, mover, eliminar, renombrar, compartir y crear carpetas.
/// Todas las operaciones son asíncronas y retornan resultados claros.

import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:share_plus/share_plus.dart';
import 'package:open_file/open_file.dart';

/// Resultado de una operación de archivo.
class FileOperationResult {
  /// Indica si la operación fue exitosa
  final bool success;

  /// Mensaje descriptivo del resultado
  final String message;

  /// Ruta resultante (nuevo destino en caso de copia/movimiento)
  final String? resultPath;

  const FileOperationResult({
    required this.success,
    required this.message,
    this.resultPath,
  });

  /// Crea un resultado exitoso.
  factory FileOperationResult.ok({String message = 'Operación completada', String? resultPath}) {
    return FileOperationResult(success: true, message: message, resultPath: resultPath);
  }

  /// Crea un resultado de error.
  factory FileOperationResult.fail(String message) {
    return FileOperationResult(success: false, message: message);
  }
}

/// Servicio que implementa todas las operaciones sobre archivos y carpetas.
class FileOperationsService {
  /// Copia un archivo o carpeta a un directorio destino.
  ///
  /// [sourcePath] - Ruta de origen.
  /// [destinationDir] - Directorio de destino.
  /// Retorna [FileOperationResult] con el resultado de la operación.
  Future<FileOperationResult> copy(String sourcePath, String destinationDir) async {
    try {
      final sourceEntity = FileSystemEntity.typeSync(sourcePath);

      if (sourceEntity == FileSystemEntityType.notFound) {
        return FileOperationResult.fail('El archivo origen no existe');
      }

      final fileName = path.basename(sourcePath);
      final destPath = path.join(destinationDir, fileName);

      // Verificar que el destino no sea el mismo que el origen
      if (sourcePath == destPath) {
        return FileOperationResult.fail('El origen y destino son el mismo lugar');
      }

      if (sourceEntity == FileSystemEntityType.directory) {
        // Copiar directorio recursivamente
        await _copyDirectory(sourcePath, destPath);
      } else {
        // Copiar archivo individual
        await _copyFile(sourcePath, destPath);
      }

      return FileOperationResult.ok(
        message: 'Copiado exitosamente',
        resultPath: destPath,
      );
    } catch (e) {
      return FileOperationResult.fail('Error al copiar: ${e.toString()}');
    }
  }

  /// Mueve un archivo o carpeta a un directorio destino.
  ///
  /// [sourcePath] - Ruta de origen.
  /// [destinationDir] - Directorio de destino.
  Future<FileOperationResult> move(String sourcePath, String destinationDir) async {
    try {
      final fileName = path.basename(sourcePath);
      final destPath = path.join(destinationDir, fileName);

      if (sourcePath == destPath) {
        return FileOperationResult.fail('El origen y destino son el mismo lugar');
      }

      final sourceEntity = FileSystemEntity.typeSync(sourcePath);
      if (sourceEntity == FileSystemEntityType.notFound) {
        return FileOperationResult.fail('El archivo origen no existe');
      }

      // Intentar mover directamente (más eficiente dentro del mismo volumen)
      if (sourceEntity == FileSystemEntityType.directory) {
        final dir = Directory(sourcePath);
        await dir.rename(destPath);
      } else {
        final file = File(sourcePath);
        await file.rename(destPath);
      }

      return FileOperationResult.ok(
        message: 'Movido exitosamente',
        resultPath: destPath,
      );
    } on FileSystemException {
      // Si falla (por cruzar volúmenes), copiar y eliminar
      try {
        final copyResult = await copy(sourcePath, destinationDir);
        if (!copyResult.success) return copyResult;

        await delete(sourcePath);
        return FileOperationResult.ok(
          message: 'Movido exitosamente',
          resultPath: copyResult.resultPath,
        );
      } catch (e) {
        return FileOperationResult.fail('Error al mover: ${e.toString()}');
      }
    } catch (e) {
      return FileOperationResult.fail('Error al mover: ${e.toString()}');
    }
  }

  /// Elimina un archivo o carpeta.
  ///
  /// [targetPath] - Ruta del archivo o carpeta a eliminar.
  Future<FileOperationResult> delete(String targetPath) async {
    try {
      final type = FileSystemEntity.typeSync(targetPath);

      if (type == FileSystemEntityType.notFound) {
        return FileOperationResult.fail('El archivo no existe');
      }

      if (type == FileSystemEntityType.directory) {
        await Directory(targetPath).delete(recursive: true);
      } else {
        await File(targetPath).delete();
      }

      return FileOperationResult.ok(message: 'Eliminado exitosamente');
    } catch (e) {
      return FileOperationResult.fail('Error al eliminar: ${e.toString()}');
    }
  }

  /// Renombra un archivo o carpeta.
  ///
  /// [targetPath] - Ruta actual.
  /// [newName] - Nuevo nombre (solo el nombre, no la ruta completa).
  Future<FileOperationResult> rename(String targetPath, String newName) async {
    try {
      // Validar el nuevo nombre
      if (newName.isEmpty) {
        return FileOperationResult.fail('El nombre no puede estar vacío');
      }
      if (newName.contains('/') || newName.contains('\\')) {
        return FileOperationResult.fail('El nombre no puede contener barras');
      }

      final parentDir = path.dirname(targetPath);
      final newPath = path.join(parentDir, newName);

      // Verificar que no existe ya un archivo con ese nombre
      if (await File(newPath).exists() || await Directory(newPath).exists()) {
        return FileOperationResult.fail(
            'Ya existe un archivo con el nombre "$newName"');
      }

      final type = FileSystemEntity.typeSync(targetPath);
      if (type == FileSystemEntityType.directory) {
        await Directory(targetPath).rename(newPath);
      } else {
        await File(targetPath).rename(newPath);
      }

      return FileOperationResult.ok(
        message: 'Renombrado exitosamente',
        resultPath: newPath,
      );
    } catch (e) {
      return FileOperationResult.fail('Error al renombrar: ${e.toString()}');
    }
  }

  /// Crea una nueva carpeta.
  ///
  /// [parentPath] - Directorio donde crear la nueva carpeta.
  /// [folderName] - Nombre de la nueva carpeta.
  Future<FileOperationResult> createFolder(String parentPath, String folderName) async {
    try {
      if (folderName.isEmpty) {
        return FileOperationResult.fail('El nombre de la carpeta no puede estar vacío');
      }

      final newFolderPath = path.join(parentPath, folderName);

      if (await Directory(newFolderPath).exists()) {
        return FileOperationResult.fail(
            'Ya existe una carpeta con el nombre "$folderName"');
      }

      await Directory(newFolderPath).create(recursive: true);

      return FileOperationResult.ok(
        message: 'Carpeta creada exitosamente',
        resultPath: newFolderPath,
      );
    } catch (e) {
      return FileOperationResult.fail('Error al crear carpeta: ${e.toString()}');
    }
  }

  /// Comparte un archivo usando el sistema de compartir de Android.
  ///
  /// [filePath] - Ruta del archivo a compartir.
  Future<FileOperationResult> shareFile(String filePath) async {
    try {
      if (!await File(filePath).exists()) {
        return FileOperationResult.fail('El archivo no existe');
      }

      // API de share_plus 10.x: usar SharePlus directamente
      await Share.shareXFiles([XFile(filePath)]);

      return FileOperationResult.ok(message: 'Compartido exitosamente');
    } catch (e) {
      return FileOperationResult.fail('Error al compartir: ${e.toString()}');
    }
  }

  /// Abre un archivo con una aplicación externa compatible.
  ///
  /// [filePath] - Ruta del archivo a abrir.
  Future<FileOperationResult> openFile(String filePath) async {
    try {
      final result = await OpenFile.open(filePath);

      if (result.type == ResultType.done) {
        return FileOperationResult.ok(message: 'Archivo abierto');
      } else {
        return FileOperationResult.fail(
            'No se puede abrir el archivo: ${result.message}');
      }
    } catch (e) {
      return FileOperationResult.fail('Error al abrir: ${e.toString()}');
    }
  }

  /// Elimina múltiples archivos o carpetas en lote.
  ///
  /// [paths] - Lista de rutas a eliminar.
  Future<FileOperationResult> deleteMultiple(List<String> paths) async {
    int successCount = 0;
    int failCount = 0;

    for (final p in paths) {
      final result = await delete(p);
      if (result.success) {
        successCount++;
      } else {
        failCount++;
      }
    }

    if (failCount == 0) {
      return FileOperationResult.ok(
          message: '$successCount elemento(s) eliminado(s)');
    } else if (successCount == 0) {
      return FileOperationResult.fail(
          'No se pudo eliminar ningún archivo');
    } else {
      return FileOperationResult.ok(
          message: '$successCount eliminado(s), $failCount con error');
    }
  }

  /// Copia un archivo con manejo de nombres duplicados.
  Future<void> _copyFile(String sourcePath, String destPath) async {
    String finalDestPath = destPath;

    // Si el archivo destino ya existe, agregar sufijo
    if (await File(finalDestPath).exists()) {
      final ext = path.extension(destPath);
      final nameNoExt = path.basenameWithoutExtension(destPath);
      final dir = path.dirname(destPath);

      int counter = 1;
      while (await File(finalDestPath).exists()) {
        finalDestPath = path.join(dir, '$nameNoExt ($counter)$ext');
        counter++;
      }
    }

    await File(sourcePath).copy(finalDestPath);
  }

  /// Copia un directorio recursivamente.
  Future<void> _copyDirectory(String sourcePath, String destPath) async {
    final sourceDir = Directory(sourcePath);
    final destDir = Directory(destPath);

    if (!await destDir.exists()) {
      await destDir.create(recursive: true);
    }

    await for (final entity in sourceDir.list()) {
      final entityName = path.basename(entity.path);
      final destEntityPath = path.join(destPath, entityName);

      if (entity is File) {
        await entity.copy(destEntityPath);
      } else if (entity is Directory) {
        await _copyDirectory(entity.path, destEntityPath);
      }
    }
  }
}
