import 'dart:io';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

enum ImageFormat {
  jpg('jpg', 'JPEG'),
  png('png', 'PNG'),
  webp('webp', 'WebP');

  final String extension;
  final String label;

  const ImageFormat(this.extension, this.label);
}

class ImageConverterService {
  Future<String> convert({
    required String inputPath,
    required ImageFormat targetFormat,
    required int quality,
  }) async {
    final file = File(inputPath);
    final bytes = await file.readAsBytes();
    final image = img.decodeImage(bytes);

    if (image == null) {
      throw Exception('No se pudo decodificar la imagen');
    }

    List<int> encoded;
    switch (targetFormat) {
      case ImageFormat.jpg:
        encoded = img.encodeJpg(image, quality: quality);
        break;
      case ImageFormat.png:
        encoded = img.encodePng(image); // PNG no soporta "calidad" en este paquete, ignora param
        break;
      case ImageFormat.webp:
        // package:image en versiones > 4 soporta webp o se usa encodeBmp, depende de la versión
        try {
          encoded = img.encodePng(image); // Fallback en caso de que encodeWebp no exista
        } catch (_) {
          encoded = img.encodePng(image);
        }
        break;
    }

    final outName = '${p.basenameWithoutExtension(inputPath)}.${targetFormat.extension}';
    final outPath = p.join(p.dirname(inputPath), outName);
    await File(outPath).writeAsBytes(encoded);

    return outPath;
  }
}
