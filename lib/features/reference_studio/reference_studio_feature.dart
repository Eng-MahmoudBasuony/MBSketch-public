import 'package:flutter/material.dart';

import '../../core/document/domain/project.dart';
import '../../core/generation/contracts/reference_image_ai.dart';
import '../../core/generation/contracts/studio_ai.dart';
import '../../core/rendering/artwork.dart';
import '../design_profiles/domain/design_profile.dart';
import '../technical_studio/application/technical_board_composer.dart';
import '../technical_studio/application/technical_board_production.dart';
import 'application/animation/reference_animation_production.dart';
import 'application/reference_cubit.dart';
import 'data/reference_archive_destination.dart';
import 'data/reference_services.dart';
import 'domain/reference_region_policy.dart';
import 'presentation/reference_editor/reference_editor_navigation.dart';

Future<List<Scene>?> openReferenceStudio(
  BuildContext context, {
  required String projectId,
  required StudioAi planner,
  required String model,
  required Size canvas,
  required ArtworkStore artworks,
  String? initialReference,
  DesignProfile? initialProfile,
  String Function()? modelProvider,
  Future<List<Scene>?> Function()? onOpenScriptStudio,
}) async {
  ReferenceImageAi? ownedImages;
  ReferenceCubit? ownedCubit;
  try {
    final services = await createReferenceServices(
      regionPurpose: ReferenceRegionPurpose.completeTeachingUnits,
    );
    final (repository, images) = services;
    ownedImages = images;
    final vectorizer = createReferenceVectorizer();
    final cubit = ownedCubit = ReferenceCubit(
      projectId: projectId,
      repository: repository,
      images: images,
      writeArchive: saveReferenceSvgArchive,
      planner: planner,
      model: model,
      initialReference: initialReference,
      initialProfile: initialProfile,
      modelProvider: modelProvider,
      vectorizer: vectorizer,
      animationProduction: ReferenceAnimationProduction(
        repository: repository,
        images: images,
        planner: planner,
        vectorizer: vectorizer,
        artworks: artworks,
      ),
      technical: TechnicalBoardProduction(
        planner,
        TechnicalBoardComposer(artworks),
      ),
      canvas: canvas,
      initialTechnicalStyle: true,
    );
    if (!context.mounted) {
      return null;
    }
    return await showReferenceStudioDialog(
      context,
      cubit: cubit,
      canvas: canvas,
      onOpenScriptStudio: onOpenScriptStudio,
    );
  } finally {
    if (ownedCubit case final cubit?) {
      await cubit.close();
    } else {
      await ownedImages?.close();
    }
  }
}
