import '../features/reference_studio/animation/artwork_separation_policy.dart';
import '../features/design_profiles/domain/project_design_profiles.dart';
import '../domain/element_exit.dart';
import '../features/audio_leveling/domain/audio_leveling.dart';
import '../features/reference_studio/artwork_completion_policy.dart';

import '../features/scene_sync/domain/sync_document.dart';
import '../features/scene_sync/domain/sync_composition.dart';

import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/material.dart';

import '../domain/project.dart';
import '../features/drawing_order/drawing_order_policy.dart';
import '../features/layers/domain/layer_operations.dart';
import 'drawing_order_context.dart';
import '../domain/image_element.dart';
import '../domain/graphic_connections.dart';
import '../domain/connection_clearance.dart';
import '../engine/artwork.dart';
import '../engine/timeline.dart';
import '../engine/graphic_transform.dart';
import '../features/drawing/drawing_geometry.dart';
import '../features/focus/focus_effect.dart';

class EditorState implements DrawingOrderSnapshot {
  const EditorState({
    required this.project,
    this.sceneIndex = 0,
    this.selection = const {},
    this.plan,
    this.busy = false,
    this.error,
    this.revision = 0,
  });
  final DoodleProject project;
  final int sceneIndex, revision;
  final Set<String> selection;
  final ProjectPlan? plan;
  final bool busy;
  final String? error;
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

enum DrawingOrderCommitResult { applied, unchanged, stale, invalid }

class EditorCubit extends Cubit<EditorState> implements DrawingOrderContext {
  EditorCubit(this.artworks, {DoodleProject? project})
    : super(EditorState(project: project ?? DoodleProject()));
  final ArtworkStore artworks;
  static const _historyLimit = 100;
  final List<DoodleProject> _undo = [], _redo = [];
  List<Graphic> _clipboard = [];
  bool get canPaste => _clipboard.isNotEmpty;
  DoodleProject? _gestureStart;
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
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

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
    if (isClosed ||
        !identical(source, state.project) ||
        documentEpoch != _documentEpoch ||
        revision != state.revision ||
        state.scene.id != sceneId) {
      return false;
    }
    final original = state.scene.graphics
        .where((g) => g.id == graphicId)
        .toList();
    if (original.length != 1 ||
        state.scene.graphics.map((g) => g.id).toSet().length !=
            state.scene.graphics.length) {
      return false;
    }
    try {
      final separated = separateArtwork(original.single, parts);
      final untouched = state.scene.graphics
          .where((g) => g.id != graphicId)
          .map((g) => g.id)
          .toSet();
      if (separated.any((g) => untouched.contains(g.id))) return false;
      replaceScene(replaceSeparatedArtwork(state.scene, graphicId, separated));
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
    if (isClosed ||
        !identical(source, state.project) ||
        documentEpoch != _documentEpoch ||
        revision != state.revision ||
        state.scene.id != sceneId ||
        replacements.isEmpty) {
      return false;
    }
    final graphics = state.scene.graphics;
    if (graphics.map((g) => g.id).toSet().length != graphics.length ||
        replacements.keys.any((id) => !graphics.any((g) => g.id == id))) {
      return false;
    }
    for (final g in graphics) {
      final replacement = replacements[g.id];
      if (replacement != null &&
          (g.locked ||
              !g.visible ||
              replacement.id != g.id ||
              replacement.svg == null ||
              replacement.svg!.isEmpty ||
              replacement.sourceJson['FlutterReferenceSource'] is! Map)) {
        return false;
      }
    }
    if (graphics.every((g) {
      final replacement = replacements[g.id];
      if (replacement == null) return true;
      final before = g.sourceJson['FlutterReferenceSource'];
      final after = replacement.sourceJson['FlutterReferenceSource'];
      return replacement.svg == g.svg &&
          before is Map &&
          after is Map &&
          before['png'] == after['png'] &&
          before['crop'] is List &&
          after['crop'] is List &&
          listEquals(before['crop'] as List, after['crop'] as List);
    })) {
      return true;
    }
    replaceScene(replaceCompletedArtwork(state.scene, replacements));
    return true;
  }

