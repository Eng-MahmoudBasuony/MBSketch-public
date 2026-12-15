import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/media/waveform_cubit.dart';
import '../../domain/audio_leveling.dart';
import '../../domain/contracts/loudness_engine.dart';
import '../../domain/narration_leveling_document.dart';

enum AudioLevelingStep {
  preparing,
  error,
  selectRecordings,
  invalidTarget,
  measure,
  review,
  ready,
}

class AudioLevelingState {
  AudioLevelingState({
    required Set<AudioLevelKey> selected,
    this.target = defaultNarrationLufs,
    this.reference,
    this.busy = false,
    this.inputValid = true,
    this.progress = 0,
    this.error,
    this.reviewed = false,
    List<PreparedAudioLevel> results = const [],
  }) : selected = Set.unmodifiable(selected),
       results = List.unmodifiable(results),
       resultsByKey = Map.unmodifiable({
         for (final result in results) result.entry.key: result,
       }),
       changedCount = results.where((result) => result.changed).length,
       canApply =
           !busy &&
           inputValid &&
           error == null &&
           selected.isNotEmpty &&
           results.length == selected.length &&
           results.every((r) => selected.contains(r.entry.key) && r.atTarget);
  final Set<AudioLevelKey> selected;
  final double target, progress;
  final AudioLevelKey? reference;
  final bool busy, inputValid, reviewed, canApply;
  final String? error;
  final List<PreparedAudioLevel> results;
  final Map<AudioLevelKey, PreparedAudioLevel> resultsByKey;
  final int changedCount;
  int get unchangedCount => results.length - changedCount;
  bool get readyToApply => canApply && reviewed;
  AudioLevelingStep get step {
    if (busy) return AudioLevelingStep.preparing;
    if (error != null) return AudioLevelingStep.error;
    if (selected.isEmpty) return AudioLevelingStep.selectRecordings;
    if (!inputValid) return AudioLevelingStep.invalidTarget;
    if (!canApply) return AudioLevelingStep.measure;
    return reviewed ? AudioLevelingStep.ready : AudioLevelingStep.review;
  }
}

/// Borrows document, waveform repository and native engine. Owns the isolated
/// draft, cancellation generation, evidence and bounded prepared-result reuse.
class AudioLevelingDraftCubit extends Cubit<AudioLevelingState> {
  AudioLevelingDraftCubit(this.document, this.waveforms, this.engine)
    : entries = document.entries,
      super(
        AudioLevelingState(
          selected: document.entries.map((e) => e.key).toSet(),
        ),
      ) {
    groups = groupNarrationEntries(entries);
    _document = document.changes.listen((_) {
      if (!_sourceCurrent() && !isClosed) {
        _invalidate(error: 'The project changed. Reopen loudness leveling.');
      }
    });
  }
  final NarrationLevelingDocument document;
  final WaveformRepository waveforms;
  final LoudnessEngine engine;
  final List<NarrationEntry> entries;
  late final List<NarrationGroup> groups;
  bool? get allSelected => state.selected.isEmpty
      ? false
      : state.selected.length == entries.length
      ? true
      : null;
  final _prepared = <AudioLevelKey, PreparedAudioLevel>{};
  StreamSubscription? _document;
  Future<void>? _work;
  int _generation = 0;
  bool get stale => !_sourceCurrent();
  bool _sourceCurrent() => document.isCurrent;
  bool _current(int token) =>
      !isClosed && token == _generation && _sourceCurrent();
  void _invalidate({
    Set<AudioLevelKey>? selected,
    double? target,
    AudioLevelKey? reference,
    bool setReference = false,
    bool? inputValid,
    String? error,
  }) {
    _generation++;
    unawaited(engine.cancel());
    emit(
      AudioLevelingState(
        selected: selected ?? state.selected,
        target: target ?? state.target,
        reference: setReference ? reference : state.reference,
        inputValid: inputValid ?? state.inputValid,
        error:
            error ??
            (stale ? 'The project changed. Reopen loudness leveling.' : null),
      ),
    );
  }

  void select(AudioLevelKey key, bool selected) {
    if (!entries.any((e) => e.key == key)) return;
    final keys = {...state.selected};
    selected ? keys.add(key) : keys.remove(key);
    _invalidate(selected: keys);
  }

  void selectAll(bool selected) =>
      _invalidate(selected: selected ? entries.map((e) => e.key).toSet() : {});
  void target(double target) {
    if (!validNarrationTarget(target)) {
      validity(false);
      return;
    }
    _prepared.clear();
    _invalidate(
      target: target,
      reference: null,
      setReference: true,
      inputValid: true,
    );
  }

  void validity(bool valid) {
    if (valid == state.inputValid) return;
    _invalidate(inputValid: valid);
  }

  void reference(AudioLevelKey? key) {
    if (key != null && !entries.any((e) => e.key == key)) return;
    _prepared.clear();
    _invalidate(reference: key, setReference: true, inputValid: true);
  }

  void review(bool reviewed) {
    if (isClosed || !state.canApply || reviewed == state.reviewed) return;
    emit(
      AudioLevelingState(
        selected: state.selected,
        target: state.target,
        reference: state.reference,
        inputValid: state.inputValid,
        error: state.error,
        results: state.results,
        reviewed: reviewed,
      ),
    );
  }

