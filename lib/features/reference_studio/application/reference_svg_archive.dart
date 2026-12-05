import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../domain/reference_document.dart';

typedef ReferenceArchiveWriter = Future<void> Function(
  ReferenceSvgArchive archive,
);

/// Original SVG bytes and normalized placement stay together in one archive.
class ReferenceSvgArchive {
  const ReferenceSvgArchive(this.bytes);
  final Uint8List bytes;
  String get fileName => 'scene-svg-elements.zip';
  String get mimeType => 'application/zip';

  factory ReferenceSvgArchive.fromBoard(ReferenceBoard board) {
    final archive = Archive();
    final manifest = <Map<String, dynamic>>[];
    for (final (index, part) in board.parts.indexed) {
      final svg = part.svg;
      if (svg == null) continue;
      final name = '${(index + 1).toString().padLeft(2, '0')}_element.svg';
      final bytes = utf8.encode(svg);
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
      manifest.add({
        'file': name,
        'name': part.name,
        'crop': [
          part.crop.left,
          part.crop.top,
          part.crop.width,
          part.crop.height,
        ],
      });
    }
    final metadata = utf8.encode(
      jsonEncode({
        'board': board.title,
        'coordinates': 'normalized, top-left',
        'elements': manifest,
      }),
    );
    archive.addFile(ArchiveFile('placement.json', metadata.length, metadata));
    return ReferenceSvgArchive(
      Uint8List.fromList(ZipEncoder().encode(archive)),
    );
  }
}
