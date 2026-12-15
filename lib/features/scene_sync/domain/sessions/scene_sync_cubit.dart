import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/document/domain/scene_audio_rules.dart';
import '../../../../core/media/audio_file_reader.dart' show SceneAudioFile;
import '../../../../core/media/waveform_cubit.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import '../contracts/scene_linker.dart';
import '../contracts/speech_engine.dart';
import '../sync_document.dart';
import '../sync_input_selection.dart';
import '../use_cases/prepare_sync_narration.dart';
import '../use_cases/prepare_sync_preview.dart';
import 'sync_analysis.dart';
import 'sync_input_session.dart';
import 'scene_sync_state.dart';
import 'sync_scene_artwork.dart';
import 'sync_scene_links.dart';

export 'scene_sync_state.dart';

/// Borrowed document/artwork/waveform dependencies; owns only temporary draft
/// state and cancellation tokens. Composition owns speech, AI and audio resources.
class SceneSyncCubit extends Cubit<SceneSyncState> {
  SceneSyncCubit({
    required this.editor,
    required this.speech,
    required this.linker,
    required this.snapshot,
    required this.waveforms,
  }) : source = editor.state.project,
       sourceScene = editor.state.scene,
       epoch = editor.documentEpoch,
       revision = editor.state.revision,
       super(SceneSyncState.fromScene(editor.state.scene)) {
    _subscription = editor.stream.listen((_) {
      if (!_closing && !current && !isClosed) {
        _generation++;
        _inputs.invalidate();
        unawaited(_cancelProviders());
        emit(
          state.copyWith(
            busy: false,
            invalidate: true,
            selectingScript: false,
            selectingAudio: false,
            error: 'The scene changed. Reopen synchronization to review the current scene.',
          ),
        );
      }
    });
  }
  final EditorCubit editor;
  final SpeechTimingEngine speech;
  final SceneSpeechLinker linker;
  final Future<Uint8List> Function() snapshot;
  final WaveformRepository waveforms;
  final DoodleProject source;
  final Scene sourceScene;
  final int epoch, revision;
  StreamSubscription<EditorState>? _subscription;
  int _generation = 0, _draftRevision = 0;
  late final _inputs = SyncInputSession(
    read: () => state,
    emit: emit,
    current: () => current,
    isOpen: () => !isClosed && !_closing,
    revisionOfDraft: () => _draftRevision,
    onScript: (text) => setInput(script: text),
    onAudio: (file) => _appendAudio(file, inputSession: true),
  );
  bool _closing = false;
  Future<void>? _closeFuture;
  Timer? _editDebounce;
  late final _artwork = SyncSceneArtwork(
    sourceScene,
    source.settings,
    editor.artworks,
  );
  late final _links = SyncSceneLinks(_artwork, linker, snapshot);
  late final _preview = PrepareSyncPreview(source, _artwork);
  List<SyncCue> _prior = const [];
  final Set<String> _invalidFields = {};
  final Map<String, (int, int)> _pendingWordRanges = {};
  void setFieldValidity(String field, bool valid) {
    if (!current) return;
    if (valid) {
      _invalidFields.remove(field);
    } else {
      _invalidFields.add(field);
    }
    emit(state.withInputValidity(_invalidFields.isEmpty));
  }

  bool get current =>
      !_closing &&
      !isClosed &&
      !editor.isClosed &&
      identical(editor.state.project, source) &&
      editor.documentEpoch == epoch &&
      editor.state.revision == revision &&
      editor.state.scene.id == sourceScene.id;
  bool _valid(int token) => current && token == _generation;
  Future<void> initialize() async {
    final token = _generation;
    final ready = await speech.ready();
    if (!_valid(token)) return;
    _prior = existingSyncCues(sourceScene);
    emit(state.copyWith(modelReady: ready, error: state.error));
    // Saved word timing is reusable only after the engine validates the exact
    // clip fingerprints during analyze. Do not trust stale source metadata.
  }

  Future<void> _cancelProviders() async => Future.wait([
    Future<void>.sync(speech.cancel),
    Future<void>.sync(linker.cancel),
  ]);
  void setInput({String? script, String? language}) {
    if (!current) return;
    if ((script == null || script == state.script) &&
        (language == null || language == state.language)) {
      return;
    }
    _generation++;
    _draftRevision++;
    _prior = state.schedule?.cues ?? _prior;
    unawaited(_cancelProviders());
    emit(
      state.copyWith(
        script: script,
        language: language,
        busy: false,
        invalidate: true,
      ),
    );
  }

  Future<String?> importScript(SyncInputSelection selection) =>
      _inputs.importScript(selection);
  Future<void> importAudio(SyncInputSelection selection) =>
      _inputs.importAudio(selection);

