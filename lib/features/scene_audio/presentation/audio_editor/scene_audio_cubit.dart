import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/document/domain/scene_audio_rules.dart';
import '../../../../core/media/audio_file_reader.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import '../../../../core/media/waveform_cubit.dart';

export '../../../../core/document/domain/scene_audio_rules.dart';
export '../../../../core/media/audio_file_reader.dart' show SceneAudioFile;

part 'scene_audio_state.dart';

/// Borrows the editor and waveform repository. Owns only an uncommitted draft.
class SceneAudioCubit extends Cubit<SceneAudioState> {
  SceneAudioCubit(this.editor, this.waveforms)
    : source = editor.state.scene,
      revision = editor.state.revision,
      epoch = editor.documentEpoch,
      super(
        SceneAudioState(
          clips: editor.state.scene.audioClips,
          sequential: editor.state.scene.audioSequential,
        ),
      );
  final EditorCubit editor;
  final WaveformRepository waveforms;
  final Scene source;
  final int revision, epoch;
  int _generation = 0;
  void _update(List<SceneAudioClip> clips, bool sequential) {
    if (state.busy) return;
    final arranged = arrangeSceneAudio(clips, sequential);
    emit(
      SceneAudioState(
        clips: arranged,
        sequential: sequential,
        error: validateSceneAudio(arranged),
        failed: state.failed,
      ),
    );
  }

  void setSequential(bool value) => _update(state.clips, value);
  void edit(String id, AudioClip clip, double start) => _update([
    for (final c in state.clips)
      c.id == id ? c.copyWith(clip: clip, start: start) : c,
  ], state.sequential);

  /// Merge partial changes against the latest draft, even before a UI rebuild.
  void adjustClip(
    SceneAudioClip displayed, {
    double? placement,
    double? start,
    double? end,
    double? volume,
  }) {
    if (isClosed || state.busy) return;
    final current = state.clips.where((c) => c.id == displayed.id).firstOrNull;
    if (current == null) return;
    final audio = current.clip;
    // Replacing a recording keeps the placement ID. Ignore its old controls.
    if (audio.name != displayed.clip.name ||
        audio.data != displayed.clip.data) {
      return;
    }
    final adjusted = start == null && end == null && volume == null
        ? audio
        : AudioClip(
            name: audio.name,
            data: audio.data,
            beforeLeveling: audio.beforeLeveling,
            trimStart: start ?? audio.trimStart,
            trimEnd: end ?? audio.trimEnd,
            volume: volume ?? audio.volume,
            drawingOnly: audio.drawingOnly,
          );
    edit(current.id, adjusted, placement ?? current.start);
  }

  void remove(String id) =>
      _update(state.clips.where((c) => c.id != id).toList(), state.sequential);
  void reorder(int oldIndex, int newIndex) {
    if (state.busy) return;
    final clips = [...state.clips];
    clips.insert(newIndex, clips.removeAt(oldIndex));
    _update(clips, state.sequential);
  }

  Future<void> prepare() async {
    if (!state.clips.any((c) => c.sourceDuration == 0)) return;
    await _load(const [], prepareLegacy: true);
  }

  Future<void> add(List<SceneAudioFile> files) =>
      _load(files, prepareLegacy: true);

  late final _reader = AudioFileReader(waveforms);

  /// A failed replacement retains the approved source. Identity, gain and
  /// placement remain owned by the existing clip; trims reset for the new file.
  Future<void> replace(String id, SceneAudioFile file) async {
    if (isClosed || state.busy) return;
    final original = state.clips.where((c) => c.id == id).firstOrNull;
    if (original == null) return;
    final generation = ++_generation;
    final clips = state.clips;
    final sequential = state.sequential;
    emit(SceneAudioState(clips: clips, sequential: sequential, busy: true));
    try {
      final bytes = clips
          .where((c) => c.id != id)
          .fold<int>(0, (n, c) => n + c.clip.data.length * 3 ~/ 4);
      final replacement = await _reader.read(file, bytes);
      if (isClosed || generation != _generation) return;
      final duration = await _reader.duration(replacement);
      if (isClosed || generation != _generation) return;
      final updated = SceneAudioClip(
        id: original.id,
        start: original.start,
        clip: AudioClip(
          name: replacement.name,
          data: replacement.data,
          volume: original.clip.volume,
          drawingOnly: original.clip.drawingOnly,
        ),
        sourceDuration: duration,
      );
      final arranged = arrangeSceneAudio([
        for (final c in clips) c.id == id ? updated : c,
      ], sequential);
      emit(
        SceneAudioState(
          clips: arranged,
          sequential: sequential,
          error: validateSceneAudio(arranged),
        ),
      );
    } catch (_) {
      if (!isClosed && generation == _generation) {
        emit(
          SceneAudioState(
            clips: clips,
            sequential: sequential,
            error: validateSceneAudio(clips),
            failed: [file.name],
          ),
        );
      }
    }
  }