  void saved([DoodleProject? snapshot]) => _saved = snapshot ?? state.project;
  void _pushUndo(DoodleProject snapshot) {
    _undo.add(snapshot);
    if (_undo.length > _historyLimit) _undo.removeAt(0);
  }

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
    if (history) {
      _pushUndo(state.project);
      _redo.clear();
    }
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
    _gestureStart = null;
    _undo.clear();
    _redo.clear();
    _generation++;
    emit(EditorState(project: project));
    saved();
    rebuild();
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(state.project);
    _restore(_undo.removeLast());
  }

  void redo() {
    if (_redo.isEmpty) return;
    _pushUndo(state.project);
    _restore(_redo.removeLast());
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

  void select(String? id, {bool additive = false}) {
    final selected = additive ? {...state.selection} : <String>{};
    if (id != null) {
      final g = state.scene.graphics.firstWhere((g) => g.id == id);
      final ids = g.groupId == null
          ? {id}
          : state.scene.graphics
                .where((x) => x.groupId == g.groupId)
                .map((x) => x.id)
                .toSet();
      if (additive && selected.contains(id)) {
        selected.removeAll(ids);
      } else {
        selected.addAll(ids);
      }
    }
    if (!setEquals(selected, state.selection)) {
      emit(state.copyWith(selection: selected));
    }
  }

  void selectAll() => emit(
    state.copyWith(
      selection: state.scene.graphics
          .where((g) => g.visible && !g.locked)
          .map((g) => g.id)
          .toSet(),
    ),
  );

  /// Explicit multi-selection for range/checkbox input. No plan/history work.
  void selectGraphics(Set<String> ids, {bool additive = false}) {
    final expanded = LayerOperations.expandGroups(state.scene.graphics, ids);
    final selection = additive ? {...state.selection, ...expanded} : expanded;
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
    var changed = false;
    final graphics = [
      for (final g in state.scene.graphics)
        (() {
          if (!ids.contains(g.id)) return g;
          final next = LayerOperations.patch(
            g,
            property,
            value,
            adjustment: adjustment,
          );
          if (identical(next, g)) return g;
          changed = true;
          return pinEditedSyncTiming(g, next);
        })(),
    ];
    if (changed) replaceScene(state.scene.copyWith(graphics: graphics));
  }

  void setElementExit(Set<String> ids, ElementExitSettings? settings) {
    if (state.busy || settings != null && !settings.isValid) return;
    var changed = false;
    final graphics = [
      for (final g in state.scene.graphics)
        (() {
          if (!ids.contains(g.id) || g.locked) return g;
          final next = ElementExitSettings.apply(g, settings);
          changed |= !identical(g, next);
          return next;
        })(),
    ];
    if (changed) replaceScene(state.scene.copyWith(graphics: graphics));
  }

  void add(Graphic g) {
    replaceScene(state.scene.copyWith(graphics: [...state.scene.graphics, g]));
    select(g.id);
  }

  void recolorDrawingSelection(int color) {
    if (state.selection.isEmpty) return;
    var changed = false;
    final graphics = state.scene.graphics
        .map((graphic) {
          if (!state.selection.contains(graphic.id)) return graphic;
          final updated = DrawingGeometry.withColor(graphic, color);
          changed |= !identical(updated, graphic);
          return updated;
        })
        .toList(growable: false);
    if (changed) replaceScene(state.scene.copyWith(graphics: graphics));
  }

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
    replaceScene(
      state.scene.copyWith(
        graphics: state.scene.graphics
            .where((g) => !state.selection.contains(g.id) || g.locked)
            .toList(),
      ),
    );
    emit(state.copyWith(selection: {}));
  }

  void copy() {
    _clipboard = state.scene.graphics
        .where((g) => state.selection.contains(g.id))
        .toList();
    emit(state.copyWith());
  }

  void cut() {
    copy();
    deleteSelection();
  }

