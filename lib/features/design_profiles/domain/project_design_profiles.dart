import '../../../core/document/domain/project.dart';
import 'design_profile.dart';

const projectDesignProfilesKey = 'FlutterDesignProfiles';

/// Packs each profile once per project. Scene references carry only its content
/// key; unrelated source fields, IDs, artwork, timing and audio stay intact.
DoodleProject embedSceneDesignProfiles(
  DoodleProject project,
  List<Scene> scenes,
) {
  final existing = project.sourceJson[projectDesignProfilesKey];
  final profiles = <String, dynamic>{
    if (existing is Map) ...Map<String, dynamic>.from(existing),
  };
  var changed = false;
  final packed = <Scene>[];
  for (final scene in scenes) {
    final raw = scene.sourceJson['MBSketchStudio'];
    if (raw is! Map || raw['designProfile'] == null) {
      packed.add(scene);
      continue;
    }
    final profile = DesignProfile.fromJson(raw['designProfile']);
    final key = profile.artworkKey;
    // Store full snapshot identity, including typography/name, independently
    // from artwork identity (which deliberately ignores those fields).
    final snapshotKey = '${profile.id}_${profileSnapshotDigest(profile)}';
    profiles[snapshotKey] = profile.toJson();
    final metadata = Map<String, dynamic>.from(raw)..remove('designProfile');
    metadata['designProfileKey'] = snapshotKey;
    metadata['drawingStyleKey'] = key;
    packed.add(
      scene.copyWith(
        sourceJson: {...scene.sourceJson, 'MBSketchStudio': metadata},
      ),
    );
    changed = true;
  }
  return project.copyWith(
    scenes: packed,
    sourceJson: changed
        ? {...project.sourceJson, projectDesignProfilesKey: profiles}
        : project.sourceJson,
  );
}

DesignProfile? sceneDesignProfile(DoodleProject project, Scene scene) {
  final raw = scene.sourceJson['MBSketchStudio'];
  if (raw is! Map) return null;
  if (raw['designProfile'] != null) {
    return DesignProfile.fromJson(raw['designProfile']);
  }
  final catalog = project.sourceJson[projectDesignProfilesKey];
  final key = raw['designProfileKey'];
  if (key == null) return null;
  if (catalog is! Map || catalog[key] == null) {
    throw const FormatException('Missing project design profile');
  }
  final profile = DesignProfile.fromJson(catalog[key]);
  if (key != '${profile.id}_${profileSnapshotDigest(profile)}') {
    throw const FormatException('Invalid project design profile');
  }
  return profile;
}

/// Standalone scenes (saved templates) must carry the snapshot with them rather
/// than retain a link into a different project's private profile book.
Scene portableDesignProfileScene(DoodleProject project, Scene scene) {
  final profile = sceneDesignProfile(project, scene);
  if (profile == null) return scene;
  final original = scene.sourceJson['MBSketchStudio'];
  final metadata = Map<String, dynamic>.from(original as Map)
    ..remove('designProfileKey')
    ..remove('drawingStyleKey');
  metadata['designProfile'] = profile.toJson();
  return scene.copyWith(
    sourceJson: {...scene.sourceJson, 'MBSketchStudio': metadata},
  );
}
