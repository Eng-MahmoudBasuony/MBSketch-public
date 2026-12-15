import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import '../../contracts/reference_vectorizer.dart';
import '../../reference_document.dart';

/// Tracing proposes replacements. The approved SVG survives until acceptance.
Future<ReferenceBoard?> traceReferenceRegions(
  ReferenceBoard board, {
  required ReferenceVectorizer vectorizer,
  required Future<ReferenceBoard> Function(ReferenceBoard) checkCutouts,
  required Future<Uint8List> Function(String, Rect) cropImage,
  required bool Function() active,
}) async {
  if (!board.approved ||
      board.image == null ||
      board.parts.isEmpty ||
      board.parts.any((p) => p.candidate != null)) {
    throw StateError('Approve image revisions first');
  }
  final isolated = await checkCutouts(board);
  if (!active()) return null;
  final parts = <ReferencePart>[];
  for (final part in isolated.parts) {
    final legacy =
        part.svg?.contains('data-mbsketch-trace="vtracer-0.6.4"') ?? false;
    if ((part.svg != null && !legacy) || part.svgCandidate != null) {
      parts.add(part);
      continue;
    }
    final png = part.image == null
        ? await cropImage(board.image!, part.crop)
        : base64Decode(part.image!);
    if (!active()) return null;
    final svg = await vectorizer.trace(png);
    if (!active()) return null;
    parts.add(part.proposeSvg(svg));
  }
  return isolated.copyWith(parts: parts);
}
