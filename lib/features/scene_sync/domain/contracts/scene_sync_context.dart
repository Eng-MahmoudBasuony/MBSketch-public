import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';

/// The draft observes only the document identity, selection and revision
/// needed to reject a stale synchronization.
abstract interface class SceneSyncSnapshot {
  DoodleProject get project;
  Scene get scene;
  int get revision;
}

/// Borrowed by a synchronization session. Only the document owner can validate
/// and commit a prepared scene to history.
abstract interface class SceneSyncContext {
  SceneSyncSnapshot get state;
  Stream<SceneSyncSnapshot> get stream;
  ArtworkStore get artworks;
  int get documentEpoch;
  bool get isClosed;

  bool applySceneSynchronization({
    required DoodleProject source,
    required int epoch,
    required int revision,
    required Scene scene,
  });
}
