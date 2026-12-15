import 'package:flutter/material.dart';

import '../../../../app/di/reference_studio_dependencies.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/generation/contracts/studio_ai.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../design_profiles/domain/design_profile.dart';
import 'reference_editor_navigation.dart';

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
  return withReferenceStudio(
    projectId: projectId,
    planner: planner,
    model: model,
    canvas: canvas,
    artworks: artworks,
    initialReference: initialReference,
    initialProfile: initialProfile,
    modelProvider: modelProvider,
    show: (cubit) async {
      if (!context.mounted) {
        return null;
      }
      return await showReferenceStudioDialog(
        context,
        cubit: cubit,
        canvas: canvas,
        onOpenScriptStudio: onOpenScriptStudio,
      );
    },
  );
}