  void paste() {
    if (_clipboard.isEmpty) return;
    final groups = <String, String>{};
    final ids = {for (final g in _clipboard) g.id: newId()};
    final added = _clipboard
        .map(
          (g) => g.copyWith(
            id: ids[g.id],
            sourceJson: remapGraphicConnections(g, ids),
            x: g.x + 20,
            y: g.y + 20,
            groupId: g.groupId == null
                ? null
                : groups.putIfAbsent(g.groupId!, newId),
          ),
        )
        .toList();
    replaceScene(
      state.scene.copyWith(graphics: [...state.scene.graphics, ...added]),
    );
    emit(state.copyWith(selection: added.map((g) => g.id).toSet()));
  }

  void duplicate() {
    copy();
    paste();
  }

  void group() {
    final group = newId();
    replaceScene(
      state.scene.copyWith(
        graphics: [
          for (final g in state.scene.graphics)
            state.selection.contains(g.id) ? g.copyWith(groupId: group) : g,
        ],
      ),
    );
  }

  void ungroup() => replaceScene(
    state.scene.copyWith(
      graphics: [
        for (final g in state.scene.graphics)
          state.selection.contains(g.id) ? g.copyWith(clearGroup: true) : g,
      ],
    ),
  );
  void beginGesture() => _gestureStart = state.project;
  void endGesture() {
    if (_gestureStart != null && !identical(_gestureStart, state.project)) {
      _pushUndo(_gestureStart!);
      _redo.clear();
    }
    _gestureStart = null;
  }

  void moveSelection(Offset delta, {bool history = true}) => replaceScene(
    state.scene.copyWith(
      graphics: [
        for (final g in state.scene.graphics)
          state.selection.contains(g.id) && !g.locked
              ? g.copyWith(x: g.x + delta.dx, y: g.y + delta.dy)
              : g,
      ],
    ),
    history: history,
  );
  void resizeSelection(Offset delta) {
    final selected = state.scene.graphics
        .where((g) => state.selection.contains(g.id) && !g.locked)
        .toList();
    if (selected.length > 1 &&
        selected.any((g) => ImageElement.of(g) != null)) {
      final bounds = selected
          .map((g) => g.rect)
          .reduce((a, b) => a.expandToInclude(b));
      final dx = delta.dx / bounds.width, dy = delta.dy / bounds.height;
      final scale = (1 + (dx.abs() >= dy.abs() ? dx : dy)).clamp(.01, 100.0);
      replaceScene(
        state.scene.copyWith(
          graphics: [
            for (final g in state.scene.graphics)
              if (selected.contains(g))
                g.copyWith(
                  x: bounds.left + (g.x - bounds.left) * scale,
                  y: bounds.top + (g.y - bounds.top) * scale,
                  width: g.width * scale,
                  height: g.height * scale,
                )
              else
                g,
          ],
        ),
        history: false,
      );
      return;
    }
    replaceScene(
      state.scene.copyWith(
        graphics: [
          for (final g in state.scene.graphics)
            selected.contains(g) ? _resizedGraphic(g, delta) : g,
        ],
      ),
      history: false,
    );
  }

  void resizeSelectionFromHandle(
    ResizeHandle handle,
    Offset localDelta, {
    bool preserveAspect = false,
  }) => replaceScene(
    state.scene.copyWith(
      graphics: [
        for (final graphic in state.scene.graphics)
          if (state.selection.contains(graphic.id) && !graphic.locked)
            resizeGraphicFromHandle(
              graphic,
              handle,
              localDelta,
              preserveAspect:
                  preserveAspect || ImageElement.of(graphic) != null,
            )
          else
            graphic,
      ],
    ),
    history: false,
  );

  void rotateSelection(double delta) => replaceScene(
    state.scene.copyWith(
      graphics: [
        for (final g in state.scene.graphics)
          state.selection.contains(g.id) && !g.locked
              ? g.copyWith(rotation: normalizedAngle(g.rotation + delta))
              : g,
      ],
    ),
    history: false,
  );

