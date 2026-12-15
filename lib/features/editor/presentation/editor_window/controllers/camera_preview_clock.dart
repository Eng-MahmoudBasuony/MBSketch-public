import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// The inline inspector and modal borrow one clock for the current draft.
class CameraPreviewClock {
  final clock = ValueNotifier<double>(0);
  Timer? _timer;
  bool get playing => _timer != null;

  void start({
    required double start,
    required double end,
    required VoidCallback onFinished,
  }) {
    stop();
    final watch = Stopwatch()..start();
    clock.value = start;
    _timer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      final time =
          start + watch.elapsedMicroseconds / Duration.microsecondsPerSecond;
      clock.value = math.min(time, end);
      if (time < end || timer != _timer) return;
      stop();
      onFinished();
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    stop();
    clock.dispose();
  }
}
