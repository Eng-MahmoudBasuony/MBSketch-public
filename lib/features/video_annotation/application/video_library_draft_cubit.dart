import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/project.dart';
import '../../../engine/artwork.dart';
import '../domain/annotation_timing.dart';
import 'video_annotation_edits.dart';
import 'video_document_cubit.dart';
import 'video_playback_cubit.dart';

class VideoLibraryDraftState {
  const VideoLibraryDraftState({
    this.graphic,
    this.artwork,
    this.bounds,
    this.preparing = false,
    this.stale = false,
    this.error,
  });
  final Graphic? graphic;
  final Artwork? artwork;
  final Rect? bounds;
  final bool preparing, stale;
  final Object? error;
  bool get canApply =>
      graphic != null &&
      bounds != null &&
      !preparing &&
      !stale &&
      error == null;
}

/// A paused-frame insertion draft. Borrows the catalog artwork cache and owners;
/// selection/rectangle changes never rebuild playback or enter document history.
class VideoLibraryDraftCubit extends Cubit<VideoLibraryDraftState> {
  VideoLibraryDraftCubit({
    required this.owner,
    required this.playback,
    required this.artwork,
    required this.anchor,
    required this.clock,
  }) : revision = owner.state.revision,
       super(const VideoLibraryDraftState()) {
    _validate();
    _documentChanges = owner.stream.listen((_) => _invalidateIfChanged());
    _playbackChanges = playback.stream.listen((_) => _invalidateIfChanged());
  }
  final VideoDocumentCubit owner;
  final VideoPlaybackCubit playback;
  final ArtworkStore artwork;
  final VideoDrawingAnchor anchor;
  final Duration clock;
  final int revision;
  late final StreamSubscription _documentChanges, _playbackChanges;
  int _generation = 0;
  bool _closing = false;

  void _validate() {
    if (_closing ||
        isClosed ||
        owner.isClosed ||
        playback.isClosed ||
        owner.state.revision != revision ||
        playback.state.phase != VideoPlaybackPhase.paused ||
        playback.state.frame?.presentationTime != anchor.frame ||
        playback.state.frame?.clockTime != clock ||
        !identical(playback.state.source, owner.state.document.source)) {
      throw StateError('Video library insertion is stale.');
    }
    anchor.validate(owner.state.document);
  }

  void _invalidateIfChanged() {
    if (isClosed || state.stale) return;
    try {
      _validate();
    } catch (error) {
      _generation++;
      emit(
        VideoLibraryDraftState(
          graphic: state.graphic,
          artwork: state.artwork,
          bounds: state.bounds,
          stale: true,
          error: error,
        ),
      );
    }
  }

  Future<void> choose(
    Future<Graphic> Function() read, {
    bool useArtworkSize = false,
  }) async {
    try {
      _validate();
    } on StateError {
      _invalidateIfChanged();
      return;
    }
    final generation = ++_generation;
    emit(const VideoLibraryDraftState(preparing: true));
    try {
      var graphic = await read();
      if (_closing || isClosed || generation != _generation) return;
      _validate();
      if (!graphic.width.isFinite ||
          graphic.width <= 0 ||
          !graphic.height.isFinite ||
          graphic.height <= 0 ||
          !graphic.rotation.isFinite ||
          !graphic.fontSize.isFinite ||
          graphic.fontSize <= 0) {
        throw ArgumentError('Invalid library graphic geometry.');
      }
      final loaded = await artwork.load(graphic);
      if (_closing || isClosed || generation != _generation) return;
      _validate();
      if (!loaded.size.isFinite || loaded.size.isEmpty) {
        throw ArgumentError('Empty library artwork.');
      }
      if (useArtworkSize) {
        graphic = graphic.copyWith(
          width: loaded.size.width,
          height: loaded.size.height,
        );
      }
      emit(VideoLibraryDraftState(graphic: graphic, artwork: loaded));
    } catch (error) {
      if (!_closing && !isClosed && generation == _generation) {
        emit(VideoLibraryDraftState(error: error));
      }
    }
  }

  void place(Rect rectangle) {
    _validate();
    final graphic = state.graphic;
    if (graphic == null || state.preparing) return;
    final source = owner.state.document.source;
    if (!rectangle.isFinite ||
        rectangle.isEmpty ||
        rectangle.left < 0 ||
        rectangle.top < 0 ||
        rectangle.right > source.width ||
        rectangle.bottom > source.height) {
      throw ArgumentError('Library placement must be inside the source image.');
    }
    // Contain the original aspect ratio in the user's box, never distort it.
    final fit = math.min(
      rectangle.width / graphic.width,
      rectangle.height / graphic.height,
    );
    final bounds = Rect.fromCenter(
      center: rectangle.center,
      width: graphic.width * fit,
      height: graphic.height * fit,
    );
    emit(
      VideoLibraryDraftState(
        graphic: graphic,
        artwork: state.artwork,
        bounds: bounds,
      ),
    );
  }

  void reset() {
    _validate();
    _generation++;
    emit(const VideoLibraryDraftState());
  }

  bool apply(AnnotationTiming timing) {
    _validate();
    if (!state.canApply) return false;
    return owner.commit(
      VideoAnnotationEdits.addGraphic(
        document: owner.state.document,
        anchor: anchor,
        graphic: state.graphic!,
        displayedBounds: state.bounds!,
        timing: timing,
      ),
    );
  }

  @override
  Future<void> close() async {
    _closing = true;
    _generation++;
    await Future.wait([_documentChanges.cancel(), _playbackChanges.cancel()]);
    await super.close();
  }
}
