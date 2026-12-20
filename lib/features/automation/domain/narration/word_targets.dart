import '../../../../core/rendering/timeline.dart';
import '../../../../core/rendering/trace_finish.dart';
import '../../../scene_sync/domain/contracts/speech_engine.dart';
import '../../../scene_sync/domain/use_cases/prepare_sync_narration.dart';
import '../../../../core/document/domain/project.dart';
import '../drawing_style.dart';
import 'spoken_terms.dart';
import 'label_targets.dart';
import 'narration_services.dart';
import '../../../scene_sync/domain/sync_document.dart';

final class WordTargets {
  WordTargets(this.terms, this.words, [this.visual = const {}]);
  final Map<Target, SpeechWord> visual;
  final Map<Target, List<String>> terms;
  final SpokenTerms words;

  static const invalid = invalidTargets;
  static Future<WordTargets> load(
    Object raw,
    List<GraphicPlan> layers,
    PrepareSyncNarration preparation,
    List<SceneAudioClip> clips,
    SpeechTimingEngine Function()? factory,
    VisualMatcher? match,
  ) async {
    if (raw is! Map ||
        raw.keys.any(
          (k) => !{
            'language',
            'vocabulary',
            'targets',
            'visual',
            'reorder',
          }.contains(k),
        ) ||
        raw.values.contains(null)) {
      throw invalid;
    }
    final language = raw['language'] ?? 'auto', vocab = raw['vocabulary'] ?? '';
    final visual = raw['visual'] ?? false;
    final reorder = raw["reorder"] ?? false;
    if (reorder is! bool || reorder && visual != true) throw invalid;
    if (visual is! bool || visual && raw.containsKey('targets')) throw invalid;
    if (visual && match == null) {
      throw const EditFailure('VISUAL_PERMISSION_REQUIRED');
    }
    final targets = raw['targets'] ?? const [];
    if (language is! String ||
        !{'auto', 'ar', 'en'}.contains(language) ||
        vocab is! String ||
        vocab.length > 500 ||
        vocab.contains('\x00') ||
        targets is! List ||
        targets.length > 128) {
      throw invalid;
    }
    final terms = visual
        ? const <Target, List<String>>{}
        : labelTargets(layers, targets);
    if (factory == null) throw const EditFailure('SPEECH_MODEL_REQUIRED');
    final speech = factory();
    try {
      if (!await speech.ready()) {
        throw const EditFailure('SPEECH_MODEL_REQUIRED');
      }
      if (!preparation.isCurrent()) throw const EditFailure('STALE_CONTEXT');
      final result = await preparation.transcribe(
        clips,
        speech: speech,
        language: language,
        vocabulary: vocab,
      );
      if (result == null) throw const EditFailure('STALE_CONTEXT');
      if (visual) {
        final drawings = layers
            .where((l) => l.graphic.sourceJson[traceFinishKey] != true)
            .toList();
        if (drawings.isEmpty) throw const EditFailure('NO_VISUAL_MATCH');
        final links = await match!(
          drawings,
          result.words,
          preparation.isCurrent,
        );
        if (!preparation.isCurrent()) throw const EditFailure('STALE_CONTEXT');
        return WordTargets(
          {for (final k in links.keys) k: const []},
          SpokenTerms(const []),
          {for (final e in links.entries) e.key: result.words[e.value]},
        );
      }
      return WordTargets(terms, SpokenTerms(result.words));
    } on EditFailure {
      rethrow;
    } catch (_) {
      throw const EditFailure('TRANSCRIPTION_FAILED');
    } finally {
      await speech.close();
    }
  }
}
