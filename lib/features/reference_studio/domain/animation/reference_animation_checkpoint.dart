import '../../../../core/document/domain/project.dart';

/// Only an isolated preparation draft owns this checkpoint. Source documents
/// without the optional key retain their exact historical representation.
class ReferenceAnimationCheckpoint {
  const ReferenceAnimationCheckpoint({
    this.sourceRepairs = 0,
    this.regionRepairs = 0,
    this.relationshipRepairs = 0,
    this.relationshipIssues = const [],
    this.reviewed = false,
    this.pendingSourceRepair = '',
    this.scene,
    this.pendingScene,
  });
  final int sourceRepairs, regionRepairs, relationshipRepairs;
  final List<String> relationshipIssues;
  final bool reviewed;
  final String pendingSourceRepair;
  final Scene? scene, pendingScene;
  ReferenceAnimationCheckpoint copyWith({
    int? sourceRepairs,
    int? regionRepairs,
    int? relationshipRepairs,
    List<String>? relationshipIssues,
    bool? reviewed,
    String? pendingSourceRepair,
    Scene? scene,
    Scene? pendingScene,
    bool clearPendingScene = false,
  }) => ReferenceAnimationCheckpoint(
    sourceRepairs: sourceRepairs ?? this.sourceRepairs,
    regionRepairs: regionRepairs ?? this.regionRepairs,
    relationshipRepairs: relationshipRepairs ?? this.relationshipRepairs,
    relationshipIssues: relationshipIssues ?? this.relationshipIssues,
    reviewed: reviewed ?? this.reviewed,
    pendingSourceRepair: pendingSourceRepair ?? this.pendingSourceRepair,
    scene: scene ?? this.scene,
    pendingScene: clearPendingScene ? null : pendingScene ?? this.pendingScene,
  );
  Map<String, dynamic> toJson() => {
    'version': 1,
    'sourceRepairs': sourceRepairs,
    'regionRepairs': regionRepairs,
    'relationshipRepairs': relationshipRepairs,
    'relationshipIssues': relationshipIssues,
    'reviewed': reviewed,
    'pendingSourceRepair': pendingSourceRepair,
    if (scene != null) 'scene': scene!.toJson(),
    if (pendingScene != null) 'pendingScene': pendingScene!.toJson(),
  };
  factory ReferenceAnimationCheckpoint.fromJson(Map<String, dynamic> value) {
    int count(String key) {
      final n = value[key] ?? 0;
      if (n is! int || n < 0 || n > referenceAnimationRepairLimit) {
        throw const FormatException('Invalid animation repair checkpoint');
      }
      return n;
    }

    if (value['version'] != 1 ||
        value['reviewed'] is! bool ||
        value['pendingSourceRepair'] is! String) {
      throw const FormatException('Invalid animation preparation checkpoint');
    }
    final issues = value['relationshipIssues'] ?? <String>[];
    if (issues is! List ||
        issues.length > 12 ||
        issues.any((v) => v is! String || v.isEmpty || v.length > 4000)) {
      throw const FormatException('Invalid relationship repair checkpoint');
    }
    Scene? readScene(String key) {
      final raw = value[key];
      if (raw == null) return null;
      final result = Scene.fromJson(Map<String, dynamic>.from(raw as Map));
      final ids = result.graphics.map((g) => g.id).toSet();
      if (result.graphics.length < 2 ||
          result.graphics.length > 48 ||
          ids.length != result.graphics.length ||
          result.audioClips.isNotEmpty ||
          result.cameras.isNotEmpty ||
          result.graphics.any(
            (g) =>
                ![
                  g.x,
                  g.y,
                  g.width,
                  g.height,
                  g.duration,
                  g.delay,
                ].every((n) => n.isFinite) ||
                g.width <= 0 ||
                g.height <= 0 ||
                g.duration < 0 ||
                g.delay < 0 ||
                (g.sourceJson['FlutterConnection'] == null &&
                    g.svg?.isNotEmpty != true),
          )) {
        throw const FormatException('Invalid prepared animation scene');
      }
      for (final g in result.graphics) {
        final link = g.sourceJson['FlutterConnection'];
        if (link != null &&
            (link is! Map ||
                !ids.contains(link['from']) ||
                !ids.contains(link['to']) ||
                link['from'] == link['to'])) {
          throw const FormatException('Invalid prepared animation connection');
        }
      }
      return result;
    }

    final scene = readScene('scene'), pending = readScene('pendingScene');
    if ((scene != null || pending != null) &&
            (value['reviewed'] != true ||
                (value['pendingSourceRepair'] as String).isNotEmpty) ||
        scene != null && pending != null) {
      throw const FormatException('Invalid animation checkpoint stage');
    }
    return ReferenceAnimationCheckpoint(
      sourceRepairs: count('sourceRepairs'),
      regionRepairs: count('regionRepairs'),
      relationshipRepairs: count('relationshipRepairs'),
      relationshipIssues: List.unmodifiable(issues.cast<String>()),
      reviewed: value['reviewed'] as bool,
      pendingSourceRepair: value['pendingSourceRepair'] as String,
      pendingScene: pending,
      scene: scene,
    );
  }
}

// Spend before attempting a correction; reconnecting cannot reset this budget.
const referenceAnimationRepairLimit = 2;
const referenceAnimationPreparationFailed =
    'Independent animation could not be verified. Completed preparation is saved; retry to continue. Approved artwork is unchanged.';

const referenceManualAnimationPreparationFailed =
    'Manual source regions are preserved. Independent animation needs a reviewed new arrangement before this scene can be added.';
