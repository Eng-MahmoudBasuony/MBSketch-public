import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/renderer.dart';
import '../../../../../core/rendering/timeline.dart';

abstract final class FilmstripLimits {
  static const thumbnailWidth = 96.0;
  static const rasterScale = 2;
  static const maxRasterHeight = 384;
  static const maxSamples = 16;
  static const maxPictures = 96;
  static const maxBytes = 16 * 1024 * 1024;
  static List<double> samples(double duration, double width) {
    final count = (width / thumbnailWidth).ceil().clamp(1, maxSamples);
    return List.generate(count, (i) => duration * (i + 1) / count);
  }
}

/// Editor-owned raster cache. Jobs are deduplicated and bounded; document
/// identity is part of the key and late results are discarded after disposal.
class FilmstripCache extends ChangeNotifier {
  final _images = <(ScenePlan, ProjectSettings, double), ui.Image>{};
  final _pending = <(ScenePlan, ProjectSettings, double), Future<ui.Image?>>{};
  Future<void> _tail = Future.value();
  int _generation = 0;
  bool _disposed = false;
  int _bytes = 0;
  int get count => _images.length;
  int get bytes => _bytes;

  /// Keep unchanged scenes warm and retire work for superseded scene plans.
  /// The owner calls this on a compiled-plan change, never during painting.
  void retain(ProjectPlan? plan) {
    final scenes = {
      for (final segment in plan?.segments ?? <SceneSegment>[]) segment.plan,
    };
    bool valid((ScenePlan, ProjectSettings, double) key) =>
        scenes.contains(key.$1) && identical(key.$2, plan?.project.settings);
    for (final key in _images.keys.where((key) => !valid(key)).toList()) {
      final image = _images.remove(key)!;
      _bytes -= image.width * image.height * 4;
      image.dispose();
    }
    _pending.removeWhere((key, _) => !valid(key));
  }

  ui.Image? image(ScenePlan plan, ProjectSettings settings, double time) {
    final key = (plan, settings, time);
    final hit = _images.remove(key);
    if (hit != null) _images[key] = hit;
    return hit;
  }

  Future<ui.Image?> thumbnail(
    ScenePlan plan,
    ProjectSettings settings,
    double time,
    DoodleRenderer renderer,
  ) {
    final key = (plan, settings, time);
    final hit = image(plan, settings, time);
    if (hit != null) return Future.value(hit);
    if (_disposed) return Future.value(null);
    final pending = _pending[key];
    if (pending != null) return pending;
    if (_pending.length >= FilmstripLimits.maxPictures) {
      return Future.value(null);
    }
    final generation = _generation;
    final completer = Completer<ui.Image?>();
    _pending[key] = completer.future;
    _tail = _tail.then((_) async {
      ui.Picture? picture;
      try {
        if (_disposed ||
            generation != _generation ||
            !identical(_pending[key], completer.future)) {
          completer.complete(null);
          return;
        }
        final width =
            (FilmstripLimits.thumbnailWidth * FilmstripLimits.rasterScale)
                .round();
        final height = (width * settings.size.height / settings.size.width)
            .round()
            .clamp(1, FilmstripLimits.maxRasterHeight);
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.scale(
          width / settings.size.width,
          height / settings.size.height,
        );
        canvas.clipRect(Offset.zero & settings.size);
        renderer.paintScene(canvas, settings, plan, time, showHand: false);
        picture = recorder.endRecording();
        final rendered = await picture.toImage(width, height);
        if (_disposed ||
            generation != _generation ||
            !identical(_pending[key], completer.future)) {
          rendered.dispose();
          completer.complete(null);
          return;
        }
        _images[key] = rendered;
        _bytes += width * height * 4;
        while (_images.length > FilmstripLimits.maxPictures ||
            _bytes > FilmstripLimits.maxBytes) {
          final old = _images.remove(_images.keys.first)!;
          _bytes -= old.width * old.height * 4;
          old.dispose();
        }
        completer.complete(rendered);
        notifyListeners();
      } catch (error, stack) {
        completer.complete(null);
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'scene filmstrip',
          ),
        );
      } finally {
        picture?.dispose();
        if (identical(_pending[key], completer.future)) _pending.remove(key);
      }
    });
    return completer.future;
  }

  void clear() {
    _generation++;
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
    _pending.clear();
    _bytes = 0;
  }

  @override
  void dispose() {
    _disposed = true;
    clear();
    super.dispose();
  }
}

class SceneFilmstrip extends StatelessWidget {
  const SceneFilmstrip({
    super.key,
    required this.plan,
    required this.settings,
    required this.renderer,
    required this.cache,
  });
  final ScenePlan plan;
  final ProjectSettings settings;
  final DoodleRenderer renderer;
  final FilmstripCache cache;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: LayoutBuilder(
      builder: (context, box) => CustomPaint(
        size: Size.infinite,
        painter: _FilmstripPainter(
          plan,
          settings,
          renderer,
          cache,
          FilmstripLimits.samples(
            plan.graphics.fold<double>(
              0,
              (end, g) => math.max(end, math.min(g.playbackEnd, plan.duration)),
            ),
            box.maxWidth,
          ),
        ),
      ),
    ),
  );
}

class _FilmstripPainter extends CustomPainter {
  _FilmstripPainter(
    this.plan,
    this.settings,
    this.renderer,
    this.cache,
    this.times,
  ) : super(repaint: cache);
  final ScenePlan plan;
  final ProjectSettings settings;
  final DoodleRenderer renderer;
  final FilmstripCache cache;
  final List<double> times;
  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width / times.length;
    for (var i = 0; i < times.length; i++) {
      final cell = Rect.fromLTWH(i * width, 0, width, size.height);
      final scale = math.min(
        width / settings.size.width,
        size.height / settings.size.height,
      );
      canvas.save();
      canvas.clipRect(cell);
      canvas.translate(
        cell.left + (width - settings.size.width * scale) / 2,
        (size.height - settings.size.height * scale) / 2,
      );
      final image = cache.image(plan, settings, times[i]);
      if (image != null) {
        canvas.drawImageRect(
          image,
          Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          Rect.fromLTWH(
            0,
            0,
            settings.size.width * scale,
            settings.size.height * scale,
          ),
          Paint()..filterQuality = FilterQuality.low,
        );
      } else {
        unawaited(cache.thumbnail(plan, settings, times[i], renderer));
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FilmstripPainter old) =>
      old.plan != plan ||
      old.settings != settings ||
      old.times.length != times.length;
}
