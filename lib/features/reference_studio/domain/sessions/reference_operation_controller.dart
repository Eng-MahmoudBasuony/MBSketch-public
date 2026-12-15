import 'dart:async';

/// One cancellation boundary per draft. Awaited services and their progress
/// callbacks inherit the operation identity, including after a reset starts.
final class ReferenceOperationController {
  ReferenceOperationController({this.isCurrent});

  final bool Function()? isCurrent;
  final _key = Object();
  int _epoch = 0;
  bool _closing = false;
  bool _resetting = false;

  int get epoch => _epoch;
  bool get closing => _closing;
  bool get blocked => _closing || _resetting;

  bool get obsolete {
    final token = Zone.current[_key];
    return _closing ||
        (isCurrent != null && !isCurrent!()) ||
        (token != null && token != _epoch);
  }

  /// The caller owns busy state. Starting another operation invalidates any
  /// work still returning from an older one, even when cancellation failed.
  Future<void> run(
    Future<void> Function() work, {
    required void Function() onComplete,
    required void Function(Object) onFailure,
  }) async {
    if (blocked) return;
    final token = ++_epoch;
    try {
      await runZoned(work, zoneValues: {_key: token});
      if (!_closing && token == _epoch) onComplete();
    } catch (error) {
      if (!_closing && token == _epoch) onFailure(error);
    }
  }

  /// Hold exclusivity through cancellation, pending writes and checkpoint
  /// recovery. Run reset under a fresh token even when invoked by old work.
  Future<void> reset(Future<void> Function() work) async {
    if (blocked) return;
    _resetting = true;
    final token = ++_epoch;
    try {
      await runZoned(work, zoneValues: {_key: token});
    } finally {
      _resetting = false;
    }
  }

  void close() {
    _closing = true;
    ++_epoch;
  }
}