  Future<void> _load(
    List<SceneAudioFile> files, {
    bool prepareLegacy = false,
  }) async {
    if (isClosed || state.busy) return;
    final generation = ++_generation;
    final sequential = state.sequential;
    var clips = [...state.clips];
    final failed = <String>[];
    emit(SceneAudioState(clips: clips, sequential: sequential, busy: true));
    bool current() => !isClosed && generation == _generation;
    if (prepareLegacy) {
      for (var i = 0; i < clips.length; i++) {
        final c = clips[i];
        if (c.sourceDuration != 0) continue;
        try {
          final waveform = await waveforms.load(c.clip.data);
          if (!current()) return;
          clips[i] = SceneAudioClip(
            id: c.id,
            clip: c.clip,
            start: c.start,
            sourceDuration: waveform.duration,
          );
        } catch (_) {
          failed.add(c.clip.name);
        }
      }
    }
    var bytes = clips.fold<int>(0, (n, c) => n + c.clip.data.length * 3 ~/ 4);
    for (final file in files) {
      if (!current()) return;
      try {
        if (clips.length >= maxSceneAudioClips ||
            bytes + (file.size ?? 0) > maxSceneAudioBytes) {
          throw StateError('limit');
        }
        final audio = await _reader.read(file, bytes);
        if (!current()) return;
        final duration = await _reader.duration(audio);
        if (!current()) return;
        clips.add(
          SceneAudioClip(
            id: newId(),
            clip: audio,
            start: clips.fold<double>(
              0,
              (end, c) =>
                  end > c.start + c.duration ? end : c.start + c.duration,
            ),
            sourceDuration: duration,
          ),
        );
        bytes += audio.data.length * 3 ~/ 4;
      } catch (_) {
        failed.add(file.name);
      }
    }
    if (!current()) return;
    clips = arrangeSceneAudio(clips, sequential);
    emit(
      SceneAudioState(
        clips: clips,
        sequential: sequential,
        error: validateSceneAudio(clips),
        failed: failed,
      ),
    );
  }

  /// Extending the still hold is explicit; graphic/camera timing is untouched.
  String? apply({required double sceneDuration, required bool extendHold}) {
    if (state.busy) return 'Audio is still loading.';
    if (editor.documentEpoch != epoch ||
        editor.state.revision != revision ||
        editor.state.scene.id != source.id) {
      return 'The scene changed. Reopen audio editing.';
    }
    final error = validateSceneAudio(state.clips);
    if (error != null) return error;
    final end = state.end;
    if (state.exceedsScene(sceneDuration) && !extendHold) {
      return 'Audio exceeds the scene. Extend the scene hold or adjust timing.';
    }
    final hold =
        source.holdDuration +
        (extendHold && end > sceneDuration ? end - sceneDuration : 0);
    if (!sceneDuration.isFinite || sceneDuration < 0 || hold > 3600) {
      return 'Invalid audio timing.';
    }
    final next = source.copyWith(
      audioClips: state.clips,
      clearVoice: source.audioClips.isNotEmpty && state.clips.isEmpty,
      audioSequential: state.sequential,
      holdDuration:
          source.holdDuration +
          (extendHold && end > sceneDuration ? end - sceneDuration : 0),
    );
    final unchanged =
        state.sequential == source.audioSequential &&
        next.holdDuration == source.holdDuration &&
        state.clips.length == source.audioClips.length &&
        state.clips.indexed.every((entry) {
          final c = entry.$2, old = source.audioClips[entry.$1];
          return c.id == old.id &&
              c.start == old.start &&
              (old.sourceDuration == 0 ||
                  c.sourceDuration == old.sourceDuration) &&
              c.clip.name == old.clip.name &&
              c.clip.data == old.clip.data &&
              c.clip.trimStart == old.clip.trimStart &&
              c.clip.trimEnd == old.clip.trimEnd &&
              c.clip.volume == old.clip.volume &&
              c.clip.drawingOnly == old.clip.drawingOnly;
        });
    if (!unchanged) {
      editor.replaceScene(next);
    }
    return null;
  }

  @override
  Future<void> close() {
    _generation++;
    return super.close();
  }
}
