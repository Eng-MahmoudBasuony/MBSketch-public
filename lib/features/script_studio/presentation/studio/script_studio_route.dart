import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../app/di/script_studio_dependencies.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../reference_studio/presentation/reference_editor/reference_studio_route.dart';
import '../../domain/studio_project_inputs.dart';
import 'studio_navigation.dart';

Future<List<Scene>?> openScriptStudio(
  BuildContext context,
  DoodleProject project,
  ArtworkStore artworks, {
  bool startWithReference = false,
}) async {
  final inputs = StudioProjectInputs.fromProject(project);
  final cubit = await createScriptStudioSession(
    project,
    artworks,
    inputs: inputs,
  );
  try {
    if (!context.mounted) {
      return null;
    }
    Future<List<Scene>?> showScript() => showScriptStudioDialog(
      context,
      cubit: cubit,
      settings: project.settings,
      artworks: artworks,
      existingSceneIds: inputs.existingSceneIds,
      visualReference: inputs.visualReference,
    );

    if (!startWithReference) return await showScript();
    await cubit.load();
    if (!context.mounted) return null;
    return await openReferenceStudio(
      context,
      projectId: project.id,
      planner: cubit.ai,
      model: cubit.state.model,
      modelProvider: () => cubit.state.model,
      canvas: project.settings.size,
      artworks: artworks,
      initialProfile: inputs.initialProfile,
      initialReference: inputs.visualReference,
      onOpenScriptStudio: showScript,
    );
  } finally {
    await cubit.close();
  }
}
