import 'dart:convert';

import '../../../../core/document/domain/project.dart';
import '../../../../core/generation/contracts/studio_ai.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../design_profiles/domain/generation/profile_ai_generation.dart';
import '../studio_artwork_validation.dart';
import '../studio_document.dart';
import '../studio_schema.dart';

/// Keep the shape request and validation identical for first drafts and redraws.
Future<StudioAsset?> requestStudioDrawing({
  required StudioAi ai,
  required StudioDocument document,
  required StudioElement element,
  required StudioScene scene,
  required String model,
  required String effort,
  required ArtworkStore artworks,
  required bool Function() active,
  String? revision,
}) async {
  final result = await generateProfileJson(
    ai,
    profile: document.drawingProfile,
    instructions: studioIllustrationInstructions(document.drawingStyle),
    prompt: jsonEncode({
      if (revision != null) ...{
        'object': element.toJson(),
        'revision': revision,
        'previousDrawing': document.assetFor(element)?.svg,
        'story': document.summary,
        'style': document.drawingStyle,
      } else ...{
        'object': element.toJson()..remove('assetId'),
        'story': document.summary,
        'brief': document.brief,
        'scene': scene.visual,
        'style': document.drawingStyle,
      },
    }),
    schema: studioDrawingSchema,
    model: model,
    effort: effort,
  );
  if (!active()) return null;
  final asset = StudioAsset.fromDrawing(
    element,
    result,
    model: model,
    style: document.drawingStyle,
    profileKey: document.drawingArtworkKey == document.drawingStyle
        ? ''
        : document.drawingArtworkKey,
  );
  final art = await artworks.load(Graphic(svg: asset.svg));
  validateStudioArtwork(art);

  return active() ? asset : null;
}
