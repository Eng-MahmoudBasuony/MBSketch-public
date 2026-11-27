import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../application/editor_cubit.dart';
import '../../../presentation/layers/layer_reveal_intent.dart';
import '../../../domain/project.dart';
import '../../drawing/drawing_geometry.dart';
import '../domain/layer_operations.dart';

enum LayerInspectorTab { timing, position, appearance }

class LayerPanelState {
  const LayerPanelState({
    this.query = '',
    this.tab = LayerInspectorTab.timing,
    this.memberId,
    this.anchorId,
    this.selectionOnly = false,
  });
  final String query;
  final LayerInspectorTab tab;
  final String? memberId, anchorId;
  final bool selectionOnly;
  @override
  bool operator ==(Object other) =>
      other is LayerPanelState &&
      query == other.query &&
      tab == other.tab &&
      memberId == other.memberId &&
      anchorId == other.anchorId &&
      selectionOnly == other.selectionOnly;
  @override
  int get hashCode =>
      Object.hash(query, tab, memberId, anchorId, selectionOnly);
  LayerPanelState copyWith({
    String? query,
    LayerInspectorTab? tab,
    String? memberId,
    String? anchorId,
    bool clearMember = false,
    bool? selectionOnly,
  }) => LayerPanelState(
    query: query ?? this.query,
    tab: tab ?? this.tab,
    memberId: clearMember ? null : memberId ?? this.memberId,
    anchorId: anchorId ?? this.anchorId,
    selectionOnly: selectionOnly ?? this.selectionOnly,
  );
}

/// UI navigation only. Borrows document/reveal owners and creates no resources
/// in the render path; selection never plans or mutates the document.
class LayerPanelCubit extends Cubit<LayerPanelState> {
  LayerPanelCubit(this.editor, this.reveal) : super(const LayerPanelState());
  final EditorCubit editor;
  final LayerRevealIntent reveal;
  void _navigate(LayerPanelState next) {
    if (next != state) emit(next);
  }

  void search(String query) => _navigate(state.copyWith(query: query));
  void filter(bool selectionOnly) => _navigate(
    state.copyWith(
      selectionOnly: selectionOnly,
      query: selectionOnly ? null : '',
    ),
  );
  void tab(LayerInspectorTab tab) => _navigate(state.copyWith(tab: tab));
  void inspect(String? id) =>
      _navigate(state.copyWith(memberId: id, clearMember: id == null));
  void edit(Graphic graphic, LayerProperty property, double value) {
    final next = LayerOperations.patch(graphic, property, value);
    if (!identical(next, graphic)) editor.updateGraphic(next);
  }

  void color(Graphic graphic, int value) {
    final next = DrawingGeometry.withColor(graphic, value);
    if (!identical(next, graphic)) editor.updateGraphic(next);
  }

  void stroke(Graphic graphic, double value) {
    final next = DrawingGeometry.withWidth(graphic, value);
    if (!identical(next, graphic)) editor.updateGraphic(next);
  }

  void select(
    String id, {
    bool additive = false,
    bool range = false,
    List<String>? rangeOrder,
  }) {
    final graphics = editor.state.scene.graphics;
    if (!graphics.any((g) => g.id == id)) return;
    final order = rangeOrder ?? graphics.map((g) => g.id).toList();
    final anchor = order.indexOf(state.anchorId ?? '');
    final index = order.indexOf(id);
    if (index < 0) return;
    if (range && anchor >= 0) {
      final start = anchor < index ? anchor : index,
          end = anchor > index ? anchor : index;
      editor.selectGraphics({
        for (var i = start; i <= end; i++) order[i],
      }, additive: additive);
    } else {
      editor.select(id, additive: additive);
      _navigate(state.copyWith(anchorId: id, clearMember: true));
    }
    reveal.select(editor.state.scene.id, id, LayerSelectionSource.layer);
  }
}