  Graphic _resizedGraphic(Graphic graphic, Offset delta) {
    var width = (graphic.width + delta.dx).clamp(5, 20000).toDouble();
    var height = (graphic.height + delta.dy).clamp(5, 20000).toDouble();
    if (ImageElement.of(graphic) != null) {
      final dx = delta.dx / graphic.width, dy = delta.dy / graphic.height;
      final scale = (1 + (dx.abs() >= dy.abs() ? dx : dy)).clamp(.01, 100.0);
      width = graphic.width * scale;
      height = graphic.height * scale;
    }
    if (graphic.rotation == 0) {
      return graphic.copyWith(width: width, height: height);
    }
    final fixedTopLeft = rotatePoint(
      graphic.rect.topLeft,
      graphic.rect.center,
      graphic.rotation,
    );
    final half = Offset(width / 2, height / 2);
    final topLeftOffset = half + rotateVector(-half, graphic.rotation);
    final topLeft = fixedTopLeft - topLeftOffset;
    return graphic.copyWith(
      x: topLeft.dx,
      y: topLeft.dy,
      width: width,
      height: height,
    );
  }

  void align(String alignment) {
    final selected = state.scene.graphics
        .where((g) => state.selection.contains(g.id) && !g.locked)
        .toList();
    if (selected.isEmpty) return;
    final bounds = selected.length == 1
        ? Offset.zero & state.project.settings.size
        : selected.map((g) => g.rect).reduce((a, b) => a.expandToInclude(b));
    replaceScene(
      state.scene.copyWith(
        graphics: [
          for (final g in state.scene.graphics)
            if (!selected.contains(g))
              g
            else
              switch (alignment) {
                'left' => g.copyWith(x: bounds.left),
                'right' => g.copyWith(x: bounds.right - g.width),
                'top' => g.copyWith(y: bounds.top),
                'bottom' => g.copyWith(y: bounds.bottom - g.height),
                'center' => g.copyWith(x: bounds.center.dx - g.width / 2),
                _ => g.copyWith(y: bounds.center.dy - g.height / 2),
              },
        ],
      ),
    );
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
    if (result == null) return;
    applyDrawingOrder(
      sceneId: state.scene.id,
      documentEpoch: _documentEpoch,
      sourceOrder: source,
      resultOrder: result,
    );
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
    return applyDrawingOrder(
      sceneId: state.scene.id,
      documentEpoch: _documentEpoch,
      sourceOrder: state.scene.graphics.map((g) => g.id).toList(),
      resultOrder: result,
    );
  }

  void reorderLayerRows(int displayedOld, int displayedNew) {
    final graphics = state.scene.graphics, count = graphics.length;
    if (displayedOld < 0 || displayedOld >= count) return;
    final dragged = graphics[count - 1 - displayedOld].id;
    final selected = LayerOperations.expandGroups(
      graphics,
      state.selection.contains(dragged) ? state.selection : {dragged},
    );
    // ReorderableList passes the final index after removing the dragged row.
    final displayedGap = displayedNew + (displayedNew > displayedOld ? 1 : 0);
    final source = graphics.map((g) => g.id).toList();
    final result = DrawingOrderPolicy.moveBlock(
      source,
      selected,
      count - displayedGap,
    );
    if (result == null) return;
    applyDrawingOrder(
      sceneId: state.scene.id,
      documentEpoch: _documentEpoch,
      sourceOrder: source,
      resultOrder: result,
    );
  }

  void addScene({Scene? template}) {
    final scene =
        template?.copyWith(id: newId()) ??
        Scene(name: '${state.project.scenes.length + 1}');
    change(
      embedSceneDesignProfiles(state.project, [...state.project.scenes, scene]),
    );
    selectScene(state.project.scenes.length - 1);
  }

  void duplicateScene() {
    final s = state.scene;
    final ids = {for (final g in s.graphics) g.id: newId()};
    addScene(
      template: s.copyWith(
        name: '${s.name} copy',
        cameras: FocusEffect.remapTargets(s.cameras, ids),
        graphics: s.graphics
            .map(
              (g) => g.copyWith(
                id: ids[g.id],
                sourceJson: remapGraphicConnections(g, ids),
              ),
            )
            .toList(),
      ),
    );
  }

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
