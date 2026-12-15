import 'dart:async';

/// A short-lived scope for one open operation. Factories register only resources
/// they acquire. Borrowed services (the editor, renderer, etc.) stay with the caller.
final class DependencyScope {
  DependencyScope._();

  final _releases = <FutureOr<void> Function()>[];
  bool _closed = false;

  static Future<T> run<T>(
    Future<T> Function(DependencyScope scope) body,
  ) async {
    final scope = DependencyScope._();
    try {
      return await body(scope);
    } finally {
      await scope._close();
    }
  }

  void onClose(FutureOr<void> Function() release) {
    if (_closed) throw StateError('Dependency scope already closed');
    _releases.add(release);
  }

  Future<void> _close() async {
    _closed = true;
    Object? failure;
    StackTrace? trace;
    for (final release in _releases.reversed) {
      try {
        await release();
      } catch (error, stack) {
        failure ??= error;
        trace ??= stack;
      }
    }
    _releases.clear();
    if (failure != null) Error.throwWithStackTrace(failure, trace!);
  }
}
