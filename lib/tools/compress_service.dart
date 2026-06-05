import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

class CompressService {
  static String suggestZipName(List<String> filePaths) {
    if (filePaths.isEmpty) return 'archivo.zip';
    if (filePaths.length == 1) {
      final name = p.basenameWithoutExtension(filePaths.first);
      return '$name.zip';
    }
    final parent = p.basename(p.dirname(filePaths.first));
    return '${parent}_comprimido.zip';
  }

  Future<void> createZip(List<String> filePaths, String destPath) async {
    final encoder = ZipFileEncoder();
    encoder.create(destPath);
    for (final path in filePaths) {
      final stat = await FileStat.stat(path);
      if (stat.type == FileSystemEntityType.directory) {
        encoder.addDirectory(Directory(path));
      } else {
        encoder.addFile(File(path));
      }
    }
    encoder.close();
  }

  Future<List<String>> listContents(String zipPath) async {
    final bytes = await File(zipPath).readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);
    return archive.map((file) => file.name).toList();
  }

  Future<void> extractZip(String zipPath, String destDir) async {
    final bytes = await File(zipPath).readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);
    
    for (final file in archive) {
      final filename = file.name;
      if (file.isFile) {
        final data = file.content as List<int>;
        final outFile = File(p.join(destDir, filename));
        await outFile.create(recursive: true);
        await outFile.writeAsBytes(data);
      } else {
        await Directory(p.join(destDir, filename)).create(recursive: true);
      }
    }
  }
}
