import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/document/domain/raster_artwork.dart';
import '../../../../../core/generation/contracts/reference_image_ai.dart';
import '../../processing/reference_cutout.dart';
import '../../reference_document.dart';

Future<List<ReferencePart>?> suggestReferenceRegions({
  required ReferenceBoard board,
  required bool approvedOnly,
  required List<String>? revisionIssues,
  required ReferenceImageAi images,
  required Future<String> Function() resolveModel,
  required bool Function() isObsolete,
  required Future<Uint8List> Function(String, Rect) cropImage,
}) async {
  if (!board.approved ||
      board.editableScene != null ||
      board.image == null ||
      (!approvedOnly && board.candidate != null) ||
      (revisionIssues == null && board.parts.isNotEmpty)) {
    throw StateError('Use an approved board without regions');
  }
  final selectedModel = await resolveModel();
  if (isObsolete()) return null;
  final revision = images;
  if (revisionIssues != null &&
      (revisionIssues.isEmpty || revision is! ReferenceRegionRevisionAi)) {
    throw StateError('Region revision unavailable');
  }
  final proposed = revisionIssues == null
      ? await images.regions(
          model: selectedModel,
          image: base64Decode(board.image!),
        )
      : await (revision as ReferenceRegionRevisionAi).reviseRegions(
          model: selectedModel,
          image: base64Decode(board.image!),
          narration: board.narration ?? board.sourceScript ?? '',
          issues: revisionIssues,
          previousRegions: [
            for (final part in board.parts)
              {
                'id': part.id,
                'name': part.name,
                'crop': [
                  part.crop.left,
                  part.crop.top,
                  part.crop.width,
                  part.crop.height,
                ],
                'contours': cutoutJson(part.contours),
              },
          ],
        );
  if (isObsolete()) return null;
  if (proposed.length < 2 || proposed.length > 32) {
    throw const FormatException('Invalid regions');
  }
  final parts = <ReferencePart>[];
  for (final p in proposed) {
    final crop = rasterCrop({
      'crop': [p['x'], p['y'], p['width'], p['height']],
    });
    final name = p['name'];
    if (name is! String ||
        name.trim().isEmpty ||
        name.length > 100 ||
        crop.width < .005 ||
        crop.height < .005) {
      throw const FormatException('Invalid region');
    }
    final contours = readCutoutContours(p['contours']);
    final source = contours.isEmpty
        ? null
        : await cropImage(board.image!, crop);
    if (isObsolete()) return null;
    parts.add(
      ReferencePart(
        id: newId(),
        name: name,
        crop: crop,
        cutoutSource: source == null ? null : base64Encode(source),
        contours: contours,
        automaticContours: contours.isNotEmpty,
        image: source == null
            ? null
            : base64Encode(await isolateReferencePixels(source, contours)),
      ),
    );
  }
  return parts;
}
