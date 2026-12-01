import '../../../core/document/domain/project.dart';

/// Read-only borrowed document boundary for the temporary order session.
/// Commit, playback, artwork and persistence are deliberately not exposed.
abstract interface class DrawingOrderSnapshot {
  Scene get orderScene;
}

abstract interface class DrawingOrderContext {
  Scene get orderScene;
  Set<String> get orderSelection;
  int get documentEpoch;
  bool get isClosed;
  Stream<DrawingOrderSnapshot> get orderChanges;
}
