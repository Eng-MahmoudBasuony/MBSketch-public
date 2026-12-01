import 'package:flutter/foundation.dart';

/// Navigation belongs to the editor UI, never to project data or undo history.
enum LayerSelectionSource { canvas, layer, explicit }

class LayerRevealTarget {
  const LayerRevealTarget(this.sceneId, this.graphicId, this.source);
  final String sceneId, graphicId;
  final LayerSelectionSource source;
}

class LayerRevealIntent extends ChangeNotifier {
  LayerRevealTarget? get target => _target;
  LayerRevealTarget? _target;
  bool get gestureActive => _gestureActive;
  bool _gestureActive = false;
  int get revision => _revision;
  int _revision = 0;

  void select(String sceneId, String id, LayerSelectionSource source) {
    // A new user click is a new request even for the same ID. Manual scrolling
    // cancels the old request, not future clicks; property edits never call this.
    _target = LayerRevealTarget(sceneId, id, source);
    _revision++;
    notifyListeners();
  }

  void clear() {
    if (_target == null) return;
    _target = null;
    _revision++;
    notifyListeners();
  }

  void validate(String sceneId, Set<String> selection, Iterable<String> ids) {
    final t = _target;
    if (t != null &&
        (t.sceneId != sceneId ||
            !selection.contains(t.graphicId) ||
            !ids.contains(t.graphicId))) {
      clear();
    }
  }

  void gesture(bool active) {
    if (_gestureActive == active) return;
    _gestureActive = active;
    notifyListeners();
  }
}
