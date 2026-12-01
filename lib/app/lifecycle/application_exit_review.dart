typedef ExitReview = Future<bool> Function();
typedef RegisterWorkspaceExitReview = void Function() Function(
  ExitReview review,
);

/// The application owns one native exit listener. Its active independent
/// workspace and primary drawing document are reviewed sequentially, so two
/// simultaneous native listeners cannot stack conflicting save dialogs.
/// Callbacks borrow their document owners; this coordinator never disposes them.
class ApplicationExitReview {
  ApplicationExitReview({required this.primary});
  final ExitReview primary;
  ExitReview? _workspace;
  bool _reviewing = false, _closed = false;

  void Function() registerWorkspace(ExitReview review) {
    if (_closed || _workspace != null) {
      throw StateError('An exit workspace is already registered or closed.');
    }
    _workspace = review;
    return () {
      if (identical(_workspace, review)) _workspace = null;
    };
  }

  Future<bool> request() async {
    if (_closed || _reviewing) return false;
    _reviewing = true;
    final workspace = _workspace;
    try {
      if (workspace != null && !await workspace()) return false;
      if (_closed || !identical(workspace, _workspace)) return false;
      final accepted = await primary();
      return accepted && !_closed && identical(workspace, _workspace);
    } finally {
      _reviewing = false;
    }
  }

  void close() {
    _closed = true;
    _workspace = null;
  }
}
