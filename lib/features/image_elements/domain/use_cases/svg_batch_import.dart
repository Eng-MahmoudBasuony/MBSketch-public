import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';

class SvgImportFile {
  const SvgImportFile(this.name, this.read);
  final String name;
  final Future<Uint8List> Function() read;
}

class SvgBatchResult {
  SvgBatchResult(
    Iterable<Graphic> graphics,
    Iterable<String> failed,
    Iterable<String> warnings,
  ) : graphics = List.unmodifiable(graphics),
      failed = List.unmodifiable(failed),
      warnings = List.unmodifiable(warnings);
  final List<Graphic> graphics;
  final List<String> failed, warnings;
}

/// Validate sequentially to avoid decoding every selected image at once.
Future<SvgBatchResult> prepareSvgBatch(
  List<SvgImportFile> files,
  ArtworkStore store,
) async {
  final graphics = <Graphic>[], failed = <String>[], warnings = <String>[];
  for (final file in files) {
    try {
      final graphic = Graphic(
        name: file.name,
        svg: utf8.decode(await file.read()),
      );
      final artwork = await store.load(graphic);
      final size = artwork.size;
      if (!size.width.isFinite ||
          !size.height.isFinite ||
          size.width <= 0 ||
          size.height <= 0) {
        throw const FormatException('Invalid SVG dimensions');
      }
      final width = math.min(250.0, size.width);
      graphics.add(
        graphic.copyWith(
          width: width,
          height: width * size.height / size.width,
        ),
      );
      if (artwork.warnings.isNotEmpty) warnings.add(file.name);
    } catch (_) {
      failed.add(file.name);
    }
  }
  return SvgBatchResult(graphics, failed, warnings);
}
