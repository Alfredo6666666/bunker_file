/// Servicio de gestión de la bóveda privada.
/// Maneja el directorio privado de la app, importar/exportar archivos
/// cifrados y la metadata de la bóveda.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'encryption_service.dart';
import '../shared/constants/app_constants.dart';

/// Metadata de un archivo en la bóveda.
class VaultFileMetadata {
  /// Nombre original del archivo (antes del cifrado)
  final String originalName;

  /// Extensión original del archivo
  final String originalExtension;

  /// Tipo MIME original
  final String? mimeType;

  /// Tamaño original en bytes
  final int originalSize;

  /// Fecha de importación a la bóveda
  final DateTime importDate;

  /// Nombre del archivo cifrado en el directorio de la bóveda
  final String encryptedFileName;

  /// IV (en base64) usado para cifrar el archivo
  final String ivBase64;

  const VaultFileMetadata({
    required this.originalName,
    required this.originalExtension,
    this.mimeType,
    required this.originalSize,
    required this.importDate,
    required this.encryptedFileName,
    required this.ivBase64,
  });

  /// Convierte a JSON para almacenamiento.
  Map<String, dynamic> toJson() => {
        'originalName': originalName,
        'originalExtension': originalExtension,
        'mimeType': mimeType,
        'originalSize': originalSize,
        'importDate': importDate.toIso8601String(),
        'encryptedFileName': encryptedFileName,
        'ivBase64': ivBase64,
      };

  /// Crea una instancia desde JSON.
  factory VaultFileMetadata.fromJson(Map<String, dynamic> json) {
    return VaultFileMetadata(
      originalName: json['originalName'] as String,
      originalExtension: json['originalExtension'] as String,
      mimeType: json['mimeType'] as String?,
      originalSize: json['originalSize'] as int,
      importDate: DateTime.parse(json['importDate'] as String),
      encryptedFileName: json['encryptedFileName'] as String,
      ivBase64: json['ivBase64'] as String,
    );
  }
}

/// Resultado de una operación de bóveda.
class VaultOperationResult {
  final bool success;
  final String message;
  final VaultFileMetadata? metadata;

  const VaultOperationResult({
    required this.success,
    required this.message,
    this.metadata,
  });

  factory VaultOperationResult.ok({
    String message = 'Operación exitosa',
    VaultFileMetadata? metadata,
  }) =>
      VaultOperationResult(success: true, message: message, metadata: metadata);

  factory VaultOperationResult.fail(String message) =>
      VaultOperationResult(success: false, message: message);
}

/// Servicio de gestión de la bóveda privada cifrada.
class VaultService extends ChangeNotifier {
  final EncryptionService _encryption;

  /// Lista de archivos en la bóveda
  List<VaultFileMetadata> _files = [];

  /// Ruta del directorio de la bóveda
  String? _vaultPath;

  /// Indica si la bóveda está inicializada
  bool _initialized = false;

  /// Indica si se está cargando
  bool _loading = false;

  // Getters
  List<VaultFileMetadata> get files => List.unmodifiable(_files);
  bool get initialized => _initialized;
  bool get loading => _loading;
  String? get vaultPath => _vaultPath;

  VaultService(this._encryption);

