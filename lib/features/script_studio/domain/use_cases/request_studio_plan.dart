import 'dart:convert';

import '../../../../core/generation/contracts/studio_ai.dart';
import '../../../design_profiles/domain/generation/profile_ai_generation.dart';
import '../studio_asset_catalog.dart';
import '../studio_document.dart';
import '../studio_schema.dart';
import 'prepare_studio_plan.dart';
import 'revise_studio_scene.dart';

/// Both planning modes share the model snapshot and catalog for one request.
final class RequestStudioPlan {
  const RequestStudioPlan({
    required this.ai,
    required this.document,
    required this.catalog,
    required this.model,
    required this.effort,
    required this.aspectRatio,
    required this.active,
  });
  final StudioAi ai;
  final StudioDocument document;
  final StudioAssetCatalog catalog;
  final String model, effort;
  final double aspectRatio;
  final bool Function() active;

  Future<StudioDocument?> plan(
    String script,
    String brief,
    int sceneCount,
  ) async {
    final candidates = catalog.planningAssets(
      '$script $brief',
      document.nextDesign.style,
      artworkKey: document.profile?.artworkKey,
    );
    final response = await generateProfileJson(
      ai,
      profile: document.profile,
      instructions:
          '${studioPlanningInstructions(document.nextDesign.style)}${sceneCount == 0 ? '' : ' Return exactly $sceneCount complete scenes, preserving all narration in order.'}',
      prompt: jsonEncode({
        'script': script,
        'brief': brief,
        'style': document.nextDesign.style,
        'aspectRatio': aspectRatio,
        'library': candidates.map((a) => a.summary).toList(),
      }),
      schema: studioPlanSchema,
      model: model,
      effort: effort,
    );
    if (!active()) return null;
    return prepareStudioPlan(
      document: document,
      response: response,
      script: script,
      brief: brief,
      sceneCount: sceneCount,
      aspectRatio: aspectRatio,
      candidates: candidates,
      available: catalog.availableAssets,
    );
  }

  Future<StudioDocument?> revise(StudioScene scene, String instruction) async {
    final candidates = catalog.planningAssets(
      '${scene.visual} $instruction',
      document.drawingStyle,
      artworkKey: document.drawingArtworkKey,
    );
    final result = await generateProfileJson(
      ai,
      profile: document.drawingProfile,
      instructions:
          '${studioPlanningInstructions(document.drawingStyle)} Return exactly one revised scene. Keep matching existing asset IDs, concepts and text unless changes are requested.',
      prompt: jsonEncode({
        'summary': document.summary,
        'brief': document.brief,
        'scene': scene.toJson(),
        'revision': instruction,
        'aspectRatio': aspectRatio,
        'library': [
          ...candidates.map((a) => a.summary),
          ...scene.elements
              .where((e) => !e.isText && document.assetFor(e) != null)
              .map((e) => document.assetFor(e)!.summary),
        ],
      }),
      schema: studioPlanSchema,
      model: model,
      effort: effort,
    );
    if (!active()) return null;
    return reviseStudioScene(
      scene: scene,
      document: document,
      availableAssets: catalog.availableAssets,
      aspectRatio: aspectRatio,
      result: result,
    );
  }
}
