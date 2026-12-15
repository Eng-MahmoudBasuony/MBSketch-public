import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/renderer.dart';
import '../../../../core/rendering/timeline.dart';

/// Sequential, bounded derived images. Each job owns and releases its artwork;
/// no editor plan or document resource is retained by the thumbnail cache.
class ProjectPreviewService {
  ProjectPreviewService({this.resolve, this.revision, this.waitForIdle});

  // Derived thumbnails have lower priority than input/scroll animations. This
  // yields work; it does not move dart:ui resources to another isolate.
  Future<void> _schedulerIdle() async {
    final scheduler = SchedulerBinding.instance;
    do {
      if (scheduler.transientCallbackCount > 0) {
        await scheduler.endOfFrame;
      } else {
        // Let pending input enter the event loop before starting derived work.
        await _eventTurn();
      }
    } while (!_closed && scheduler.transientCallbackCount > 0);
  }

  final Future<void> Function()? waitForIdle;
  final _eventTurns = <Timer, Completer<void>>{};

  Future<void> _eventTurn() {
    final done = Completer<void>();
    late final Timer timer;
    timer = Timer(Duration.zero, () {
      _eventTurns.remove(timer);
      done.complete();
    });
    _eventTurns[timer] = done;
    return done.future;
  }

  static const scrollQuietPeriod = Duration(milliseconds: 120);
  int _scrollRevision = 0, _sampledScrollRevision = 0;
  Timer? _scrollTimer;
  Completer<void>? _scrollSettled;

  /// Input intent from the shared preview widget, including wheel scrolling
  /// that does not register an animation ticker. One timer serves all cards.
  void noteScroll() {
    if (_closed) return;
    _scrollRevision++;
    _scrollSettled ??= Completer<void>();
    if (_scrollTimer == null) {
      _sampledScrollRevision = _scrollRevision;
      _scrollTimer = Timer(scrollQuietPeriod, _checkScrollSettled);
    }
  }

  void _checkScrollSettled() {
    if (!_closed && _sampledScrollRevision != _scrollRevision) {
      _sampledScrollRevision = _scrollRevision;
      _scrollTimer = Timer(scrollQuietPeriod, _checkScrollSettled);
      return;
    }
    _scrollTimer = null;
    _scrollSettled?.complete();
    _scrollSettled = null;
  }

  final _closing = Completer<void>();

  Future<void> _yield() async {
    while (!_closed) {
      while (!_closed && _scrollSettled != null) {
        await Future.any([_scrollSettled!.future, _closing.future]);
      }
      if (_closed) return;
      await Future.any([
        waitForIdle?.call() ?? _schedulerIdle(),
        _closing.future,
      ]);
      // Input can arrive while yielding to the scheduler/event loop.
      if (_scrollSettled == null) return;
    }
  }

  final Future<DoodleProject> Function(DoodleProject)? resolve;
  final Future<String> Function(DoodleProject)? revision;
  static const maximumEntries = 8;
  static const width = 640;
  final _cache =
      <String, ({DoodleProject source, String revision, Uint8List bytes})>{};
  Future<void> _tail = Future.value();
  bool _closed = false;

  Future<Uint8List?> load(DoodleProject project) {
    final result = _tail.then((_) async {
      if (_closed) return null;
      final stamp = await revision?.call(project) ?? '';
      if (_closed) return null;
      final cached = _cache[project.id];
      if (cached != null &&
          identical(cached.source, project) &&
          cached.revision == stamp) {
        return cached.bytes;
      }
      await _yield();
      if (_closed) return null;
      final store = _PreviewArtworkStore(
        waitForIdle: _yield,
        cancelled: () => _closed,
      );
      try {
        final source = await resolve?.call(project) ?? project;
        if (_closed || source.scenes.isEmpty) return null;
        final settings = source.settings.copyWith(showBrand: false);
        final previewScene = source.scenes.firstWhere(
          (scene) => scene.graphics.any((graphic) => graphic.visible),
          orElse: () => source.scenes.first,
        );
        final scene = await ScenePlan.build(previewScene, settings, store);
        if (_closed) return null;
        final size = settings.size;
        final scale =
            width / (size.width > size.height ? size.width : size.height);
        final imageWidth = (size.width * scale).round().clamp(1, width);
        final height = (size.height * scale).round().clamp(1, width);
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder)
          ..scale(imageWidth / size.width, height / size.height);
        canvas.clipRect(ui.Offset.zero & size);
        DoodleRenderer(store).paintScene(
          canvas,
          settings,
          scene,
          0,
          editing: true,
          showHand: false,
          usePreviewCache: false,
        );
        final picture = recorder.endRecording();
        try {
          await _yield();
          if (_closed) return null;
          final image = await picture.toImage(imageWidth, height);
          try {
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            if (_closed || data == null) return null;
            final bytes = data.buffer.asUint8List(
              data.offsetInBytes,
              data.lengthInBytes,
            );
            _cache.remove(project.id);
            _cache[project.id] = (
              source: project,
              revision: stamp,
              bytes: bytes,
            );
            while (_cache.length > maximumEntries) {
              _cache.remove(_cache.keys.first);
            }
            return bytes;
          } finally {
            image.dispose();
          }
        } finally {
          picture.dispose();
        }
      } on _PreviewCancelled {
        return null;
      } finally {
        await store.dispose();
      }
    });
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace trace) {});
    return result;
  }

  Future<void> close() async {
    _closed = true;
    if (!_closing.isCompleted) _closing.complete();
    _scrollTimer?.cancel();
    _scrollTimer = null;
    _scrollSettled?.complete();
    _scrollSettled = null;
    for (final entry in _eventTurns.entries) {
      entry.key.cancel();
      entry.value.complete();
    }
    _eventTurns.clear();
    _cache.clear();
    await _tail;
  }
}

/// Uses the shared artwork loader unchanged, yielding before each independent
/// graphic rather than letting a whole thumbnail monopolize the UI isolate.
class _PreviewArtworkStore extends ArtworkStore {
  _PreviewArtworkStore({required this.waitForIdle, required this.cancelled});
  final Future<void> Function() waitForIdle;
  final bool Function() cancelled;

  @override
  Future<Artwork> load(Graphic graphic) async {
    await waitForIdle();
    if (cancelled() || isDisposed) throw const _PreviewCancelled();
    return super.load(graphic);
  }
}

class _PreviewCancelled implements Exception {
  const _PreviewCancelled();
}
