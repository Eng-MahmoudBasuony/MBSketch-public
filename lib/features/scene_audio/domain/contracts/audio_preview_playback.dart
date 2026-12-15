import '../../../../core/document/domain/project.dart';

abstract interface class AudioPreviewPlayback {
  Stream<void> get completed;
  Future<void> stop();
  Future<void> prepare(AudioClip clip);
  Future<void> resume();
  Future<void> dispose();
}
