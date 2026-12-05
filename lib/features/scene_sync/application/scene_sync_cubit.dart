import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../editor/application/editor_cubit.dart';
import '../../../core/document/domain/scene_audio_rules.dart';
import '../../../core/media/application/audio_file_reader.dart'
    show SceneAudioFile;
import '../../../core/media/application/waveform_cubit.dart';
import '../../../core/document/domain/project.dart';
import '../../../core/rendering/timeline.dart';
import '../domain/sync_composition.dart';
import '../domain/sync_document.dart';
import 'sync_draft_preparation.dart';
import '../domain/sync_input_selection.dart';
import 'use_cases/read_sync_script.dart';
import '../domain/sync_scheduler.dart';
import 'scene_sync_state.dart';
export 'scene_sync_state.dart';
import '../data/scene_linker.dart';
import '../data/speech_engine.dart';
import '../data/semantic_fingerprint.dart';
import '../data/sync_clearance_builder.dart';
import '../domain/sync_clearance.dart';
import '../domain/sync_link_refinement.dart';
import '../domain/sync_emphasis_options.dart';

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
       super(
         SceneSyncState(
           clips: editor.state.scene.audioClips,
           script: _savedScript(editor.state.scene),
           language: _savedLanguage(editor.state.scene),
           semanticOrder: true,
         ),
       ) {
    _subscription = editor.stream.listen((_) {
      if (!_closing && !current && !isClosed) {
        _generation++;
        _scriptSelection++;
        _audioSelection++;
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
  int _scriptSelection = 0, _audioSelection = 0;
  bool _closing = false;
  Future<void>? _closeFuture;
  Timer? _editDebounce;
  Future<Uint8List>? _image;
  final Map<String, double> _costs = {};
  SyncInkClearance? _inkClearance;
  List<SyncCue> _prior = const [];
  String? _linkedFingerprint, _linkedScript;
  List<ElementSpeechLink> _cachedLinks = const [];
  String? _semanticIdentity;
  final Set<String> _invalidFields = {};
  final Map<String, (int, int)> _pendingWordRanges = {};
  void setFieldValidity(String field, bool valid) {
    if (!current) return;
    if (valid) {
      _invalidFields.remove(field);
    } else {
      _invalidFields.add(field);
    }
    if (!isClosed) {
      emit(
        state.copyWith(
          inputValid: _invalidFields.isEmpty,
          error: _invalidFields.isEmpty
              ? null
              : 'Invalid synchronization input.',
        ),
      );
    }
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
  static String _savedScript(Scene s) {
    final raw = s.sourceJson[sceneSyncKey];
    return raw is Map && raw['script'] is String ? raw['script'] as String : '';
  }

  static String _savedLanguage(Scene s) {
    final raw = s.sourceJson[sceneSyncKey];
    final language = raw is Map ? raw['language'] : null;
    return const ['auto', 'ar', 'en'].contains(language)
        ? language as String
        : 'auto';
  }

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

  Future<String?> importScript(SyncInputSelection selection) async {
    if (!current || state.interactionsBlocked) return null;
    final token = ++_scriptSelection;
    final revision = _draftRevision;
    emit(state.copyWith(selectingScript: true, error: state.error));
    bool accepted() =>
        current && token == _scriptSelection && revision == _draftRevision;
    try {
      final file = await selection.selectScript();
      if (!accepted() || file == null) return null;
      final text = await const ReadSyncScript()(file, isCurrent: accepted);
      if (!accepted() || text == null) return null;
      setInput(script: text);
      emit(state.copyWith(clearInputError: true, error: state.error));
      return text;
    } catch (_) {
      if (accepted()) {
        emit(
          state.copyWith(
            inputError: 'Could not read the script.',
            error: state.error,
          ),
        );
      }
      return null;
    } finally {
      if (!isClosed && !_closing && token == _scriptSelection) {
        emit(state.copyWith(selectingScript: false, error: state.error));
      }
    }
  }

  Future<void> importAudio(SyncInputSelection selection) async {
    if (!current || state.interactionsBlocked) return;
    final token = ++_audioSelection;
    emit(state.copyWith(selectingAudio: true, error: state.error));
    var draftRevision = _draftRevision;
    bool accepted() =>
        current && token == _audioSelection && draftRevision == _draftRevision;
    try {
      final files = await selection.selectAudio();
      for (final file in files) {
        if (!accepted()) return;
        final size = await file.length();
        if (!accepted()) return;
        final appended = await _appendAudio(
          SceneAudioFile(file.name, file.read, size: size),
          inputSession: true,
        );
        if (appended) draftRevision++;
      }
    } catch (_) {
      if (accepted()) {
        emit(
          state.copyWith(
            inputError: 'Unable to import audio.',
            error: state.error,
          ),
        );
      }
    } finally {
      if (!isClosed && !_closing && token == _audioSelection) {
        emit(state.copyWith(selectingAudio: false, error: state.error));
      }
    }
  }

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
        stage: 'Downloading the local speech model',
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
    _generation++;
    _draftRevision++;
    _prior = state.schedule?.cues ?? _prior;
    await _cancelProviders();
    if (!current) return;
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
      final bytes = state.clips.fold<int>(
        0,
        (n, c) => n + c.clip.data.length * 3 ~/ 4,
      );
      if (bytes + (file.size ?? 0) > maxSceneAudioBytes) {
        throw const FormatException('Audio is too large.');
      }
      final data = await file.read();
      if (!_valid(token)) return false;
      if (bytes + data.length > maxSceneAudioBytes) {
        throw const FormatException('Audio is too large.');
      }
      final encoded = await compute(base64Encode, data);
      if (!_valid(token)) return false;
      final duration = (await waveforms.load(encoded)).duration;
      if (!_valid(token)) return false;
      final end = state.clips.fold<double>(
        0,
        (v, c) => math.max(v, c.start + c.duration),
      );
      final clip = SceneAudioClip(
        id: newId(),
        clip: AudioClip(name: file.name, data: encoded),
        start: end,
        sourceDuration: duration,
      );
      final clips = [...state.clips, clip];
      final error = validateSceneAudio(clips);
      if (error != null) throw FormatException(error);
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
    } on FormatException catch (e) {
      if (_valid(token)) {
        emit(
          inputSession
              ? state.copyWith(
                  busy: false,
                  inputError: e.message,
                  error: state.error,
                )
              : state.copyWith(busy: false, error: e.message),
        );
      }
    } catch (_) {
      if (_valid(token)) {
        emit(
          inputSession
              ? state.copyWith(
                  busy: false,
                  inputError: 'Unable to import audio.',
                  error: state.error,
                )
              : state.copyWith(busy: false, error: 'Unable to import audio.'),
        );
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
    try {
      if (state.clips.isEmpty) {
        throw const FormatException('Choose a narration recording.');
      }
      if (sourceScene.graphics.where((g) => g.visible).length >
          maxSyncElements) {
        throw const FormatException('Invalid scene synchronization plan.');
      }
      // Decode legacy durations using the existing shared waveform repository.
      final clips = <SceneAudioClip>[];
      for (final c in state.clips) {
        final duration = c.sourceDuration > 0
            ? c.sourceDuration
            : (await waveforms.load(c.clip.data)).duration;
        if (!_valid(token)) return;
        clips.add(
          SceneAudioClip(
            id: c.id,
            clip: c.clip,
            start: c.start,
            sourceDuration: duration,
          ),
        );
      }
      final audioError = validateSceneAudio(clips);
      if (audioError != null) throw FormatException(audioError);
      emit(state.copyWith(clips: clips));
      final transcripts = <SpeechTranscript>[];
      for (final clip in clips) {
        transcripts.add(
          await speech.analyze(
            clip,
            language: state.language,
            vocabulary: speechVocabulary(sourceScene, state.script),
          ),
        );
        if (!_valid(token)) return;
      }
      final words = transcripts.expand((t) => t.words).toList()
        ..sort((a, b) => a.start.compareTo(b.start));
      final transcript = SpeechTranscript(
        words: words,
        engine: speech.identity,
        fingerprint: transcripts.map((t) => t.fingerprint).join(':'),
      );
      emit(
        state.copyWith(
          stage: 'Understanding the scene',
          transcript: transcript,
        ),
      );
      final originals =
          sourceScene.graphics
              .where(
                (g) =>
                    g.sourceJson[graphicSyncKey] is! Map ||
                    (g.sourceJson[graphicSyncKey] as Map)['generated'] != true,
              )
              .toList()
            ..sort((a, b) => a.id.compareTo(b.id));
      final identity = await compute(semanticFingerprint, {
        'directionRevision': sceneDirectionRevision,
        'audio': transcript.fingerprint,
        'script': state.script,
        'settings': source.settings.toJson(),
        'graphics': [
          for (final g in originals)
            g.toJson()
              ..remove('Delay')
              ..remove('Duration')
              ..remove(graphicSyncKey),
        ],
      });
      if (!_valid(token)) return;
      _semanticIdentity = identity;
      final saved = sourceScene.sourceJson[sceneSyncKey];
      if (_cachedLinks.isEmpty &&
          saved is Map &&
          saved['semanticIdentity'] == identity) {
        try {
          _cachedLinks = parseSceneLinks(
            {'links': saved['links']},
            originals.where((g) => g.visible).map((g) => g.id).toSet(),
            transcript.words.length,
          );
          _linkedFingerprint = transcript.fingerprint;
          _linkedScript = state.script;
        } on FormatException {
          // Old or invalid metadata falls back to a fresh semantic analysis.
        }
      }
      final reuseLinks =
          _linkedFingerprint == transcript.fingerprint &&
          _linkedScript == state.script;
      if (!reuseLinks && _inkClearance == null) {
        final coverage = await buildSyncInkClearance(
          sourceScene,
          editor.artworks,
          source.settings,
          () => _valid(token),
        );
        if (!_valid(token)) return;
        _inkClearance = coverage;
      }
      final links = reuseLinks
          ? _cachedLinks
          : await linker.link(
              scene: sourceScene,
              transcript: transcript,
              script: state.script,
              image: await (_image ??= snapshot()),
              protectedRegionTargets: {
                for (final g in sourceScene.graphics)
                  if (g.visible &&
                      !g.locked &&
                      _inkClearance?.masks[g.id] != null)
                    g.id,
              },
              safeEmphasis: safeSyncEmphasisOptions(
                sourceScene,
                source.settings,
                _inkClearance,
              ),
            );
      if (!_valid(token)) return;
      _linkedFingerprint = transcript.fingerprint;
      _linkedScript = state.script;
      _cachedLinks = links;
      emit(state.copyWith(links: links, stage: 'Preparing synchronization'));
      await _prepareCosts(token);
      if (!_valid(token)) return;
      await _resolve(token, _prior);
      if (_valid(token) && !reuseLinks && linker.supportsEmphasisReview) {
        await _reviewEmphases(token);
      }
    } on FormatException catch (e) {
      if (_valid(token)) {
        emit(state.copyWith(busy: false, error: e.message, stage: ''));
      }
    } catch (_) {
      if (_valid(token)) {
        emit(
          state.copyWith(
            busy: false,
            error: 'Could not synchronize the scene.',
            stage: '',
          ),
        );
      }
    }
  }

  Future<void> _reviewEmphases(int token) async {
    final schedule = state.schedule;
    if (schedule == null || !schedule.valid) return;
    final rejected = schedule.issues
        .where(
          (issue) =>
              issue.message ==
              'Optional emphasis omitted because it overlaps artwork.',
        )
        .map((issue) => issue.cueId)
        .whereType<String>()
        .toSet();
    final feedback = <SyncCue>[];
    for (final cue in schedule.cues.where((c) => rejected.contains(c.id))) {
      if (cue.pinStart || cue.pinDuration || cue.pinEmphasis) continue;
      final target = sourceScene.graphics
          .where((g) => g.id == cue.graphicId)
          .firstOrNull;
      if (target == null || target.locked) continue;
      final link = state.links.firstWhere((l) => l.graphicId == cue.graphicId);
      final rootId = 'sync-emphasis:${cue.graphicId}';
      if (cue.id != rootId && !cue.id.startsWith('$rootId:')) continue;
      final extraIndex = cue.id == rootId
          ? null
          : int.tryParse(cue.id.substring(rootId.length + 1));
      if (cue.id != rootId &&
          (extraIndex == null ||
              extraIndex < 1 ||
              extraIndex > link.additionalEmphases.length)) {
        continue;
      }
      final kind = extraIndex == null
          ? link.emphasis
          : link.additionalEmphases[extraIndex - 1].kind;
      feedback.add(cue.copyWith(emphasis: kind));
    }
    if (feedback.isEmpty) return;
    final baseline = state.links;
    emit(state.copyWith(busy: true, stage: 'Understanding the scene'));
    try {
      final reviewed = await linker.link(
        scene: sourceScene,
        transcript: state.transcript!,
        script: state.script,
        image: await (_image ??= snapshot()),
        safeEmphasis: safeSyncEmphasisOptions(
          sourceScene,
          source.settings,
          _inkClearance,
        ),
        protectedRegionTargets: {
          for (final g in sourceScene.graphics)
            if (g.visible && !g.locked && _inkClearance?.masks[g.id] != null)
              g.id,
        },
        rejectedEmphases: feedback,
        baselineLinks: baseline,
      );
      if (!_valid(token)) return;
      final links = refinePenLinks(baseline, reviewed, rejected);
      _cachedLinks = links;
      emit(state.copyWith(links: links, stage: 'Preparing synchronization'));
      await _resolve(token, _prior);
    } catch (_) {
      if (!_valid(token)) return;
      // Optional refinement never discards a prepared valid scene or retries.
      emit(
        state.copyWith(
          busy: false,
          stage: '',
          schedule: SyncSchedule(schedule.cues, [
            ...schedule.issues,
            const SyncIssue(
              'Pen refinement was unavailable; review the proposed accents.',
              blocking: false,
            ),
          ]),
        ),
      );
    }
  }

  Future<void> _prepareCosts(int token) async {
    if (_costs.isNotEmpty) return;
    for (final g in sourceScene.graphics.where((g) => g.visible)) {
      final artwork = await editor.artworks.load(g);
      if (!_valid(token)) return;
      final scale = math.min(
        g.width / artwork.size.width,
        g.height / artwork.size.height,
      );
      // Path distance and pen lifts both contribute; screen area alone does not.
      _costs[g.id] =
          math.sqrt(math.max(0, artwork.length * scale)) / 9 +
          math.sqrt(artwork.metrics.length) / 8;
    }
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
    final transcript = state.transcript!;
    // Scheduling is bounded pure arithmetic. SVG compilation stays in the
    // existing artwork pipeline and is reused by preview and export.
    final schedule = const WhiteboardSyncPolicy().schedule(
      scene: sourceScene,
      transcript: transcript,
      links: state.links,
      drawingCosts: _costs,
      previous: previous,
      resyncIds: resyncIds,
      semanticOrder: state.semanticOrder,
      preserveExisting: state.preserveExisting,
      minEntranceSeconds: source.settings.entrance == Entrance.handDrawn
          ? 0
          : .1,
    );
    await _preparePreview(token, schedule);
  }

  void editCue(SyncCue cue) {
    if (!current || state.interactionsBlocked || state.schedule == null) return;
    if (!cue.start.isFinite ||
        !cue.duration.isFinite ||
        cue.start < 0 ||
        cue.duration < 0 ||
        cue.duration > 3600) {
      return;
    }
    final token = ++_generation;
    _editDebounce?.cancel();
    final cues = [
      for (final c in state.schedule!.cues) c.id == cue.id ? cue : c,
    ];
    emit(
      state.copyWith(
        schedule: SyncSchedule(cues, const []),
        clearPreview: true,
      ),
    );
    _editDebounce = Timer(const Duration(milliseconds: 220), () {
      if (!_valid(token)) return;
      emit(state.copyWith(busy: true, stage: 'Preparing synchronization'));
      unawaited(_preparePreview(token, state.schedule!));
    });
  }

  Future<void> editWord(String id, {int? first, int? last}) async {
    if (!current || state.interactionsBlocked) return;
    final link = state.links.where((l) => l.graphicId == id).firstOrNull;
    if (link == null || state.busy) return;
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
    emit(
      state.copyWith(
        links: [
          for (final l in state.links)
            l.graphicId != id
                ? l
                : ElementSpeechLink(
                    graphicId: id,
                    firstWord: first,
                    lastWord: last,
                    confidence: 1,
                    reason: l.reason,
                    dependencies: l.dependencies,
                    emphasis: l.emphasis,
                    emphasisWord: l.emphasisWord,
                    additionalEmphases: l.additionalEmphases,
                    region: l.region,
                  ),
        ],
      ),
    );
    final token = ++_generation;
    emit(state.copyWith(busy: true, stage: 'Preparing synchronization'));
    await _resolve(token, state.schedule?.cues ?? _prior, resyncIds: {id});
  }

  Future<void> _preparePreview(int token, SyncSchedule schedule) async {
    // Only proposed accents need coverage. The source document is immutable for
    // this session, so timing/selection changes reuse valid masks.
    if (_inkClearance == null && schedule.cues.any((c) => c.isEmphasis)) {
      final coverage = await buildSyncInkClearance(
        sourceScene,
        editor.artworks,
        source.settings,
        () => _valid(token),
      );
      if (!_valid(token)) return;
      _inkClearance = coverage;
    }
    final preparation = prepareSyncGeometry(
      sourceScene,
      source.settings,
      state.links,
      schedule,
      inkClearance: _inkClearance,
    );
    final resolved = preparation.schedule;
    _draftRevision++;
    if (!resolved.valid) {
      emit(
        SceneSyncState(
          script: state.script,
          language: state.language,
          clips: state.clips,
          transcript: state.transcript,
          links: state.links,
          schedule: resolved,
          inputValid: _invalidFields.isEmpty,
          semanticOrder: state.semanticOrder,
          preserveExisting: state.preserveExisting,
          modelReady: state.modelReady,
          selected: state.selected,
        ),
      );
      return;
    }
    try {
      final scene = composeSyncedScene(
        source: sourceScene,
        schedule: SyncSchedule(resolved.cues, const []),
        transcript: state.transcript!,
        script: state.script,
        semanticIdentity: _semanticIdentity,
        language: state.language,
        emphasisGraphics: preparation.graphics,
        links: state.links,
        audioClips: state.clips,
        minEntranceSeconds: source.settings.entrance == Entrance.handDrawn
            ? 0
            : .1,
      );
      final draftRevision = _draftRevision;
      final future = ProjectPlan.build(
        source.copyWith(scenes: [scene]),
        editor.artworks,
        isCurrent: () => _valid(token) && draftRevision == _draftRevision,
      );
      // Finish preparing before allowing playback. No scheduling in build/frame.
      await future;
      if (!_valid(token)) return;
      emit(
        SceneSyncState(
          script: state.script,
          language: state.language,
          clips: state.clips,
          transcript: state.transcript,
          links: state.links,
          schedule: resolved,
          scene: scene,
          preview: future,
          inputValid: _invalidFields.isEmpty,
          error: _invalidFields.isEmpty
              ? null
              : 'Invalid synchronization input.',
          semanticOrder: state.semanticOrder,
          preserveExisting: state.preserveExisting,
          modelReady: state.modelReady,
          selected: state.selected,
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
    _scriptSelection++;
    _audioSelection++;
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
    _scriptSelection++;
    _audioSelection++;
    _inkClearance = null;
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
