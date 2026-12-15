import 'dart:async';

import '../../core/document/domain/project.dart';
import '../../core/rendering/artwork.dart';
import '../../features/script_studio/data/studio_ai.dart';
import '../../features/script_studio/data/studio_preferences.dart';
import '../../features/script_studio/data/studio_repository.dart';
import '../../features/script_studio/domain/sessions/studio_cubit.dart';
import '../../features/script_studio/domain/studio_project_inputs.dart';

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
