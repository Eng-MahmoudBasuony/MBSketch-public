part of 'video_tracking_review_dialog.dart';

mixin _TrackingReviewOperations on State<_ReviewDialog> {
  late Duration start = widget.review.target.anchorTime;
  late Duration end = widget.session.document.state.document.source.duration;
  final invalid = <String>{};
  bool failed = false;
  bool stale = false;
  bool busy = false;
  Duration? correctionFrame;
  int correctionScope = 0;

  Future<void> correctRegion(Duration frame, TrackingRegion region) async {
    if (busy || stale) return;
    final playback = widget.session.media.playback.state;
    if (playback.phase != VideoPlaybackPhase.paused ||
        playback.frame?.presentationTime != frame) {
      return;
    }
    setState(() => busy = true);
    try {
      widget.review.correctRegion(frame, region);
      await widget.preview.refresh();
      if (mounted) {
        setState(() {
          correctionFrame = null;
          start = frame;
          failed = widget.preview.ink.state.error != null;
        });
      }
    } on ArgumentError {
      if (mounted) setState(() => failed = true);
    } on StateError {
      if (mounted) setState(() => stale = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> analyze() async {
    if (busy || invalid.isNotEmpty || stale) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await widget.review.analyze(start, end);
      if (!mounted) return;
      if (widget.review.analysis.state.phase == TrackingAnalysisPhase.failed) {
        setState(() => failed = true);
      } else if (widget.review.analysis.state.path != null) {
        await widget.preview.refresh();
        if (mounted && widget.preview.ink.state.error != null) {
          setState(() => failed = true);
        }
      }
    } on ArgumentError {
      if (mounted) setState(() => failed = true);
    } on StateError {
      if (mounted) setState(() => stale = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  bool canApply(TrackingPath? path) {
    final ink = widget.preview.ink.state;
    return !busy &&
        !stale &&
        !failed &&
        path != null &&
        ink.plan != null &&
        ink.error == null;
  }

  void apply() {
    if (busy || stale) return;
    try {
      widget.review.apply();
      Navigator.of(context).pop(true);
    } on StateError {
      setState(() => stale = true);
    }
  }

  void beginCorrection() {
    final frame = widget.session.media.playback.state.frame;
    if (frame == null) return;
    setState(() {
      correctionScope++;
      correctionFrame = frame.presentationTime;
    });
  }

  void setStart(Duration duration) {
    final source = widget.session.document.state.document.source;
    // Snap to the source frame, never an estimated FPS.
    setState(
      () => start = duration < source.duration
          ? source.frameAt(duration)
          : duration,
    );
  }

  void validate(String key, bool valid) => setState(() {
    if (valid) {
      invalid.remove(key);
    } else {
      invalid.add(key);
    }
  });
}