  bool applyReviewed() => state.readyToApply && apply();

  Future<void> cancel() async => _invalidate();
  Future<NarrationEntry> _resolved(NarrationEntry entry) async {
    if (entry.audio.sourceDuration > 0) return entry;
    final duration = (await waveforms.load(entry.audio.clip.data)).duration;
    if (!duration.isFinite || duration <= 0) {
      throw const FormatException('Unable to process recording.');
    }
    return NarrationEntry(
      entry.sceneId,
      entry.sceneName,
      SceneAudioClip(
        id: entry.audio.id,
        clip: entry.audio.clip,
        start: entry.audio.start,
        sourceDuration: duration,
      ),
    );
  }

  Future<void> analyze() {
    if (state.busy ||
        !state.inputValid ||
        state.selected.isEmpty ||
        !_sourceCurrent()) {
      return Future.value();
    }
    final prior = _work;
    final token = ++_generation;
    final selected = state.selected;
    final reference = state.reference;
    final target = state.target;
    emit(
      AudioLevelingState(
        selected: selected,
        reference: reference,
        target: target,
        busy: true,
      ),
    );
    return _work = _analyze(token, prior, selected, reference, target);
  }

  Future<void> _analyze(
    int token,
    Future<void>? prior,
    Set<AudioLevelKey> selected,
    AudioLevelKey? reference,
    double target,
  ) async {
    try {
      await engine.cancel();
      await prior;
      if (!_current(token)) return;
      if (entries.map((e) => e.key).toSet().length != entries.length) {
        throw const FormatException('Invalid loudness draft.');
      }
      if (reference != null) {
        final entry = await _resolved(
          entries.firstWhere((e) => e.key == reference),
        );
        final measurement = await engine.measure(entry.audio);
        if (!_current(token)) return;
        if (!measurement.audible ||
            !validNarrationTarget(measurement.integrated!)) {
          throw const FormatException(
            'Choose an audible reference between -30 and -10 LUFS.',
          );
        }
        target = measurement.integrated!;
      }
      final results = <PreparedAudioLevel>[];
      var bytes = 0;
      for (final entry in entries.where((e) => selected.contains(e.key))) {
        if (!_current(token)) return;
        var result = _prepared[entry.key];
        if (result == null || result.target != target) {
          final resolved = await _resolved(entry);
          final measured = await engine.measure(resolved.audio);
          if (!_current(token)) return;
          final output = !measured.audible || measured.matches(target)
              ? resolved.audio.clip
              : await engine.render(resolved.audio, target, measured);
          if (!_current(token)) return;
          final verified = identical(output, resolved.audio.clip)
              ? measured
              : await engine.measure(resolved.audio.copyWith(clip: output));
          if (!_current(token)) return;
          result = PreparedAudioLevel(
            resolved,
            output,
            measured,
            verified,
            target,
          );
          _prepared.remove(entry.key);
          _prepared[entry.key] = result;
          while (_prepared.values.fold<int>(
                0,
                (n, r) => n + (r.changed ? r.output.data.length * 3 ~/ 4 : 0),
              ) >
              maximumPreparedAudioBytes) {
            _prepared.remove(_prepared.keys.first);
          }
        }
        if (result.changed) bytes += result.output.data.length * 3 ~/ 4;
        if (bytes > maximumPreparedAudioBytes) {
          throw const FormatException(
            'Selected audio exceeds the lossless leveling limit.',
          );
        }
        results.add(result);
        emit(
          AudioLevelingState(
            selected: selected,
            reference: reference,
            target: target,
            busy: true,
            progress: results.length / selected.length,
          ),
        );
      }
      if (!_current(token)) return;
      emit(
        AudioLevelingState(
          selected: selected,
          reference: reference,
          target: target,
          results: results,
          error: results.every((r) => r.atTarget) ? null : 'Some recordings could not reach the target safely. Review or deselect them.',
        ),
      );
    } catch (error) {
      if (_current(token)) {
        emit(
          AudioLevelingState(
            selected: selected,
            reference: reference,
            target: target,
            error: error is FormatException
                ? error.message.toString()
                : 'Unable to process recording.',
          ),
        );
      }
    }
  }

  int? _appliedGeneration;
  bool apply() {
    if (isClosed ||
        _appliedGeneration == _generation ||
        !state.canApply ||
        !_sourceCurrent()) {
      return false;
    }
    try {
      final generation = _generation;
      final applied = document.apply(state.results);
      if (applied) _appliedGeneration = generation;
      return applied;
    } on FormatException catch (error) {
      // A document-specific validation failure must remain reviewable. It cannot
      // close the dialog or turn a rejected payload into a successful apply.
      emit(
        AudioLevelingState(
          selected: state.selected,
          target: state.target,
          reference: state.reference,
          inputValid: state.inputValid,
          results: state.results,
          error: error.message.toString(),
        ),
      );
      return false;
    }
  }

  @override
  Future<void> close() async {
    _generation++;
    await _document?.cancel();
    await engine.cancel();
    await _work;
    _prepared.clear();
    return super.close();
  }
}
