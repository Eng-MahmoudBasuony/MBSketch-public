/// Borrowed optional audio; the editor composition owns and disposes its service.
abstract interface class StartupIntroAudioPort {
  Future<void> startPencil();
  Future<void> fadeStopPencil({bool immediately = false});
  Future<void> playBasmalaOnce();
  Future<void> setEnabled(bool enabled);
}

/// Optional capability: audio follows submitted motion rather than a wall clock.
abstract interface class StartupPencilMotionPort {
  bool get motionDriven;
  void updatePencilMotion(double speed);
}
