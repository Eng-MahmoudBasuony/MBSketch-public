import 'dart:async';

import '../domain/project.dart';

/// Schedules the existing device recovery snapshot after two quiet seconds.
/// Owns only the pending timer and last observed project identity. Storage and
/// user feedback are borrowed; already-started writes are not cancelled/ordered.
class RecoverySaveDebounce {
  RecoverySaveDebounce({required this.save, required this.onError});

  final Future<void> Function(DoodleProject) save;
  final void Function(Object) onError;
  DoodleProject? _previous;
  Timer? _pending;
  bool _closed = false;

  /// Called for editor emissions, not for launcher transitions. A pending save
  /// survives closing the project; only another eligible snapshot or dispose
  /// cancels it. Selection-only emissions keep its original deadline.
  void observe(DoodleProject project, {required bool launched}) {
    if (_closed || !launched || identical(_previous, project)) return;
    _previous = project;
    _pending?.cancel();
    _pending = Timer(
      const Duration(seconds: 2),
      () => save(project).catchError(onError),
    );
  }

  void close() {
    _closed = true;
    _pending?.cancel();
    _pending = null;
    _previous = null;
  }
}