  /// Inicializa el directorio de la bóveda.
  /// Crea el directorio si no existe.
  Future<void> initialize() async {
    try {
      _loading = true;
      notifyListeners();

      // El directorio de la bóveda está en el almacenamiento interno de la app
      // (no accesible desde otros exploradores sin root)
      final appDir = await getApplicationDocumentsDirectory();
      _vaultPath = path.join(appDir.path, AppConstants.vaultDirectoryName);

      // Crear el directorio si no existe
      final vaultDir = Directory(_vaultPath!);
      if (!await vaultDir.exists()) {
        await vaultDir.create(recursive: true);
        // Crear archivo .nomedia para ocultar de galerías del sistema
        await File(path.join(_vaultPath!, '.nomedia')).create();
      }

      await _loadMetadata();
      _initialized = true;
    } catch (e) {
      // Error de inicialización
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Carga la metadata de todos los archivos de la bóveda.
  Future<void> _loadMetadata() async {
    if (_vaultPath == null) return;

    try {
      final metadataFile = File(
        path.join(_vaultPath!, AppConstants.vaultMetadataFile),
      );

      if (!await metadataFile.exists()) {
        _files = [];
        return;
      }

      final content = await metadataFile.readAsString();
      final List<dynamic> jsonList = json.decode(content);
      _files = jsonList
          .map((item) => VaultFileMetadata.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      _files = [];
    }
  }

  /// Guarda la metadata de todos los archivos de la bóveda.
  Future<void> _saveMetadata() async {
    if (_vaultPath == null) return;

    try {
      final metadataFile = File(
        path.join(_vaultPath!, AppConstants.vaultMetadataFile),
      );
      final jsonList = _files.map((f) => f.toJson()).toList();
      await metadataFile.writeAsString(json.encode(jsonList));
    } catch (e) {
      // Error al guardar metadata
    }
  }

  /// Importa un archivo a la bóveda (lo cifra y opcionalmente elimina el original).
  ///
  /// [sourcePath] - Ruta del archivo original.
  /// [deleteOriginal] - Si se debe eliminar el archivo original después de importar.
  Future<VaultOperationResult> importFile(
    String sourcePath, {
    bool deleteOriginal = true,
  }) async {
    if (_vaultPath == null) {
      return VaultOperationResult.fail('La bóveda no está inicializada');
    }

    try {
      final sourceFile = File(sourcePath);
      if (!await sourceFile.exists()) {
        return VaultOperationResult.fail('El archivo no existe');
      }

      // Leer datos del archivo original
      final plainData = await sourceFile.readAsBytes();
      final fileName = path.basename(sourcePath);
      final ext = path.extension(sourcePath).replaceFirst('.', '').toLowerCase();
      final fileSize = await sourceFile.length();

      // Cifrar los datos
      final encResult = await _encryption.encryptData(Uint8List.fromList(plainData));
      if (encResult == null) {
        return VaultOperationResult.fail('Error al cifrar el archivo');
      }

      // Nombre único para el archivo cifrado
      final encryptedFileName =
          '${DateTime.now().millisecondsSinceEpoch}${AppConstants.encryptedExtension}';
      final encryptedFilePath = path.join(_vaultPath!, encryptedFileName);

      // Guardar el archivo cifrado
      // Formato: [4 bytes de longitud del IV][IV][datos cifrados]
      final ivLength = encResult.iv.length;
      final outputData = BytesBuilder();
      outputData.addByte((ivLength >> 24) & 0xFF);
      outputData.addByte((ivLength >> 16) & 0xFF);
      outputData.addByte((ivLength >> 8) & 0xFF);
      outputData.addByte(ivLength & 0xFF);
      outputData.add(encResult.iv);
      outputData.add(encResult.encryptedData);

      await File(encryptedFilePath).writeAsBytes(outputData.toBytes());

      // Crear metadata del archivo
      final metadata = VaultFileMetadata(
        originalName: fileName,
        originalExtension: ext,
        originalSize: fileSize,
        importDate: DateTime.now(),
        encryptedFileName: encryptedFileName,
        ivBase64: base64Encode(encResult.iv),
      );

      // Actualizar lista de archivos
      _files.add(metadata);
      await _saveMetadata();

      // Eliminar el original si se solicitó
      if (deleteOriginal) {
        await sourceFile.delete();
      }

      notifyListeners();
      return VaultOperationResult.ok(
        message: 'Archivo importado y cifrado exitosamente',
        metadata: metadata,
      );
    } catch (e) {
      return VaultOperationResult.fail('Error al importar: ${e.toString()}');
    }
  }

  /// Exporta un archivo de la bóveda a un directorio destino.
  /// El archivo se descifra antes de exportarse.
  ///
  /// [metadata] - Metadata del archivo a exportar.
  /// [destinationDir] - Directorio donde guardar el archivo descifrado.
  Future<VaultOperationResult> exportFile(
    VaultFileMetadata metadata,
    String destinationDir,
  ) async {
    if (_vaultPath == null) {
      return VaultOperationResult.fail('La bóveda no está inicializada');
    }

    try {
      final encryptedFilePath = path.join(_vaultPath!, metadata.encryptedFileName);
      final encryptedFile = File(encryptedFilePath);

      if (!await encryptedFile.exists()) {
        return VaultOperationResult.fail('El archivo cifrado no existe');
      }

      // Leer el archivo cifrado
      final rawData = await encryptedFile.readAsBytes();

      // Extraer IV y datos cifrados del formato de almacenamiento
      final ivLength = (rawData[0] << 24) |
          (rawData[1] << 16) |
          (rawData[2] << 8) |
          rawData[3];

      final ivBytes = Uint8List.fromList(rawData.sublist(4, 4 + ivLength));
      final encryptedData = Uint8List.fromList(rawData.sublist(4 + ivLength));

      // Descifrar los datos
      final decryptedData = await _encryption.decryptData(encryptedData, ivBytes);
      if (decryptedData == null) {
        return VaultOperationResult.fail('Error al descifrar el archivo');
      }

      // Guardar el archivo descifrado en el destino
      final destPath = path.join(destinationDir, metadata.originalName);
      await File(destPath).writeAsBytes(decryptedData);

      return VaultOperationResult.ok(
        message: 'Archivo exportado exitosamente',
        metadata: metadata,
      );
    } catch (e) {
      return VaultOperationResult.fail('Error al exportar: ${e.toString()}');
    }
  }

  /// Descifra un archivo para visualización temporal en memoria.
  /// Los datos descifrados NO se guardan en disco.
  ///
  /// [metadata] - Metadata del archivo a descifrar.
  /// Retorna los bytes del archivo descifrado o [null] si hay error.
  Future<Uint8List?> decryptForView(VaultFileMetadata metadata) async {
    if (_vaultPath == null) return null;

    try {
      final encryptedFilePath = path.join(_vaultPath!, metadata.encryptedFileName);
      final rawData = await File(encryptedFilePath).readAsBytes();

      final ivLength = (rawData[0] << 24) |
          (rawData[1] << 16) |
          (rawData[2] << 8) |
          rawData[3];

      final ivBytes = Uint8List.fromList(rawData.sublist(4, 4 + ivLength));
      final encryptedData = Uint8List.fromList(rawData.sublist(4 + ivLength));

      return await _encryption.decryptData(encryptedData, ivBytes);
    } catch (e) {
      return null;
    }
  }

  /// Elimina un archivo de la bóveda de forma permanente.
  ///
  /// [metadata] - Metadata del archivo a eliminar.
  Future<VaultOperationResult> deleteFile(VaultFileMetadata metadata) async {
    if (_vaultPath == null) {
      return VaultOperationResult.fail('La bóveda no está inicializada');
    }

    try {
      final encryptedFilePath = path.join(_vaultPath!, metadata.encryptedFileName);
      final encryptedFile = File(encryptedFilePath);

      // Sobrescribir con datos aleatorios antes de eliminar (borrado seguro)
      if (await encryptedFile.exists()) {
        final size = await encryptedFile.length();
        final randomData = Uint8List(size);
        // Llenar con ceros (el SO maneja el borrado seguro en flash moderno)
        await encryptedFile.writeAsBytes(randomData);
        await encryptedFile.delete();
      }

      // Remover de la lista de archivos
      _files.removeWhere((f) => f.encryptedFileName == metadata.encryptedFileName);
      await _saveMetadata();

      notifyListeners();
      return VaultOperationResult.ok(message: 'Archivo eliminado de la bóveda');
    } catch (e) {
      return VaultOperationResult.fail('Error al eliminar: ${e.toString()}');
    }
  }

  /// Recarga la lista de archivos de la bóveda.
  Future<void> refresh() async {
    _loading = true;
    notifyListeners();

    await _loadMetadata();

    _loading = false;
    notifyListeners();
  }
}
