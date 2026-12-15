import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import '../../contracts/reference_vectorizer.dart';
import '../../reference_document.dart';

/// Commit each converted part separately so a retry skips completed work.
/// A proposed SVG is already vectorized; pending raster edits stay untouched.
Future<void> convertReferenceBoard(
  ReferenceBoard board, {
  required ReferenceVectorizer? vectorizer,
  required Future<ReferenceBoard> Function(ReferenceBoard) checkCutouts,
  required Future<Uint8List> Function(String, Rect) cropImage,
  required Future<void> Function(ReferenceBoard) save,
  required bool Function() active,
  void Function(int element, int total)? progress,
}) async {
  if (!active()) return;
  final image = board.image;
  if (image == null) throw StateError('Missing approved image');

  Future<String> trace(Uint8List bytes) async {
    if (vectorizer == null) throw StateError('Vector conversion unavailable');
    return vectorizer.trace(bytes);
  }

  var converted = await checkCutouts(board);
  if (!active()) return;
  if (board.parts.isEmpty && board.wholeSvg == null) {
    final svg = await trace(base64Decode(image));
    if (!active()) return;
    await save(board.copyWith(wholeSvg: svg));
    return;
  }

  for (var index = 0; index < converted.parts.length; index++) {
    if (!active()) return;
    progress?.call(index + 1, converted.parts.length);
    final part = converted.parts[index];
    if (part.svg != null) continue;
    var svg = part.svgCandidate;
    if (svg == null) {
      final png = part.image == null
          ? await cropImage(image, part.crop)
          : base64Decode(part.image!);
      if (!active()) return;
      svg = await trace(png);
      if (!active()) return;
    }
    final parts = [...converted.parts];
    parts[index] = part.proposeSvg(svg).acceptSvg();
    converted = converted.copyWith(parts: parts);
    await save(converted);
  }
}
