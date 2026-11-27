import '../domain/audio_leveling.dart';

/// Borrows a captured audio snapshot; owns no subscriptions or document history.
/// Implementations reject stale snapshots and apply valid results atomically.
abstract interface class NarrationLevelingDocument {
  List<NarrationEntry> get entries;
  bool get isCurrent;
  Stream<void> get changes;
  bool apply(List<PreparedAudioLevel> results);
}
