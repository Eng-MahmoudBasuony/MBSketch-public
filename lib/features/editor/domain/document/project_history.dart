part of 'editor_cubit.dart';

/// Records immutable snapshots, grouping updates during one gesture into a
/// single step. The editor still validates changes and restores selection.
final class _ProjectHistory {
  static const _historyLimit = 100;
  final List<DoodleProject> _undo = [], _redo = [];
  DoodleProject? _gestureStart;

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void reset() {
    _gestureStart = null;
    _undo.clear();
    _redo.clear();
  }

  void record(DoodleProject snapshot) {
    _pushUndo(snapshot);
    _redo.clear();
  }

  void _pushUndo(DoodleProject snapshot) {
    _undo.add(snapshot);
    if (_undo.length > _historyLimit) _undo.removeAt(0);
  }

  DoodleProject? undo(DoodleProject current) {
    if (!canUndo) return null;
    _redo.add(current);
    return _undo.removeLast();
  }

  DoodleProject? redo(DoodleProject current) {
    if (!canRedo) return null;
    _pushUndo(current);
    return _redo.removeLast();
  }

  void beginGesture(DoodleProject current) => _gestureStart = current;

  void endGesture(DoodleProject current) {
    final start = _gestureStart;
    if (start != null && !identical(start, current)) record(start);
    _gestureStart = null;
  }
}
