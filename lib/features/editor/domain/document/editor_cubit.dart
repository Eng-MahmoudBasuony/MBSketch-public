import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/connection_clearance.dart';
import '../../../../core/document/domain/element_exit.dart';
import '../../../../core/document/domain/graphic_connections.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/graphic_transform.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../audio_leveling/domain/audio_leveling.dart';
import '../../../design_profiles/domain/project_design_profiles.dart';
import '../../../drawing/domain/drawing_geometry.dart';
import '../../../drawing_order/domain/drawing_order_context.dart';
import '../../../drawing_order/domain/drawing_order_policy.dart';
import '../../../layers/domain/layer_operations.dart';
import '../../../reference_studio/domain/animation/artwork_separation_policy.dart';
import '../../../scene_sync/domain/contracts/scene_sync_context.dart';
import '../../../scene_sync/domain/sync_composition.dart';
import '../../../scene_sync/domain/sync_document.dart';
import 'artwork_drafts.dart';
import 'copy_graphics.dart';
import 'scene_selection.dart';
import 'selection_transforms.dart';

part 'editor_state.dart';
part 'project_history.dart';

enum DrawingOrderCommitResult { applied, unchanged, stale, invalid }

class EditorCubit extends Cubit<EditorState>
    implements DrawingOrderContext, SceneSyncContext {
  EditorCubit(this.artworks, {DoodleProject? project})
    : super(EditorState(project: project ?? DoodleProject()));
  @override
  final ArtworkStore artworks;
  final _history = _ProjectHistory();
  List<Graphic> _clipboard = [];
  bool get canPaste => _clipboard.isNotEmpty;
  int _generation = 0;
  int _documentEpoch = 0;
  @override
  int get documentEpoch => _documentEpoch;
  @override
  Scene get orderScene => state.scene;
  @override
  Set<String> get orderSelection => state.selection;
  @override
  Stream<DrawingOrderSnapshot> get orderChanges => stream;
  DoodleProject? _saved;
  bool get dirty => !identical(_saved, state.project);
  bool get canUndo => _history.canUndo;
  bool get canRedo => _history.canRedo;

  /// Artwork drafts apply atomically; intervening edits or reloads invalidate
  /// them. Each replacement retains the captured graphic's document metadata.
  bool applyArtworkSeparation({
    required DoodleProject source,
    required int documentEpoch,
    required int revision,
    required String sceneId,
    required String graphicId,
    required List<ArtworkSeparationPart> parts,
  }) {
    if (!_acceptsDraft(source, documentEpoch, revision, sceneId)) return false;
    try {
      final draft = separatedDraft(state.scene, graphicId, parts);
      if (draft == null) return false;
      replaceScene(draft);
      return true;
    } on FormatException {
      return false;
    }
  }

  bool applyArtworkCompletion({
    required DoodleProject source,
    required int documentEpoch,
    required int revision,
    required String sceneId,
    required Map<String, Graphic> replacements,
  }) {
    if (!_acceptsDraft(source, documentEpoch, revision, sceneId)) return false;
    final draft = completedDraft(state.scene, replacements);
    if (draft == null) return false;
    if (!identical(draft, state.scene)) replaceScene(draft);
    return true;
  }

  bool _acceptsDraft(
    DoodleProject source,
    int epoch,
    int revision,
    String sceneId,
  ) =>
      !isClosed &&
      identical(source, state.project) &&
      epoch == _documentEpoch &&
      revision == state.revision &&
      state.scene.id == sceneId;

  void saved([DoodleProject? snapshot]) => _saved = snapshot ?? state.project;
  Future<void> rebuild() async {
    final generation = ++_generation;
    final project = state.project;
    emit(state.copyWith(busy: true));
    try {
      await artworks.loadCustomHand(project.settings.customHand);
      final plan = await ProjectPlan.build(
        project,
        artworks,
        previous: state.plan,
        isCurrent: () => !isClosed && generation == _generation,
      );
      if (!isClosed && generation == _generation) {
        emit(state.copyWith(plan: plan, busy: false));
      }
    } catch (e) {
      if (!isClosed && generation == _generation) {
        emit(state.copyWith(busy: false, error: e.toString()));
      }
    }
  }

  bool applyNarrationLeveling({
    required DoodleProject source,
    required int epoch,
    required int revision,
    required List<PreparedAudioLevel> results,
  }) {
    if (isClosed ||
        !identical(state.project, source) ||
        documentEpoch != epoch ||
        state.revision != revision) {
      return false;
    }
    try {
      final next = leveledNarrationProject(source, results);
      if (!identical(next, source)) change(next);
      return true;
    } on FormatException {
      return false;
    }
  }

  void change(DoodleProject project, {bool history = true, int? sceneIndex}) {
    if (hasUnsafeClearanceConnection(project.scenes)) {
      emit(state.copyWith(error: connectionRoutingFailureMessage));
      return;
    }
    if (history) _history.record(state.project);
    emit(
      state.copyWith(
        project: project,
        sceneIndex: sceneIndex,
        selection: sceneIndex == null ? null : const {},
        revision: state.revision + 1,
      ),
    );
    rebuild();
  }

  void replaceScene(Scene scene, {bool history = true}) {
    final scenes = [...state.project.scenes];
    scenes[state.sceneIndex] = scene;
    change(state.project.copyWith(scenes: scenes), history: history);
  }

  /// A reviewed timing draft commits once. Exact document identity plus epoch
  /// rejects intervening edits, even an edit followed by Undo or a reload.
  @override
  bool applySceneSynchronization({
    required DoodleProject source,
    required int epoch,
    required int revision,
    required Scene scene,
  }) {
    if (isClosed ||
        !identical(source, state.project) ||
        epoch != _documentEpoch ||
        revision != state.revision ||
        scene.id != state.scene.id ||
        !validSyncCommit(state.scene, scene)) {
      return false;
    }
    if (sameSyncData(scene.toJson(), state.scene.toJson())) {
      return true;
    }
    replaceScene(scene);
    return true;
  }

  void load(DoodleProject project) {
    _documentEpoch++;
    // A late end/cancel belongs to the previous loaded document.
    _history.reset();
    _generation++;
    emit(EditorState(project: project));
    saved();
    rebuild();
  }

  void undo() {
    final snapshot = _history.undo(state.project);
    if (snapshot != null) _restore(snapshot);
  }

  void redo() {
    final snapshot = _history.redo(state.project);
    if (snapshot != null) _restore(snapshot);
  }

  void _restore(DoodleProject p) {
    final selected = p.scenes.indexWhere((s) => s.id == state.scene.id);
    emit(
      EditorState(
        project: p,
        sceneIndex: selected >= 0
            ? selected
            : state.sceneIndex.clamp(0, p.scenes.length - 1),
        revision: state.revision + 1,
      ),
    );
    rebuild();
  }

  void selectScene(int index) {
    emit(state.copyWith(sceneIndex: index, selection: {}));
  }

  SceneSelection get _picked => SceneSelection(state.scene, state.selection);

  void select(String? id, {bool additive = false}) =>
      _setSelection(_picked.pick(id, additive: additive));

  void selectAll() => emit(state.copyWith(selection: _picked.allEditable));

  /// Explicit multi-selection for range/checkbox input. No plan/history work.
  void selectGraphics(Set<String> ids, {bool additive = false}) =>
      _setSelection(_picked.range(ids, additive: additive));

  void _setSelection(Set<String> selection) {
    if (!setEquals(selection, state.selection)) {
      emit(state.copyWith(selection: selection));
    }
  }

  void adjustLayers(
    Set<String> ids,
    LayerProperty property,
    double value, {
    LayerAdjustment adjustment = LayerAdjustment.set,
  }) {
    if (!value.isFinite) return;
    _patchGraphics(ids, (g) {
      final next = LayerOperations.patch(
        g,
        property,
        value,
        adjustment: adjustment,
      );
      return identical(next, g) ? g : pinEditedSyncTiming(g, next);
    });
  }

  void setElementExit(Set<String> ids, ElementExitSettings? settings) {
    if (state.busy || settings != null && !settings.isValid) return;
    _patchGraphics(
      ids,
      (g) => g.locked ? g : ElementExitSettings.apply(g, settings),
    );
  }

  void _patchGraphics(Set<String> ids, Graphic Function(Graphic) patch) {
    if (ids.isEmpty) return;
    var changed = false;
    final graphics = <Graphic>[];
    for (final graphic in state.scene.graphics) {
      final updated = ids.contains(graphic.id) ? patch(graphic) : graphic;
      changed |= !identical(updated, graphic);
      graphics.add(updated);
    }
    if (changed) replaceScene(state.scene.copyWith(graphics: graphics));
  }

  void add(Graphic g) {
    replaceScene(state.scene.copyWith(graphics: [...state.scene.graphics, g]));
    select(g.id);
  }

  void recolorDrawingSelection(int color) => _patchGraphics(
    state.selection,
    (graphic) => DrawingGeometry.withColor(graphic, color),
  );

  void updateGraphic(Graphic graphic, {bool history = true}) => replaceScene(
    state.scene.copyWith(
      graphics: [
        for (final g in state.scene.graphics)
          g.id == graphic.id ? pinEditedSyncTiming(g, graphic) : g,
      ],
    ),
    history: history,
  );

  void deleteSelection() {
    replaceScene(_picked.removeUnlocked());
    emit(state.copyWith(selection: {}));
  }

  void copy() {
    _clipboard = _picked.selectedGraphics;
    emit(state.copyWith());
  }

  void cut() {
    copy();
    deleteSelection();
  }

  void paste() {
    if (_clipboard.isEmpty) return;
    final added = pastedGraphics(_clipboard);
    replaceScene(
      state.scene.copyWith(graphics: [...state.scene.graphics, ...added]),
    );
    emit(state.copyWith(selection: added.map((g) => g.id).toSet()));
  }

  void duplicate() {
    copy();
    paste();
  }

  void group() => replaceScene(_picked.withGroup(newId()));

  void ungroup() => replaceScene(_picked.withGroup(null));

  void beginGesture() => _history.beginGesture(state.project);
  void endGesture() => _history.endGesture(state.project);
  SelectionTransforms get _selection =>
      SelectionTransforms(state.scene, state.selection);

  void moveSelection(Offset delta, {bool history = true}) =>
      replaceScene(_selection.move(delta), history: history);
  void resizeSelection(Offset delta) =>
      replaceScene(_selection.resize(delta), history: false);

  void resizeSelectionFromHandle(
    ResizeHandle handle,
    Offset localDelta, {
    bool preserveAspect = false,
  }) => replaceScene(
    _selection.resizeFromHandle(
      handle,
      localDelta,
      preserveAspect: preserveAspect,
    ),
    history: false,
  );

  void rotateSelection(double delta) =>
      replaceScene(_selection.rotate(delta), history: false);

  void align(String alignment) {
    final aligned = _selection.align(alignment, state.project.settings.size);
    if (aligned != null) replaceScene(aligned);
  }

  /// All order inputs commit current objects through this one history boundary.
  /// A draft carries IDs only: legitimate content edits are never overwritten.
  DrawingOrderCommitResult applyDrawingOrder({
    required String sceneId,
    required int documentEpoch,
    required List<String> sourceOrder,
    required List<String> resultOrder,
  }) {
    final current = state.scene.graphics.map((g) => g.id).toList();
    if (isClosed ||
        sceneId != state.scene.id ||
        documentEpoch != _documentEpoch ||
        !DrawingOrderPolicy.sameOrder(sourceOrder, current)) {
      return DrawingOrderCommitResult.stale;
    }
    if (!DrawingOrderPolicy.validatePermutation(current, resultOrder)) {
      return DrawingOrderCommitResult.invalid;
    }
    if (DrawingOrderPolicy.sameOrder(current, resultOrder)) {
      return DrawingOrderCommitResult.unchanged;
    }
    final byId = {
      for (final graphic in state.scene.graphics) graphic.id: graphic,
    };
    replaceScene(
      state.scene.copyWith(graphics: [for (final id in resultOrder) byId[id]!]),
    );
    return DrawingOrderCommitResult.applied;
  }

  void reorderGraphic(int oldIndex, int newIndex) {
    final source = state.scene.graphics.map((g) => g.id).toList();
    final result = DrawingOrderPolicy.move(source, oldIndex, newIndex);
    if (result != null) _commitOrder(source, result);
  }

  DrawingOrderCommitResult moveLayers(
    Set<String> selected,
    LayerPlacement placement, {
    String? reference,
    int? position,
  }) {
    final result = LayerOperations.move(
      state.scene.graphics,
      selected,
      placement,
      reference: reference,
      position: position,
    );
    if (result == null) return DrawingOrderCommitResult.invalid;
    return _commitOrder(state.scene.graphics.map((g) => g.id).toList(), result);
  }

  void reorderLayerRows(int displayedOld, int displayedNew) {
    final move = _picked.moveRows(displayedOld, displayedNew);
    if (move != null) _commitOrder(move.source, move.result);
  }

  DrawingOrderCommitResult _commitOrder(
    List<String> source,
    List<String> result,
  ) => applyDrawingOrder(
    sceneId: state.scene.id,
    documentEpoch: _documentEpoch,
    sourceOrder: source,
    resultOrder: result,
  );

  void addScene({Scene? template}) {
    final scene =
        template?.copyWith(id: newId()) ??
        Scene(name: '${state.project.scenes.length + 1}');
    change(
      embedSceneDesignProfiles(state.project, [...state.project.scenes, scene]),
    );
    selectScene(state.project.scenes.length - 1);
  }

  void duplicateScene() => addScene(template: duplicatedScene(state.scene));

  void deleteScene() {
    if (state.project.scenes.length == 1) {
      replaceScene(Scene());
      return;
    }
    final list = [...state.project.scenes]..removeAt(state.sceneIndex);
    emit(
      state.copyWith(
        sceneIndex: state.sceneIndex.clamp(0, list.length - 1),
        selection: {},
      ),
    );
    change(state.project.copyWith(scenes: list));
  }

  void reorderScene(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= state.project.scenes.length) return;
    newIndex = newIndex.clamp(0, state.project.scenes.length - 1);
    if (oldIndex == newIndex) return;
    final list = [...state.project.scenes];
    final s = list.removeAt(oldIndex);
    list.insert(newIndex, s);
    change(state.project.copyWith(scenes: list), sceneIndex: newIndex);
  }
}
