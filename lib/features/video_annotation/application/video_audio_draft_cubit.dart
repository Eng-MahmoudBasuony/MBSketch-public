import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../application/audio_file_reader.dart';
import '../../../domain/project.dart' show AudioClip, newId;
import '../../../domain/scene_audio_rules.dart';
import '../../audio_leveling/domain/audio_leveling.dart';
import 'video_narration_rules.dart';
import '../domain/video_annotation_document.dart';
import 'video_audio_edits.dart';
import 'video_document_cubit.dart';

class VideoAudioDraftState {
  VideoAudioDraftState({
    required Iterable<VideoAudioPlacement> audio,
    required this.originalVolume,
    this.busy = false,
    this.error,
  }) : audio = List.unmodifiable(audio);
  final List<VideoAudioPlacement> audio;
  final double originalVolume;
  final bool busy;
  final String? error;
}

/// A route-local audio draft borrows document history and the shared reader.
/// Import/trim intents never rebuild playback or enter history until Apply.
class VideoAudioDraftCubit extends Cubit<VideoAudioDraftState> {
  VideoAudioDraftCubit({required this.owner, required this.reader})
    : original = owner.state.document,
      super(
        VideoAudioDraftState(
          audio: owner.state.document.audio,
          originalVolume: owner.state.document.originalAudioVolume,
          error: VideoAudioEdits.validationError(
            owner.state.document,
            owner.state.document.audio,
          ),
        ),
      );
  final VideoDocumentCubit owner;
  final AudioFileReader reader;
  final VideoAnnotationDocument original;
  int _generation = 0;

  bool get isCurrent {
    final current = owner.state.document;
    return !isClosed &&
        !owner.isClosed &&
        current.id == original.id &&
        identical(current.source, original.source) &&
        identical(current.audio, original.audio) &&
        current.originalAudioVolume == original.originalAudioVolume;
  }

  void _validate() {
    if (!isCurrent) {
      throw StateError('Video audio changed during editing.');
    }
  }

  void _update(List<VideoAudioPlacement> audio, double volume) {
    emit(
      VideoAudioDraftState(
        audio: audio,
        originalVolume: volume,
        error: VideoAudioEdits.validationError(original, audio),
      ),
    );
  }

  void volume(double volume) {
    if (state.busy) return;
    _validate();
    VideoAudioEdits.validateVolume(volume);
    _update(state.audio, volume);
  }

  void edit(String id, AudioClip clip, Duration start) {
    if (state.busy) return;
    _validate();
    final previous = state.audio.where((item) => item.id == id).single;
    final next = VideoAudioPlacement(
      id: id,
      clip: clip,
      start: start,
      sourceDuration: previous.sourceDuration,
    );
    _update([
      for (final item in state.audio) item.id == id ? next : item,
    ], state.originalVolume);
  }

  void remove(String id) {
    if (state.busy) return;
    _validate();
    _update(
      state.audio.where((item) => item.id != id).toList(),
      state.originalVolume,
    );
  }

  void position(String id, Duration start) {
    final item = state.audio.where((item) => item.id == id).single;
    edit(id, item.clip, start);
  }

  void clipVolume(String id, double volume) {
    _clipBehavior(id, volume: volume);
  }

  void clipDrawingOnly(String id, bool drawingOnly) {
    _clipBehavior(id, drawingOnly: drawingOnly);
  }

  void _clipBehavior(String id, {double? volume, bool? drawingOnly}) {
    final item = state.audio.where((item) => item.id == id).single;
    final clip = item.clip;
    edit(
      id,
      AudioClip(
        name: clip.name,
        data: clip.data,
        beforeLeveling: clip.beforeLeveling,
        trimStart: clip.trimStart,
        trimEnd: clip.trimEnd,
        volume: volume ?? clip.volume,
        drawingOnly: drawingOnly ?? clip.drawingOnly,
      ),
      item.start,
    );
  }

  bool levelAudio(
    VideoAudioDraftState source,
    List<PreparedAudioLevel> results,
  ) {
    _validate();
    if (state.busy || !identical(state, source)) return false;
    final audio = leveledVideoNarration(original, source.audio, results);
    if (identical(audio, source.audio)) return false;
    _update(audio, source.originalVolume);
    return true;
  }

  Future<void> importAudio(SceneAudioFile file, Duration start) async {
    if (isClosed || state.busy) return;
    _validate();
    final token = ++_generation, before = state;
    emit(
      VideoAudioDraftState(
        audio: before.audio,
        originalVolume: before.originalVolume,
        busy: true,
      ),
    );
    bool current() => !isClosed && token == _generation;
    try {
      if (before.audio.length >= maxSceneAudioClips) throw StateError('limit');
      final bytes = before.audio.fold<int>(
        0,
        (total, item) => total + item.clip.data.length * 3 ~/ 4,
      );
      final clip = await reader.read(file, bytes);
      if (!current()) return;
      final duration = await reader.duration(clip);
      if (!current()) return;
      _validate();
      final next = VideoAudioPlacement(
        id: newId(),
        clip: clip,
        start: start,
        sourceDuration: Duration(
          microseconds: (duration * Duration.microsecondsPerSecond).round(),
        ),
      );
      // An overlong import remains editable for explicit trimming. Apply rejects
      // unresolved conflicts; the approved source is never silently shortened.
      _update([...before.audio, next], before.originalVolume);
    } catch (error, stackTrace) {
      if (current()) {
        addError(error, stackTrace);
        emit(
          VideoAudioDraftState(
            audio: before.audio,
            originalVolume: before.originalVolume,
            error: 'Unable to import audio.',
          ),
        );
      }
    }
  }

  bool apply() {
    _validate();
    if (state.busy || state.error != null) {
      throw StateError('Audio draft is not ready.');
    }
    if (state.originalVolume == original.originalAudioVolume &&
        state.audio.length == original.audio.length &&
        state.audio.indexed.every(
          (item) =>
              VideoAudioEdits.samePlacement(item.$2, original.audio[item.$1]),
        )) {
      return false;
    }
    return owner.commit(
      owner.state.document.copyWith(
        audio: state.audio,
        originalAudioVolume: state.originalVolume,
      ),
    );
  }

  @override
  Future<void> close() {
    ++_generation;
    return super.close();
  }
}
