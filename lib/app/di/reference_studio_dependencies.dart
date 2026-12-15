import 'package:flutter/material.dart';

import '../../core/document/domain/project.dart';
import '../../core/generation/contracts/reference_image_ai.dart';
import '../../core/generation/contracts/studio_ai.dart';
import '../../core/rendering/artwork.dart';
import '../../features/design_profiles/domain/design_profile.dart';
import '../../features/reference_studio/data/reference_archive_destination.dart';
import '../../features/reference_studio/data/reference_services.dart';
import '../../features/reference_studio/domain/animation/reference_animation_production.dart';
import '../../features/reference_studio/domain/reference_region_policy.dart';
import '../../features/reference_studio/domain/sessions/reference_cubit.dart';
import '../../features/technical_studio/domain/composition/technical_board_composer.dart';
import '../../features/technical_studio/domain/composition/technical_board_production.dart';

Future<List<Scene>?> withReferenceStudio({
  required String projectId,
  required StudioAi planner,
  required String model,
  required Size canvas,
  required ArtworkStore artworks,
  String? initialReference,
  DesignProfile? initialProfile,
  String Function()? modelProvider,
  required Future<List<Scene>?> Function(ReferenceCubit) show,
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
    return await show(cubit);
  } finally {
    if (ownedCubit case final cubit?) {
      await cubit.close();
    } else {
      await ownedImages?.close();
    }
  }
}
