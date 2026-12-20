part of 'editor_grant.dart';

extension VideoCreation on EditorGrant {
  StyleImages get styleImages {
    if (!active || !canEdit) throw const EditFailure('READ_ONLY');
    return _session.images;
  }

  BrandStyle? currentBrand(String id) {
    final project = _session.planFor(id).project;
    return BrandStyle.read(
      project,
      project.scenes[_session.editor.state.sceneIndex],
    );
  }

  Future<Map<String, dynamic>> createVideo(
    String snapshotId,
    List scenes, {
    bool autoDirection = false,
    String? styleId,
    PenInk? penInk,
    NarrateStoryboard? narration,
    BrandStyle? brand,
    required bool Function() cancelled,
  }) => _session.change(
    snapshotId,
    '',
    'create_video',
    args: {
      'scenes': scenes,
      'autoDirection': autoDirection,
      'styleId': ?styleId,
      'brand': ?brand,
      'penInk': ?penInk,
      'narration': ?narration,
    },
    cancelled: cancelled,
  );
}
