import '../../../core/document/domain/project.dart';
import '../../design_profiles/domain/design_profile.dart';
import '../../design_profiles/domain/project_design_profiles.dart';

/// Immutable inputs captured for one studio session, not recomputed by views.
class StudioProjectInputs {
  StudioProjectInputs.fromProject(DoodleProject project)
    : initialProfile = project.scenes
          .map((scene) => sceneDesignProfile(project, scene))
          .whereType<DesignProfile>()
          .firstOrNull,
      existingSceneIds = Set.unmodifiable(
        project.scenes.map((scene) => scene.id),
      ),
      visualReference = project.scenes
          .map((scene) => scene.sourceJson['FlutterVisualReference'])
          .whereType<String>()
          .firstOrNull;

  final DesignProfile? initialProfile;
  final Set<String> existingSceneIds;
  final String? visualReference;
}
