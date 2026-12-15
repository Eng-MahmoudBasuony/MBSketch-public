import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/timeline.dart';
import '../sync_document.dart';

class SceneSyncState {
  SceneSyncState({
    this.script = '',
    this.language = 'auto',
    List<SceneAudioClip> clips = const [],
    this.transcript,
    List<ElementSpeechLink> links = const [],
    this.schedule,
    this.scene,
    this.preview,
    this.busy = false,
    this.stage = '',
    this.error,
    this.inputValid = true,
    this.inputError,
    this.selectingScript = false,
    this.selectingAudio = false,
    this.reviewed = false,
    this.semanticOrder = false,
    this.preserveExisting = false,
    this.modelReady = false,
    this.progress = 0,
    Set<String> selected = const {},
  }) : clips = List.unmodifiable(clips),
       links = List.unmodifiable(links),
       selected = Set.unmodifiable(selected);
  factory SceneSyncState.fromScene(Scene scene) {
    final raw = scene.sourceJson[sceneSyncKey];
    final script = raw is Map ? raw['script'] : null;
    final language = raw is Map ? raw['language'] : null;
    return SceneSyncState(
      clips: scene.audioClips,
      script: script is String ? script : '',
      language: const ['auto', 'ar', 'en'].contains(language)
          ? language as String
          : 'auto',
      semanticOrder: true,
    );
  }

  final String script, language, stage;
  final List<SceneAudioClip> clips;
  final SpeechTranscript? transcript;
  final List<ElementSpeechLink> links;
  final SyncSchedule? schedule;
  final Scene? scene;
  final Future<ProjectPlan>? preview;
  final bool busy, semanticOrder, preserveExisting, modelReady;
  final String? error;
  final bool inputValid, selectingScript, selectingAudio, reviewed;
  final String? inputError;
  static const invalidInput = 'Invalid synchronization input.';
  static const modelDownloadStage = 'Downloading the local speech model';
  bool get downloadingModel => busy && stage == modelDownloadStage;
  int get emphasisCount =>
      schedule?.cues
          .where((cue) => cue.isEmphasis && cue.emphasis != SyncEmphasis.none)
          .length ??
      0;
  bool get inputPending => selectingScript || selectingAudio;
  bool get interactionsBlocked => busy || inputPending;
  bool get canApplyReviewed => reviewed && canApply;
  String? get displayError => !inputValid ? invalidInput : error ?? inputError;
  final double progress;
  final Set<String> selected;
  bool get canApply =>
      !interactionsBlocked &&
      inputValid &&
      error == null &&
      scene != null &&
      schedule?.valid == true &&
      preview != null;

  SceneSyncState withInputValidity(bool valid) =>
      copyWith(inputValid: valid, error: valid ? null : invalidInput);

  /// Picker failures leave a prior analysis error visible.
  SceneSyncState audioImportFailed(Object failure, {required bool fromPicker}) {
    final message = failure is FormatException
        ? failure.message
        : 'Unable to import audio.';
    return fromPicker
        ? copyWith(busy: false, inputError: message, error: error)
        : copyWith(busy: false, error: message);
  }

  SceneSyncState? editingCue(SyncCue cue) {
    final current = schedule;
    if (interactionsBlocked || current == null) return null;
    if (!cue.start.isFinite ||
        !cue.duration.isFinite ||
        cue.start < 0 ||
        cue.duration < 0 ||
        cue.duration > 3600) {
      return null;
    }
    final cues = [
      for (final item in current.cues) item.id == cue.id ? cue : item,
    ];
    return copyWith(schedule: SyncSchedule(cues, const []), clearPreview: true);
  }

  /// A resolved schedule starts a fresh review without busy or selection flags.
  SceneSyncState prepared(
    SyncSchedule schedule, {
    required bool inputValid,
    Scene? scene,
    Future<ProjectPlan>? preview,
  }) => SceneSyncState(
    script: script,
    language: language,
    clips: clips,
    transcript: transcript,
    links: links,
    schedule: schedule,
    scene: scene,
    preview: preview,
    inputValid: inputValid,
    error: scene != null && !inputValid ? invalidInput : null,
    semanticOrder: semanticOrder,
    preserveExisting: preserveExisting,
    modelReady: modelReady,
    selected: selected,
  );

  /// A manual edit is authoritative for this range only. Retain explanation,
  /// geometry, dependencies and all optional pen accents.
  SceneSyncState withManualLink(String id, int first, int last) => copyWith(
    links: [
      for (final l in links)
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
  );

  SceneSyncState copyWith({
    String? script,
    String? language,
    List<SceneAudioClip>? clips,
    SpeechTranscript? transcript,
    List<ElementSpeechLink>? links,
    SyncSchedule? schedule,
    Scene? scene,
    Future<ProjectPlan>? preview,
    bool? busy,
    String? stage,
    String? error,
    bool? inputValid,
    String? inputError,
    bool clearInputError = false,
    bool? selectingScript,
    bool? selectingAudio,
    bool? reviewed,
    bool? semanticOrder,
    bool? preserveExisting,
    bool? modelReady,
    double? progress,
    Set<String>? selected,
    bool invalidate = false,
    bool clearPreview = false,
  }) => SceneSyncState(
    script: script ?? this.script,
    language: language ?? this.language,
    clips: clips ?? this.clips,
    transcript: invalidate ? null : transcript ?? this.transcript,
    links: invalidate ? const [] : links ?? this.links,
    schedule: invalidate ? null : schedule ?? this.schedule,
    scene: invalidate || clearPreview ? null : scene ?? this.scene,
    preview: invalidate || clearPreview ? null : preview ?? this.preview,
    busy: busy ?? this.busy,
    stage: stage ?? this.stage,
    error: error,
    inputValid: inputValid ?? this.inputValid,
    inputError: clearInputError ? null : inputError ?? this.inputError,
    selectingScript: selectingScript ?? this.selectingScript,
    selectingAudio: selectingAudio ?? this.selectingAudio,
    reviewed:
        invalidate || (schedule != null && !identical(schedule, this.schedule))
        ? false
        : reviewed ?? this.reviewed,
    semanticOrder: semanticOrder ?? this.semanticOrder,
    preserveExisting: preserveExisting ?? this.preserveExisting,
    modelReady: modelReady ?? this.modelReady,
    progress: progress ?? this.progress,
    selected: selected ?? this.selected,
  );
}
