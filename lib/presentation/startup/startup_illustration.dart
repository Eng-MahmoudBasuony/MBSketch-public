import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../application/startup_motion.dart';

import '../../infrastructure/startup_artwork_assets.dart';

/// Geometry in the approved asset's viewBox, uniformly fitted to any viewport.
/// These are artwork coordinates, never editor/document element coordinates.
abstract final class StartupIllustrationGeometry {
  static const size = Size(1672, 941);
  static const logo = Rect.fromLTRB(459, 282, 1195, 522);
  static const stroke = Rect.fromLTRB(480, 530, 1080, 602);
  static const pencil = Rect.fromLTRB(1068, 485, 1268, 614);
  static const caption = Rect.fromLTRB(670, 616, 1005, 675);
  static const pencilTip = Offset(1076, 578);
  static const duration = Duration(milliseconds: 1400);
  static const revealWidth = 24.0;
  static const minimumCaptionFontSize = 14.0;
  static const captionFontSize = 37.0;
  static const liveCaptionTop = 623.0;
  static final path = _path();
  static final metric = path.computeMetrics().single;

  static Path _path() {
    const points = <Offset>[
      Offset(487, 591),
      Offset(505, 582.5),
      Offset(523, 576),
      Offset(541, 571),
      Offset(559, 566),
      Offset(577, 561.5),
      Offset(595, 557.5),
      Offset(613, 554.5),
      Offset(631, 551.5),
      Offset(649, 549),
      Offset(667, 546.5),
      Offset(685, 544.5),
      Offset(703, 543.5),
      Offset(721, 541.5),
      Offset(739, 540.5),
      Offset(757, 540),
      Offset(775, 540),
      Offset(793, 540),
      Offset(811, 540),
      Offset(829, 540.5),
      Offset(847, 541),
      Offset(865, 542),
      Offset(883, 543),
      Offset(901, 544.5),
      Offset(919, 546),
      Offset(937, 547.5),
      Offset(955, 550),
      Offset(973, 552.5),
      Offset(991, 555.5),
      Offset(1009, 558.5),
      Offset(1027, 561.5),
      Offset(1045, 565.5),
      Offset(1063, 569.5),
      pencilTip,
    ];
    final result = Path()..moveTo(points.first.dx, points.first.dy);
    // Interpolate the sampled centerline; no sharp polyline rotations.
    for (var i = 0; i < points.length - 1; i++) {
      final before = points[math.max(0, i - 1)];
      final start = points[i], end = points[i + 1];
      final after = points[math.min(points.length - 1, i + 2)];
      final a = start + (end - before) / 6;
      final b = end - (after - start) / 6;
      result.cubicTo(a.dx, a.dy, b.dx, b.dy, end.dx, end.dy);
    }
    return result;
  }

  // Analytic easing avoids cubic-solver plateaus at very slow loading speeds.
  static double progress(double value) =>
      .5 - .5 * math.cos(math.pi * value.clamp(0.0, 1.0));

  static ui.Tangent tangent(double progress) =>
      metric.getTangentForOffset(metric.length * progress.clamp(0.0, 1.0))!;
}

/// Owns only the one presentation clock. Coordination/audio live in application.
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
  final StartupArtworkAssets artwork;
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
  double _lastPresentedProgress = 0;
  Duration? _lastPresentedTime;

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
      final delta = _lastPresentedTime == null
          ? Duration.zero
          : time - _lastPresentedTime!;
      final distance = progress - _lastPresentedProgress;
      // A resumed frame must not sound like the unpresented intervening motion.
      final speed =
          delta > StartupMotion.soundFreshness || delta <= Duration.zero
          ? 0.0
          : distance / (delta.inMicroseconds / 1000000);
      _lastPresentedTime = time;
      _lastPresentedProgress = progress;
      widget.onMotion?.call(speed.clamp(0.0, 1.0));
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
    // Notify application outside build. No repeated cycle after Retry or resize.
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
        } else {
          if (widget.preparationReady) {
            _clock.forward();
          } else {
            _loadingTicker = createTicker(_advanceLoading)..start();
          }
        }
      });
    } else if (reduced && !_complete) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _complete) return;
        _clock.stop();
        _clock.value = 1;
        _finish();
      });
    }
  }

  @override
  void didUpdateWidget(StartupIllustration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.stopped && !_complete) {
      _clock.stop();
      _clock.value = 1;
      _finish();
    }
  }

  @override
  void dispose() {
    _loadingTicker?.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: StartupIllustrationPainter(widget.artwork, _clock),
        size: Size.infinite,
      ),
    ),
  );
}

class StartupIllustrationPainter extends CustomPainter {
  StartupIllustrationPainter(this.artwork, this.clock)
    : loaded = artwork.isReady,
      super(repaint: clock);
  final bool loaded;
  final StartupArtworkAssets artwork;
  final Animation<double> clock;

  void _image(Canvas canvas, ui.Image? image, Rect bounds) {
    if (image == null) return;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      bounds,
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final geometry = StartupIllustrationGeometry.size;
    // Cover paper independently; artwork composition uses contain to stay intact.
    final paper = artwork.paper;
    if (paper != null) {
      paintImage(
        canvas: canvas,
        rect: Offset.zero & size,
        image: paper,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
      );
    }
    final scale = math.min(
      size.width / geometry.width,
      size.height / geometry.height,
    );
    canvas.save();
    canvas.translate(
      (size.width - geometry.width * scale) / 2,
      (size.height - geometry.height * scale) / 2,
    );
    canvas.scale(scale);
    _image(canvas, artwork.logo, StartupIllustrationGeometry.logo);
    final progress = StartupIllustrationGeometry.progress(clock.value);
    if (progress > 0 && progress < 1) {
      canvas.saveLayer(StartupIllustrationGeometry.stroke, Paint());
      _image(canvas, artwork.stroke, StartupIllustrationGeometry.stroke);
      canvas.saveLayer(
        StartupIllustrationGeometry.stroke,
        Paint()..blendMode = BlendMode.dstIn,
      );
      canvas.drawPath(
        StartupIllustrationGeometry.metric.extractPath(
          0,
          StartupIllustrationGeometry.metric.length * progress,
        ),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = StartupIllustrationGeometry.revealWidth
          ..strokeCap = StrokeCap.butt,
      );
      canvas.restore();
      canvas.restore();
    } else if (progress == 1) {
      _image(canvas, artwork.stroke, StartupIllustrationGeometry.stroke);
    }
    final tangent = StartupIllustrationGeometry.tangent(progress);
    final finalTangent = StartupIllustrationGeometry.tangent(1);
    canvas.save();
    canvas.translate(tangent.position.dx, tangent.position.dy);
    // Preserve exact reference pencil angle at the final point; travel follows
    // the local tangent rather than rotating an unrelated icon about its center.
    canvas.rotate(
      math.atan2(tangent.vector.dy, tangent.vector.dx) -
          math.atan2(finalTangent.vector.dy, finalTangent.vector.dx),
    );
    _image(
      canvas,
      artwork.pencil,
      StartupIllustrationGeometry.pencil.shift(
        -StartupIllustrationGeometry.pencilTip,
      ),
    );
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(StartupIllustrationPainter oldDelegate) =>
      artwork != oldDelegate.artwork ||
      clock != oldDelegate.clock ||
      loaded != oldDelegate.loaded;
}
