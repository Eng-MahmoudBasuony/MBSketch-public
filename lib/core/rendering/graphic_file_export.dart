import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:archive/archive.dart';

import '../document/domain/project.dart';
import '../document/domain/raster_artwork.dart';
import 'artwork.dart';

class GraphicFile {
  const GraphicFile(this.name, this.mimeType, this.bytes);
  final String name, mimeType;
  final Uint8List bytes;
}

bool canSaveGraphicFile(Graphic g) => rasterArtwork(g) != null || g.svg != null;

String _name(String name) {
  final safe = name
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_')
      .replaceFirst(
        RegExp(r'\.(svg|png|jpe?g|webp)$', caseSensitive: false),
        '',
      )
      .trim();
  return safe.isEmpty || safe == '.' || safe == '..' ? 'artwork' : safe;
}

/// Save the stored asset, without converting vectors to pixels or applying
/// scene position/rotation. A raster region exports only its own crop.
Future<GraphicFile> graphicFile(Graphic g, ArtworkStore store) async {
  final name = _name(g.name);
  final raster = rasterArtwork(g);
  if (raster == null) {
    if (g.svg == null) throw StateError('No image source');
    return GraphicFile(
      '$name.svg',
      'image/svg+xml',
      Uint8List.fromList(utf8.encode(g.svg!)),
    );
  }
  final bytes = rasterBytes(raster);
  if (rasterCrop(raster) == const Rect.fromLTWH(0, 0, 1, 1)) {
    final jpeg = bytes[0] == 255 && bytes[1] == 216;
    return GraphicFile(
      jpeg ? '$name.jpg' : '$name.png',
      jpeg ? 'image/jpeg' : 'image/png',
      bytes,
    );
  }
  final art = await store.load(g);
  final image = await art.picture.toImage(
    art.size.width.ceil(),
    art.size.height.ceil(),
  );
  try {
    final data = await image.toByteData(format: ImageByteFormat.png);
    if (data == null) throw StateError('PNG encoding failed');
    return GraphicFile(
      '$name.png',
      'image/png',
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  } finally {
    image.dispose();
  }
}

/// Multiple elements remain independent original-format files in one download.
Future<GraphicFile> selectedGraphicFiles(
  List<Graphic> graphics,
  ArtworkStore store,
) async {
  if (graphics.isEmpty || graphics.any((g) => !canSaveGraphicFile(g))) {
    throw StateError('Select image artwork');
  }
  if (graphics.length == 1) return graphicFile(graphics.single, store);
  final archive = Archive();
  for (var i = 0; i < graphics.length; i++) {
    final file = await graphicFile(graphics[i], store);
    archive.addFile(
      ArchiveFile('${i + 1}-${file.name}', file.bytes.length, file.bytes),
    );
  }
  return GraphicFile(
    'MBSketch-artwork.zip',
    'application/zip',
    Uint8List.fromList(ZipEncoder().encode(archive)),
  );
}
