import '../../../../core/document/domain/output_variant.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/generation/contracts/studio_ai.dart';
import '../../../../core/media/audio_playback.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/timeline.dart';
import '../../domain/output_composition.dart';
import '../../domain/use_cases/output_scene_snapshot.dart';
import 'output_draft_cubit.dart';
import 'output_preview_cubit.dart';

/// Owns exactly the resources acquired for one output-preparation entry. The
/// editor, artwork and renderer data stay borrowed, including on setup failure.
class OutputPreparationSession {
  OutputPreparationSession(this.ai);
  final StudioAi ai;
  AudioPlayback? _audio;
  OutputDraftCubit? _draft;
  OutputPreviewCubit? _preview;
  bool _started = false;
  Future<void>? _closing;
  AudioPlayback get audio => _audio!;
  OutputDraftCubit get draft => _draft!;
  OutputPreviewCubit get preview => _preview!;

  void initialize(
    DoodleProject source,
    ArtworkStore art, {
    OutputVariant? existing,
    AudioPlayback Function() createAudio = AudioPlayback.new,
    OutputDraftCubit Function(StudioAi)? createDraft,
    OutputPreviewCubit Function(OutputDraftCubit)? createPreview,
  }) {
    if (_started || _closing != null) {
      throw StateError('Output session already used');
    }
    _started = true;
    _audio = createAudio();
    final draft = _draft =
        createDraft?.call(ai) ??
        OutputDraftCubit(
          source: source,
          ai: ai,
          snapshot: (index) => OutputSceneSnapshot(art).capture(source, index),
          reviewSnapshot: (variant, index) =>
              OutputSceneSnapshot(art)
                  .capture(composeOutput(source, variant), index),
        );
    if (existing != null) draft.load(existing);
    _preview =
        createPreview?.call(draft) ??
        OutputPreviewCubit(
          draft,
          (variant) => ProjectPlan.build(composeOutput(source, variant), art),
        );
  }

  Future<void> close() => _closing ??= _release();

  Future<void> _release() async {
    Object? failure;
    StackTrace? failureStack;
    Future<void> release(Future<void> Function() close) async {
      try {
        await close();
      } catch (error, stack) {
        failure ??= error;
        failureStack ??= stack;
      }
    }

    if (_preview case final preview?) await release(preview.close);
    if (_draft case final draft?) await release(draft.close);
    if (_audio case final audio?) await release(audio.dispose);
    await release(ai.close);
    if (failure != null) Error.throwWithStackTrace(failure!, failureStack!);
  }
}
