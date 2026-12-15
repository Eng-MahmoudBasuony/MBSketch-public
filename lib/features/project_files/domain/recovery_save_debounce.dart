import 'dart:async';

import '../../../core/document/domain/project.dart';

/// Schedules the existing device recovery snapshot after two quiet seconds.
/// Owns the timer and write order. Storage and feedback are borrowed; dispatched
/// writes finish serially so a slower old snapshot cannot replace a newer one.
class RecoverySaveDebounce {
  RecoverySaveDebounce({required this.save, required this.onError});

  final Future<void> Function(DoodleProject) save;
  final void Function(Object) onError;
  DoodleProject? _previous;
  Timer? _pending;
  bool _closed = false;
  bool _writing = false;
  DoodleProject? _ready;

  /// Called for editor emissions, not for launcher transitions. A pending save
  /// survives closing the project; only another eligible snapshot or dispose
  /// cancels it. Selection-only emissions keep its original deadline.
  void observe(DoodleProject project, {required bool launched}) {
    if (_closed || !launched || identical(_previous, project)) return;
    _previous = project;
    _pending?.cancel();
    _pending = Timer(const Duration(seconds: 2), () {
      // Recovery has one destination: while storage is slow, only its newest
      // eligible snapshot needs to wait behind the currently dispatched write.
      _ready = project;
      if (!_writing) unawaited(_drain());
    });
  }

  Future<void> _drain() async {
    _writing = true;
    try {
      while (_ready != null) {
        final project = _ready!;
        _ready = null;
        try {
          await save(project);
        } catch (error) {
          onError(error);
        }
      }
    } finally {
      _writing = false;
    }
  }

  void close() {
    _closed = true;
    _pending?.cancel();
    _pending = null;
    _previous = null;
  }
}