  Future<void> editAudio(String id, AudioClip clip) => setClips([
    for (final current in state.clips)
      current.id == id ? current.copyWith(clip: clip) : current,
  ]);

  Future<void> removeAudio(String id) =>
      setClips(state.clips.where((clip) => clip.id != id).toList());

  void setReviewed(bool value) {
    if (!current || (value && !state.canApply)) return;
    emit(state.copyWith(reviewed: value, error: state.error));
  }

  bool _reviewedApplied = false;
  bool applyReviewed() {
    if (_reviewedApplied || !current || !state.canApplyReviewed) return false;
    final applied = apply();
    if (applied) _reviewedApplied = true;
    if (!applied && !isClosed && !_closing) {
      emit(
        state.copyWith(
          error: 'The scene changed. Reopen synchronization to review the current scene.',
        ),
      );
    }
    return applied;
  }

  Future<void> downloadModel() async {
    if (!current || state.interactionsBlocked) return;
    final token = ++_generation;
    emit(
      state.copyWith(
        busy: true,
        stage: SceneSyncState.modelDownloadStage,
        progress: 0,
      ),
    );
    try {
      await speech.prepare((p) {
        if (_valid(token)) emit(state.copyWith(progress: p));
      });
      if (_valid(token)) {
        emit(state.copyWith(modelReady: true, busy: false, stage: ''));
      }
    } on FormatException catch (e) {
      if (_valid(token)) emit(state.copyWith(busy: false, error: e.message));
    } catch (_) {
      if (_valid(token)) {
        emit(
          state.copyWith(
            busy: false,
            error: 'Could not download the speech model.',
          ),
        );
      }
    }
  }

  Future<void> setClips(List<SceneAudioClip> clips) async {
    if (!current) return;
    final token = ++_generation;
    _draftRevision++;
    _prior = state.schedule?.cues ?? _prior;
    await _cancelProviders();
    if (!_valid(token)) return;
    final error = validateSceneAudio(clips);
    emit(
      state.copyWith(clips: clips, busy: false, invalidate: true, error: error),
    );
  }

  Future<void> addAudio(SceneAudioFile file) async {
    if (!current || state.interactionsBlocked) return;
    await _appendAudio(file);
  }

  Future<bool> _appendAudio(
    SceneAudioFile file, {
    bool inputSession = false,
  }) async {
    if (!current || state.busy) return false;
    final token = ++_generation;
    _prior = state.schedule?.cues ?? _prior;
    emit(
      state.copyWith(
        busy: true,
        stage: 'Preparing narration',
        error: state.error,
      ),
    );
    try {
      final narration = PrepareSyncNarration(waveforms, () => _valid(token));
      final clips = await narration.append(file, state.clips);
      if (!_valid(token) || clips == null) return false;
      _draftRevision++;
      emit(
        state.copyWith(
          clips: clips,
          busy: false,
          invalidate: true,
          clearInputError: true,
        ),
      );
      return true;
    } catch (error) {
      if (_valid(token)) {
        emit(state.audioImportFailed(error, fromPicker: inputSession));
      }
    }
    return false;
  }

  void setPolicy({bool? semanticOrder, bool? preserveExisting}) {
    if (!current || state.interactionsBlocked) return;
    emit(
      state.copyWith(
        semanticOrder: semanticOrder,
        preserveExisting: preserveExisting,
      ),
    );
    if (state.transcript != null) resynchronize();
  }

  void select(String id, bool selected) {
    if (!current || state.interactionsBlocked) return;
    emit(
      state.copyWith(
        selected: {...state.selected}
          ..remove(id)
          ..addAll(selected ? [id] : const []),
      ),
    );
  }

  Future<void> analyze() async {
    if (!current || state.interactionsBlocked) return;
    final token = ++_generation;
    _prior = state.schedule?.cues ?? _prior;
    _invalidFields.clear();
    _pendingWordRanges.clear();
    emit(
      state.copyWith(
        busy: true,
        stage: 'Analyzing narration',
        invalidate: true,
        inputValid: true,
      ),
    );
    await SyncAnalysis(
      speech: speech,
      waveforms: waveforms,
      linksSession: _links,
      active: () => _valid(token),
      read: () => state,
      emit: emit,
      preparePreview: () => _resolve(token, _prior),
    ).run();
  }

  Future<void> resynchronize({bool selectedOnly = false}) async {
    if (!current ||
        state.interactionsBlocked ||
        state.transcript == null ||
        state.links.isEmpty) {
      return;
    }
    if (selectedOnly && state.selected.isEmpty) return;
    final token = ++_generation;
    emit(state.copyWith(busy: true, stage: 'Preparing synchronization'));
    await _resolve(
      token,
      state.schedule?.cues ?? _prior,
      resyncIds: selectedOnly ? state.selected : null,
    );
  }

