import '../../../../core/media/waveform_cubit.dart';
import '../contracts/speech_engine.dart';
import '../sync_document.dart';
import '../sync_emphasis_feedback.dart';
import '../use_cases/prepare_sync_narration.dart';
import 'scene_sync_state.dart';
import 'sync_scene_links.dart';

/// One analysis borrows the session's caches. Recheck the draft identity
/// after each provider responds, including the optional second pass.
final class SyncAnalysis {
  const SyncAnalysis({
    required this.speech,
    required this.waveforms,
    required this.linksSession,
    required this.active,
    required this.read,
    required this.emit,
    required this.preparePreview,
  });

  final SpeechTimingEngine speech;
  final WaveformRepository waveforms;
  final SyncSceneLinks linksSession;
  final bool Function() active;
  final SceneSyncState Function() read;
  final void Function(SceneSyncState) emit;
  final Future<void> Function() preparePreview;
  SceneSyncState get state => read();

  Future<void> run() async {
    try {
      if (state.clips.isEmpty) {
        throw const FormatException('Choose a narration recording.');
      }
      if (linksSession.artwork.scene.graphics.where((g) => g.visible).length >
          maxSyncElements) {
        throw const FormatException('Invalid scene synchronization plan.');
      }
      final narration = PrepareSyncNarration(waveforms, active);
      final clips = await narration.resolveDurations(state.clips);
      if (!active() || clips == null) return;
      emit(state.copyWith(clips: clips));
      final transcript = await narration.transcribe(
        clips,
        speech: speech,
        language: state.language,
        vocabulary: speechVocabulary(linksSession.artwork.scene, state.script),
      );
      if (!active() || transcript == null) return;
      emit(
        state.copyWith(
          stage: 'Understanding the scene',
          transcript: transcript,
        ),
      );
      final result = await linksSession.resolve(
        transcript: transcript,
        script: state.script,
        active: active,
      );
      if (!active() || result == null) return;
      emit(
        state.copyWith(links: result.links, stage: 'Preparing synchronization'),
      );
      await linksSession.artwork.prepareCosts(active);
      if (!active()) return;
      await preparePreview();
      if (active() &&
          !result.reused &&
          linksSession.linker.supportsEmphasisReview) {
        await _reviewEmphases();
      }
    } on FormatException catch (e) {
      if (active()) {
        emit(state.copyWith(busy: false, error: e.message, stage: ''));
      }
    } catch (_) {
      if (active()) {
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

  Future<void> _reviewEmphases() async {
    final schedule = state.schedule;
    if (schedule == null || !schedule.valid) return;
    final (:rejected, :feedback) = syncEmphasisFeedback(
      linksSession.artwork.scene,
      state.links,
      schedule,
    );
    if (feedback.isEmpty) return;
    final baseline = state.links;
    emit(state.copyWith(busy: true, stage: 'Understanding the scene'));
    try {
      final links = await linksSession.refine(
        transcript: state.transcript!,
        script: state.script,
        active: active,
        feedback: feedback,
        baseline: baseline,
        rejected: rejected,
      );
      if (!active() || links == null) return;
      emit(state.copyWith(links: links, stage: 'Preparing synchronization'));
      await preparePreview();
    } catch (_) {
      if (!active()) return;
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
}
