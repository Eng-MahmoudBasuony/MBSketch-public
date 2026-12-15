import 'dart:async';

import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/renderer.dart';
import '../../../drawing/domain/drawing_stroke.dart';
import '../../../drawing/domain/sessions/drawing_cubit.dart';
import '../../domain/annotation_timing.dart';
import '../../domain/audio/video_audio_edits.dart';
import '../../domain/audio/video_audio_mixer.dart';
import '../../domain/contracts/video_playback.dart';
import '../../domain/sessions/video_document_cubit.dart';
import '../../domain/sessions/video_playback_cubit.dart';
import '../../domain/video_annotation_document.dart';
import '../../domain/video_annotation_edits.dart';
import '../../domain/video_drawing_audio_windows.dart';
import '../../domain/video_drawing_session.dart';
import '../../domain/video_ink_renderer.dart';
import '../../domain/video_media_session.dart';
import 'video_canvas_move_cubit.dart';
import 'video_ink_cubit.dart';
import 'video_selection_cubit.dart';

/// Route composition boundary. Views borrow these independent document/draft/
/// preparation owners; closing this session disposes only its transferred player
/// and resources it created, never an external inspector/mixer or user assets.
class VideoWorkspaceSession {
  VideoWorkspaceSession({
    required VideoAnnotationDocument document,
    required VideoPlayback player,
    required VideoAudioMixer mixer,
  }) : document = VideoDocumentCubit(document),
       media = VideoMediaSession(player: player, mixer: mixer) {
    selection = VideoSelectionCubit(this.document);
    ink = VideoInkCubit(artwork);
    renderer = VideoInkRenderer(DoodleRenderer(artwork));
    editing = VideoDrawingSession(
      document: this.document,
      playback: media.playback,
      drawing: drawing,
    );
    moving = VideoCanvasMoveCubit(
      document: this.document,
      playback: media.playback,
      ink: ink,
    );
    _subscription = this.document.stream.listen((state) {
      _prepare(state.document);
    });
    _hands = artwork.loadHands();
    ready = _prepare(document);
  }
  final VideoDocumentCubit document;
  final VideoMediaSession media;
  final ArtworkStore artwork = ArtworkStore();
  final DrawingCubit drawing = DrawingCubit();
  late final VideoSelectionCubit selection;
  late final VideoInkCubit ink;
  late final VideoInkRenderer renderer;
  late final VideoDrawingSession editing;
  late final VideoCanvasMoveCubit moving;
  late final Future<void> ready;
  late final Future<void> _hands;
  late final StreamSubscription<VideoDocumentState> _subscription;
  final _preparations = <Future<void>>{};
  PreparedVideoDrawingAudio? _drawingAudio;
  Future<void>? _closing;

  Future<void> _prepare(VideoAnnotationDocument snapshot) {
    if (_closing != null) return Future.value();
    final work = () async {
      await _hands;
      if (_closing != null || !identical(document.state.document, snapshot)) {
        return;
      }
      if (snapshot.audio.any((a) => a.clip.drawingOnly)) {
        // Gated sound depends on compiled ink and current tracking visibility.
        // Do not prepare a stale mix or compute activity while painting frames.
        final preparation = ink.prepare(snapshot);
        await Future.wait([
          preparation,
          media.update(
            snapshot,
            prepareDrawingWindows: () async {
              await preparation;
              final prepared = ink.state.plan;
              if (prepared == null ||
                  ink.state.preparing ||
                  ink.state.error != null ||
                  !identical(prepared.document.source, snapshot.source) ||
                  !identical(
                    prepared.document.annotations,
                    snapshot.annotations,
                  ) ||
                  !identical(prepared.document.targets, snapshot.targets) ||
                  !identical(
                    prepared.document.drawingSettings,
                    snapshot.drawingSettings,
                  )) {
                throw StateError(
                  'Drawing audio preparation was superseded or failed.',
                );
              }
              _drawingAudio = PreparedVideoDrawingAudio.prepare(
                prepared,
                previous: _drawingAudio,
              );
              return _drawingAudio!.windows;
            },
          ),
        ]);
      } else {
        await Future.wait([ink.prepare(snapshot), media.update(snapshot)]);
      }
    }();
    _preparations.add(work);
    // Preparation failures are exposed by ink/media states; hand loading errors
    // remain on ready rather than becoming an unhandled subscription future.
    final observed = work.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    observed.whenComplete(() => _preparations.remove(work));
    return work;
  }

  bool addDrawing({
    required VideoDrawingAnchor anchor,
    required DrawingStroke stroke,
    required AnnotationTiming timing,
    required String name,
  }) => document.commit(
    VideoAnnotationEdits.addStroke(
      document: document.state.document,
      anchor: anchor,
      stroke: stroke,
      timing: timing,
      name: name,
    ),
  );

  bool removeAnnotation(String id) =>
      document.commit(VideoAnnotationEdits.remove(document.state.document, id));

  bool setOriginalAudioVolume(double volume) => document.commit(
    VideoAudioEdits.originalVolume(document.state.document, volume),
  );

  bool addAudio(VideoAudioPlacement placement) =>
      document.commit(VideoAudioEdits.add(document.state.document, placement));

  bool replaceAudio(VideoAudioPlacement placement) => document.commit(
    VideoAudioEdits.replace(document.state.document, placement),
  );

  bool removeAudio(String id) =>
      document.commit(VideoAudioEdits.remove(document.state.document, id));

  /// Audition borrows the audio output only after native playback has stopped.
  /// A failed pause or superseded source cannot open an editable audio draft.
  Future<Duration?> prepareAudioEdit() => preparePausedEdit();

  Future<Duration?> preparePausedEdit() async {
    if (_closing != null || document.isClosed) return null;
    final source = document.state.document.source;
    await media.playback.pause();
    if (_closing != null || document.isClosed || media.isClosed) return null;
    final playback = media.playback.state;
    if (media.state.phase != VideoMediaPhase.ready ||
        !identical(document.state.document.source, source) ||
        !identical(playback.source, source) ||
        playback.frame == null ||
        (playback.phase != VideoPlaybackPhase.paused &&
            playback.phase != VideoPlaybackPhase.ended)) {
      return null;
    }
    final position = playback.position;
    return position.isNegative || position > source.duration ? null : position;
  }

  Future<void> close() => _closing ??= _dispose();
  Future<void> _dispose() async {
    Object? failure;
    StackTrace? failureStack;
    // A native teardown failure must not strand unrelated Dart subscriptions,
    // image resources or document history. Preserve the first failure for callers.
    Future<void> release(FutureOr<void> Function() dispose) async {
      try {
        await dispose();
      } catch (error, stack) {
        failure ??= error;
        failureStack ??= stack;
      }
    }

    await release(_subscription.cancel);
    await release(selection.close);
    await release(moving.close);
    await release(editing.close);
    await release(drawing.close);
    await release(ink.close);
    await release(media.close);
    // Cancelled preparation may still await Flutter's owned image decoder.
    // Wait before disposing pictures/hands borrowed by that work.
    await Future.wait(
      _preparations.map(
        (work) => work.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
      ),
    );
    await release(artwork.dispose);
    _drawingAudio = null;
    await release(document.close);
    if (failure != null) Error.throwWithStackTrace(failure!, failureStack!);
  }
}
