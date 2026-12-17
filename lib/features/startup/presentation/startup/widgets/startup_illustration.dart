import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../domain/startup_artwork.dart';
import '../../../domain/startup_motion.dart';

part 'startup_illustration_geometry.dart';
part 'startup_illustration_painter.dart';
part 'startup_illustration_speed.dart';

/// Owns only the one presentation clock. The intro Cubit coordinates audio.
class StartupIllustration extends StatefulWidget {
  const StartupIllustration({
    super.key,
    required this.artwork,
    this.stopped = false,
    this.preparationReady = true,
    this.onMotion,
    this.onBegin,
    this.onProgress,
    this.onComplete,
  });
  final StartupArtwork artwork;
  final bool stopped;
  final bool preparationReady;
  final ValueChanged<double>? onMotion;
  final ValueChanged<bool>? onBegin;
  final ValueChanged<double>? onProgress;
  final VoidCallback? onComplete;

  @override
  State<StartupIllustration> createState() => _StartupIllustrationState();
}

class _StartupIllustrationState extends State<StartupIllustration>
    with TickerProviderStateMixin {
  final _motion = StartupMotion();
  Ticker? _loadingTicker;
  Duration _lastTick = Duration.zero;
  final _speed = _PresentedSpeed();

  void _advanceLoading(Duration elapsed) {
    final delta = elapsed - _lastTick;
    _lastTick = elapsed;
    _motion.advance(
      delta.inMicroseconds / Duration.microsecondsPerSecond,
      ready: widget.preparationReady,
    );
    _clock.value = _motion.progress;
  }

  late final AnimationController _clock =
      AnimationController(
          vsync: this,
          duration: StartupIllustrationGeometry.duration,
        )
        ..addListener(_changed)
        ..addStatusListener((status) {
          if (_begun && status == AnimationStatus.completed) _finish();
        });
  bool _begun = false, _complete = false;

  void _changed() {
    if (!_begun) return;
    final progress = StartupIllustrationGeometry.progress(_clock.value);
    widget.onProgress?.call(progress);
    final time = SchedulerBinding.instance.currentFrameTimeStamp;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _complete || widget.stopped) return;
      final speed = _speed.sample(time, progress);
      widget.onMotion?.call(speed);
    });
    if (_clock.value == 1) _finish();
  }

  void _finish() {
    if (_complete) return;
    _complete = true;
    _clock.stop();
    _loadingTicker?.stop();
    widget.onMotion?.call(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onComplete?.call();
    });
    // Finishing from an accessibility/post-frame update still needs a frame
    // with the complete stroke before acknowledging it to the coordinator.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final media = MediaQuery.of(context);
    final reduced = media.disableAnimations || media.accessibleNavigation;
    // Notify the intro Cubit outside build. No repeated cycle after Retry or resize.
    if (!_begun) {
      // A reduced/stopped presentation must paint its final composition on
      // the first frame, before onBegin can allow a ready transition.
      if (reduced || widget.stopped) _clock.value = 1;
      _begun = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.onBegin?.call(reduced);
        if (reduced || widget.stopped) {
          widget.onProgress?.call(1);
          _finish();
        } else if (widget.preparationReady) {
          _clock.forward();
        } else {
          _loadingTicker = createTicker(_advanceLoading)..start();
        }
      });
    } else if (reduced && !_complete) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _complete) return;
        _completeImmediately();
      });
    }
  }

  @override
  void didUpdateWidget(StartupIllustration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.stopped && !_complete) {
      _completeImmediately();
    }
  }

  void _completeImmediately() {
    _clock.stop();
    _clock.value = 1;
    _finish();
  }

  @override
  void dispose() {
    _loadingTicker?.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _StartupArtworkSurface(widget.artwork, _clock);
}
