part of 'layer_panel_cubit.dart';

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
