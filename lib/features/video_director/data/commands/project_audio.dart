part of '../project_director_tools.dart';

final class _ProjectAudio
    implements DirectorRecordingTools, DirectorProjectAudioTools {
  _ProjectAudio({
    required this.editor,
    required this.speech,
    required this.waveforms,
    required this.captureVersion,
    required this.isCurrent,
  });
  final EditorCubit editor;
  final SpeechTimingEngine speech;
  final WaveformRepository waveforms;
  final Object Function() captureVersion;
  final bool Function(Object) isCurrent;
  DirectorRecording? recording;
  List<DirectorProjectAudioScene> _audioChoices = const [];
  List<DirectorProjectNarration> narration = const [];
  Object? version;
  ProjectPlan? plan;
  Object? _choiceVersion;
  ProjectPlan? _choicePlan;

  @override
  Future<bool> speechReady() => speech.ready();
  @override
  Future<void> prepareSpeech(void Function(double) progress) =>
      speech.prepare(progress);

  @override
  void removeRecording() {
    recording = null;
    narration = const [];
  }

  @override
  Future<List<DirectorProjectAudioScene>> projectAudio(
    bool Function() active,
  ) async {
    final version = captureVersion();
    final project = editor.state.project;
    final plan = identical(editor.state.plan?.project, project)
        ? editor.state.plan!
        : await ProjectPlan.build(project, editor.artworks);
    final durations = <SceneAudioClip, double>{};
    for (final scene in project.scenes) {
      for (final clip in scene.audioClips) {
        if (!active() || !isCurrent(version)) {
          throw const FormatException(directorProjectAudioChanged);
        }
        if (clip.sourceDuration <= 0) {
          durations[clip] = (await waveforms.load(clip.clip.data)).duration;
        }
      }
    }
    if (!active() || !isCurrent(version)) {
      throw const FormatException(directorProjectAudioChanged);
    }
    final choices = directorProjectAudioScenes(
      plan,
      sourceDurations: durations,
    );
    _audioChoices = choices;
    // Browsing must not invalidate a previously attached, working source.
    _choiceVersion = version;
    _choicePlan = plan;
    return choices;
  }

  @override
  Future<List<DirectorProjectNarration>> attachProjectAudio(
    Set<String> sceneIds,
    bool Function() active,
  ) async {
    final version = _choiceVersion;
    if (version == null || !isCurrent(version)) {
      throw const FormatException(directorProjectAudioChanged);
    }
    final selected = _audioChoices
        .where((s) => sceneIds.contains(s.scene.id))
        .toList();
    if (selected.isEmpty || selected.length != sceneIds.length) {
      throw const FormatException('Choose at least one narration scene.');
    }
    if (!await speech.ready()) {
      throw const FormatException(
        'Could not analyze the recording. Check the speech model and audio file.',
      );
    }
    final result = <DirectorProjectNarration>[];
    for (final source in selected) {
      final transcripts = <SpeechTranscript>[];
      for (final clip in source.clips) {
        if (!active() || !isCurrent(version)) {
          throw const FormatException(directorProjectAudioChanged);
        }
        transcripts.add(await speech.analyze(clip, language: 'auto'));
      }
      result.add(DirectorProjectNarration(source, transcripts));
    }
    if (!active() || !isCurrent(version)) {
      throw const FormatException(directorProjectAudioChanged);
    }
    narration = List.unmodifiable(result);
    this.version = version;
    plan = _choicePlan;
    recording = null;
    return narration;
  }

  @override
  Future<DirectorRecording> attachRecording(
    SceneAudioFile file,
    bool Function() active,
  ) async {
    if (!await speech.ready()) {
      throw const FormatException(
        'Prepare the speech model in scene synchronization first.',
      );
    }
    final reader = AudioFileReader(waveforms);
    final clip = await reader.read(file, 0);
    if (!active()) throw const FormatException('Cancelled');
    final duration = await reader.duration(clip);
    if (!active()) throw const FormatException('Cancelled');
    final placed = SceneAudioClip(
      id: newId(),
      clip: clip,
      start: 0,
      sourceDuration: duration,
    );
    final transcript = await speech.analyze(placed, language: 'auto');
    if (!active()) throw const FormatException('Cancelled');
    final next = DirectorRecording(placed, transcript);
    recording = next;
    narration = const [];
    return next;
  }
}
