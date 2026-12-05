import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/document/domain/project.dart';
import '../../core/rendering/artwork.dart';
import '../reference_studio/reference_studio_feature.dart';
import 'application/studio_cubit.dart';
import 'data/studio_ai.dart';
import 'data/studio_preferences.dart';
import 'data/studio_repository.dart';
import 'domain/studio_project_inputs.dart';
import 'presentation/studio/studio_navigation.dart';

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

/// Composition boundary: the Cubit takes ownership only after construction.
Future<StudioCubit> createScriptStudioSession(
  DoodleProject project,
  ArtworkStore artworks, {
  StudioProjectInputs? inputs,
  Future<StudioRepository> Function() repositoryFactory =
      createStudioRepository,
  Future<StudioAi> Function() aiFactory = createStudioAi,
}) async {
  final repository = await repositoryFactory();
  final ai = await aiFactory();
  try {
    return StudioCubit(
      preferences: PreferencesStudioStore(),
      repository: repository,
      ai: ai,
      initialProfile:
          (inputs ?? StudioProjectInputs.fromProject(project)).initialProfile,
      projectId: project.id,
      size: project.settings.size,
      artworks: artworks,
    );
  } catch (_) {
    await ai.close();
    rethrow;
  }
}
