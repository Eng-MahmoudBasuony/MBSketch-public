import '../../../core/document/domain/project.dart';

const directorExampleQualificationKey = 'FlutterDirectorExampleQualification';
const directorExampleQualificationKind = 'illustrative_file_structure';

bool isDirectorExampleQualification(Graphic graphic) =>
    graphic.sourceJson[directorExampleQualificationKey] is Map &&
    graphic.sourceJson[directorExampleQualificationKey]['kind'] ==
        directorExampleQualificationKind;

Map<String, dynamic> remapDirectorExampleQualification(
  Graphic graphic,
  Map<String, String> ids,
  Map<String, dynamic> source,
) {
  if (!isDirectorExampleQualification(graphic)) return source;
  final qualification = Map<String, dynamic>.from(
    graphic.sourceJson[directorExampleQualificationKey] as Map,
  );
  final targets = qualification['targets'];
  if (targets is! List ||
      targets.isEmpty ||
      targets.any((id) => id is! String || !ids.containsKey(id))) {
    throw const FormatException('Invalid automatic direction plan.');
  }
  return {
    ...source,
    directorExampleQualificationKey: {
      ...qualification,
      'targets': [for (final id in targets) ids[id]],
    },
  };
}

/// Existing already-present artwork is supported by the shared scheduler.
/// A qualifier must cover every moment its example is visible, including
/// return visits; it must never acquire a later speech cue or invented words.
void validateDirectorExampleQualifications(Scene scene) {
  final ids = scene.graphics.map((g) => g.id).toSet();
  for (final graphic in scene.graphics.where(isDirectorExampleQualification)) {
    final targets =
        graphic.sourceJson[directorExampleQualificationKey]['targets'];
    if (!graphic.visible ||
        graphic.text == null ||
        graphic.text!.trim().isEmpty ||
        graphic.duration != 0 ||
        graphic.delay != 0 ||
        targets is! List ||
        targets.isEmpty ||
        targets.any((id) => id == graphic.id || !ids.contains(id))) {
      throw const FormatException('Invalid automatic direction plan.');
    }
  }
}
