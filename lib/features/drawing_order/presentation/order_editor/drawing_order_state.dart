part of 'drawing_order_cubit.dart';

/// Temporary editor session. Document history, rendering and resource ownership
/// remain with their existing owners; the editor dependency is borrowed.
class DrawingOrderState {
  const DrawingOrderState({
    this.sceneId,
    this.documentEpoch,
    this.spec,
    this.choices = const [],
    this.stale = false,
    this.previewing = false,
    this.validationError,
  });
  final String? sceneId;
  final int? documentEpoch;
  final DrawingOrderSpec? spec;
  final List<String> choices;
  final bool stale, previewing;
  final String? validationError;
  bool get active => spec != null && !stale;
  bool get canUndo => active && choices.isNotEmpty;
  DrawingOrderScope get scope => spec?.scope ?? DrawingOrderScope.scene;
  List<String> get sourceIds => spec?.sourceOrder ?? const [];
  List<String> get resultIds => spec?.result(choices) ?? const [];
  Set<String> get remainingIds => spec?.remainingIds(choices) ?? const {};
  int get remainingCount => remainingIds.length;
  String? get errorKey =>
      validationError ?? (stale ? 'Drawing order changed. Start again.' : null);
}
