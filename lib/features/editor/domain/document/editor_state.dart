part of 'editor_cubit.dart';

class EditorState implements DrawingOrderSnapshot, SceneSyncSnapshot {
  const EditorState({
    required this.project,
    this.sceneIndex = 0,
    this.selection = const {},
    this.plan,
    this.busy = false,
    this.error,
    this.revision = 0,
  });
  @override
  final DoodleProject project;
  final int sceneIndex;
  @override
  final int revision;
  final Set<String> selection;
  final ProjectPlan? plan;
  final bool busy;
  final String? error;
  @override
  Scene get scene => project.scenes[sceneIndex];
  @override
  Scene get orderScene => scene;
  EditorState copyWith({
    DoodleProject? project,
    int? sceneIndex,
    Set<String>? selection,
    ProjectPlan? plan,
    bool? busy,
    String? error,
    int? revision,
  }) => EditorState(
    project: project ?? this.project,
    sceneIndex: sceneIndex ?? this.sceneIndex,
    selection: selection == null ? this.selection : Set.unmodifiable(selection),
    plan: plan ?? this.plan,
    busy: busy ?? this.busy,
    error: error,
    revision: revision ?? this.revision,
  );
}
