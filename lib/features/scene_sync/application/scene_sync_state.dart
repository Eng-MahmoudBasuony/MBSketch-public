import '../../../core/document/domain/project.dart';
import '../../../core/rendering/timeline.dart';
import '../domain/sync_document.dart';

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
  bool get inputPending => selectingScript || selectingAudio;
  bool get interactionsBlocked => busy || inputPending;
  bool get canApplyReviewed => reviewed && canApply;
  String? get displayError =>
      !inputValid ? 'Invalid synchronization input.' : error ?? inputError;
  final double progress;
  final Set<String> selected;
  bool get canApply =>
      !interactionsBlocked &&
      inputValid &&
      error == null &&
      scene != null &&
      schedule?.valid == true &&
      preview != null;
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
