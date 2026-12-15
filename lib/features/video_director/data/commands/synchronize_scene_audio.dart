part of '../project_director_tools.dart';

extension _SceneAudioSync on ProjectDirectorTools {
  Future<({Scene scene, List<Map<String, Object?>> notes})> _synchronized(
    DoodleProject source,
    int index,
    String script,
    bool Function() active, {
    SpeechTranscript? transcript,
    Map<String, SpeechTranscript> transcriptsByClip = const {},
  }) async {
    final temporary = EditorCubit(
      editor.artworks,
      project: source.copyWith(scenes: [source.scenes[index]]),
    );
    final draft = SceneSyncCubit(
      editor: temporary,
      speech: transcript == null
          ? speech
          : _PreparedSpeech(transcript, transcriptsByClip),
      linker: CodexSceneSpeechLinker(studio.ai),
      waveforms: waveforms,
      snapshot: () =>
          OutputSceneSnapshot(editor.artworks).capture(source, index),
    );
    _sync = draft;
    try {
      await draft.initialize();
      // Source narration is sufficient context; no asynchronous provider
      // cancellation is needed merely to initialize an otherwise empty script.
      if (script.isNotEmpty && script != draft.state.script) {
        draft.setInput(script: script);
        await draft.cancel();
      }
      await draft.analyze();
      if (!active()) throw const FormatException('stale_project');
      if (!draft.state.canApply || !draft.apply()) {
        throw DirectorSyncFailure(
          draft.state.error ?? 'synchronization_needs_review',
          {
            'scene': source.scenes[index].name,
            'canApply': draft.state.canApply,
            'scheduleValid': draft.state.schedule?.valid,
            'inputValid': draft.state.inputValid,
            'hasCandidate': draft.state.scene != null,
            'hasPreview': draft.state.preview != null,
            'error': draft.state.error,
            'issueCount': draft.state.schedule?.issues.length ?? 0,
            'blockingIssueCount':
                draft.state.schedule?.issues.where((i) => i.blocking).length ??
                0,
            'issues': [
              // A large list of harmless direct-appearance notes must never
              // hide the blocking cause within the bounded diagnostic.
              for (final issue in [
                ...?draft.state.schedule?.issues.where((i) => i.blocking),
                ...?draft.state.schedule?.issues.where((i) => !i.blocking),
              ].take(20))
                {
                  'graphicId': issue.cueId,
                  'message': issue.message,
                  'blocking': issue.blocking,
                },
            ],
          },
        );
      }
      return (
        scene: temporary.state.scene,
        notes: [
          for (final issue in draft.state.schedule!.issues)
            {'graphicId': issue.cueId, 'message': issue.message},
        ],
      );
    } finally {
      _sync = null;
      await draft.close();
      await temporary.close();
    }
  }
}

/// Actual alternative speech provider: generation already analyzed the full
/// recording once. Partitioned timing is validated and never re-inferred.
class _PreparedSpeech implements SpeechTimingEngine {
  const _PreparedSpeech(this.transcript, this.byClip);
  final SpeechTranscript transcript;
  final Map<String, SpeechTranscript> byClip;
  @override
  String get identity => transcript.engine;
  @override
  Future<bool> ready() async => true;
  @override
  Future<void> prepare(void Function(double) progress) async {}
  @override
  Future<SpeechTranscript> analyze(
    SceneAudioClip clip, {
    required String language,
    String vocabulary = '',
  }) async => byClip[clip.id] ?? transcript;
  @override
  Future<void> cancel() async {}
  @override
  Future<void> close() async {}
}
