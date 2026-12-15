part of 'director_cubit.dart';

class DirectorState {
  const DirectorState({
    required this.session,
    this.busy = false,
    this.loaded = false,
    this.stage = '',
    this.error = '',
    this.mediaImportError = '',
    this.recordingName = '',
    this.transcript = '',
    this.speechReady = false,
    this.intent = DirectorIntent.discuss,
    this.references = const [],
    this.editScope = DirectorEditScope.request,
    this.audioChoices = const [],
    this.selectedAudioSceneIds = const {},
    this.projectAudio = false,
    this.spending = const DirectorSpendSnapshot(),
  });
  final DirectorSpendSnapshot spending;
  final DirectorSession session;
  final bool busy, loaded;
  final String stage, error, mediaImportError, recordingName, transcript;
  final bool speechReady;
  final DirectorIntent intent;
  final List<DirectorReference> references;
  final DirectorEditScope editScope;
  final List<DirectorProjectAudioScene> audioChoices;
  final Set<String> selectedAudioSceneIds;
  final bool projectAudio;
  bool get canSubmit => loaded && !busy;
  bool get canAttachAudio => canSubmit && speechReady;
  bool get canDirectAudio =>
      canSubmit &&
      recordingName.isNotEmpty &&
      (session.profile?.references.isNotEmpty == true ||
          references.any((image) => image.role == DirectorImageRole.style));

  DirectorState copyWith({
    DirectorSession? session,
    bool? busy,
    bool? loaded,
    String? stage,
    String? error,
    String? mediaImportError,
    String? recordingName,
    String? transcript,
    bool? speechReady,
    DirectorIntent? intent,
    List<DirectorReference>? references,
    DirectorEditScope? editScope,
    List<DirectorProjectAudioScene>? audioChoices,
    Set<String>? selectedAudioSceneIds,
    bool? projectAudio,
    DirectorSpendSnapshot? spending,
  }) => DirectorState(
    session: session ?? this.session,
    busy: busy ?? this.busy,
    loaded: loaded ?? this.loaded,
    stage: stage ?? this.stage,
    error: error ?? this.error,
    mediaImportError: mediaImportError ?? this.mediaImportError,
    recordingName: recordingName ?? this.recordingName,
    transcript: transcript ?? this.transcript,
    speechReady: speechReady ?? this.speechReady,
    intent: intent ?? this.intent,
    references: references == null
        ? this.references
        : List.unmodifiable(references),
    editScope: editScope ?? this.editScope,
    audioChoices: audioChoices == null
        ? this.audioChoices
        : List.unmodifiable(audioChoices),
    selectedAudioSceneIds: selectedAudioSceneIds == null
        ? this.selectedAudioSceneIds
        : Set.unmodifiable(selectedAudioSceneIds),
    projectAudio: projectAudio ?? this.projectAudio,
    spending: spending ?? this.spending,
  );
}