  Future<void> _resolve(
    int token,
    List<SyncCue> previous, {
    Set<String>? resyncIds,
  }) async {
    if (!_valid(token)) return;
    final schedule = _preview.schedule(state, previous, resyncIds: resyncIds);
    await _preparePreview(token, schedule);
  }

  void editCue(SyncCue cue) {
    if (!current) return;
    final edited = state.editingCue(cue);
    if (edited == null) return;
    final token = ++_generation;
    _editDebounce?.cancel();
    emit(edited);
    _editDebounce = Timer(const Duration(milliseconds: 220), () {
      if (!_valid(token)) return;
      emit(state.copyWith(busy: true, stage: 'Preparing synchronization'));
      unawaited(_preparePreview(token, state.schedule!));
    });
  }

  Future<void> editWord(String id, {int? first, int? last}) async {
    if (!current || state.interactionsBlocked) return;
    final link = state.links.where((l) => l.graphicId == id).firstOrNull;
    if (link == null) return;
    final old = _pendingWordRanges[id] ?? (link.firstWord, link.lastWord);
    final range = (first ?? old.$1, last ?? old.$2);
    _pendingWordRanges[id] = range;
    await editLink(id, range.$1, range.$2);
  }

  Future<void> editLink(String id, int first, int last) async {
    if (!current || state.transcript == null || state.interactionsBlocked) {
      return;
    }
    if (first < 0 || last < first || last >= state.transcript!.words.length) {
      setFieldValidity('$id:phrase', false);
      return;
    }
    setFieldValidity('$id:phrase', true);
    emit(state.withManualLink(id, first, last));
    final token = ++_generation;
    emit(state.copyWith(busy: true, stage: 'Preparing synchronization'));
    await _resolve(token, state.schedule?.cues ?? _prior, resyncIds: {id});
  }

  Future<void> _preparePreview(int token, SyncSchedule schedule) async {
    // Only proposed accents need coverage. The source document is immutable for
    // this session, so timing/selection changes reuse valid masks.
    if (_artwork.coverage == null && schedule.cues.any((c) => c.isEmphasis)) {
      await _artwork.prepareCoverage(() => _valid(token));
      if (!_valid(token)) return;
    }
    final preparation = _preview.geometry(state, schedule);
    final resolved = preparation.schedule;
    _draftRevision++;
    if (!resolved.valid) {
      emit(state.prepared(resolved, inputValid: _invalidFields.isEmpty));
      return;
    }
    try {
      final draftRevision = _draftRevision;
      bool active() => _valid(token) && draftRevision == _draftRevision;
      final (:scene, :preview) = _preview.compile(
        draft: state,
        preparation: preparation,
        semanticIdentity: _links.semanticIdentity,
        active: active,
      );
      await preview;
      if (!active()) return;
      emit(
        state.prepared(
          resolved,
          inputValid: _invalidFields.isEmpty,
          scene: scene,
          preview: preview,
        ),
      );
    } on FormatException catch (e) {
      if (_valid(token)) {
        emit(state.copyWith(busy: false, schedule: resolved, error: e.message));
      }
    } catch (_) {
      if (_valid(token)) {
        emit(
          state.copyWith(
            busy: false,
            schedule: resolved,
            error: 'Could not preview this scene. Try revising its drawings.',
          ),
        );
      }
    }
  }

  bool apply() {
    if (!current || !state.canApply || _invalidFields.isNotEmpty) return false;
    final scene = state.scene!;
    return editor.applySceneSynchronization(
      source: source,
      epoch: epoch,
      revision: revision,
      scene: scene,
    );
  }

  Future<void> cancel() async {
    _editDebounce?.cancel();
    _generation++;
    _draftRevision++;
    _inputs.invalidate();
    await _cancelProviders();
    if (!isClosed && !_closing) {
      emit(
        state.copyWith(
          busy: false,
          selectingAudio: false,
          selectingScript: false,
          stage: '',
        ),
      );
    }
  }

  @override
  Future<void> close() {
    final pending = _closeFuture;
    if (pending != null) return pending;
    _closing = true;
    _inputs.invalidate();
    _artwork.clear();
    _editDebounce?.cancel();
    _generation++;
    _draftRevision++;
    final closed = super.close();
    return _closeFuture = _releaseProviders(closed);
  }

  Future<void> _releaseProviders(Future<void> closed) async {
    try {
      await _subscription?.cancel();
    } finally {
      try {
        await _cancelProviders();
      } finally {
        await closed;
      }
    }
  }
}
