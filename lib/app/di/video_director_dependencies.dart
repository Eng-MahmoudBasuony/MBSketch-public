import 'dart:async';

import '../../core/media/audio_playback.dart';
import '../../core/media/waveform_cubit.dart';
import '../../features/editor/domain/document/editor_cubit.dart';
import '../../features/reference_studio/data/reference_services.dart';
import '../../features/reference_studio/domain/reference_production.dart';
import '../../features/scene_sync/data/speech_engine.dart';
import '../../features/script_studio/data/studio_preferences.dart';
import '../../features/script_studio/data/studio_repository.dart';
import '../../features/script_studio/domain/sessions/studio_cubit.dart';
import '../../features/technical_studio/domain/composition/technical_board_composer.dart';
import '../../features/technical_studio/domain/composition/technical_board_production.dart';
import '../../features/video_director/data/director_backup.dart';
import '../../features/video_director/data/director_generation_services.dart';
import '../../features/video_director/data/director_preparation.dart';
import '../../features/video_director/data/director_repository.dart';
import '../../features/video_director/data/project_director_tools.dart';
import '../../features/video_director/domain/production/director_artwork_revision.dart';
import '../../features/video_director/presentation/director/director_cubit.dart';

Future<void> withVideoDirector({
  required EditorCubit editor,
  required Future<void> Function(
    String,
    DirectorCubit,
    StudioCubit,
    AudioPlayback,
  )
  show,
  required Future<bool> Function() save,
  required Future<void> Function() export,
}) async {
  DirectorGenerationServices? ownedServices;
  SpeechTimingEngine? ownedSpeech;
  AudioPlayback? ownedAudio;
  StudioCubit? ownedStudio;
  DirectorCubit? ownedDirector;
  try {
    final projectId = editor.state.project.id;
    final repository = await createStudioRepository();
    final sessions = await createDirectorRepository();
    final backups = await createDirectorBackupStore();
    final preparations = await createDirectorPreparationRepository();
    final services = ownedServices = await createDirectorGenerationServices(
      projectId,
    );
    final ai = services.planner, imageAi = services.images;
    final speech = ownedSpeech = createSpeechTimingEngine();
    final previewAudio = ownedAudio = AudioPlayback();
    final studio = ownedStudio = StudioCubit(
      repository: repository,
      ai: ai,
      preferences: PreferencesStudioStore(),
      projectId: '$projectId:video-director',
      size: editor.state.project.settings.size,
      artworks: editor.artworks,
    );
    final tools = ProjectDirectorTools(
      editor: editor,
      studio: studio,
      speech: speech,
      waveforms: WaveformRepository(),
      save: save,
      export: export,
      backups: backups,
      preparations: preparations,
      spending: services.spending,
      visualProduction: ReferenceProduction(
        generationSessions: services.generationSessions,
        generationDrafts: services.generationDrafts,
        generationScope: 'director:$projectId:production',
        planner: ai,
        images: imageAi,
        vectorizer: createReferenceVectorizer(),
        technical: TechnicalBoardProduction(
          ai,
          TechnicalBoardComposer(editor.artworks),
        ),
      ),
      artworkRevision: DirectorArtworkRevision(
        ai,
        editor.artworks,
        images: imageAi,
        generationSessions: services.generationSessions,
        generationScope: 'director:$projectId:artwork',
      ),
    );
    final director = ownedDirector = DirectorCubit(
      projectId: projectId,
      ai: ai,
      tools: tools,
      repository: sessions,
      model: () => studio.state.model,
      effort: () => studio.state.effort,
      spending: services.spending,
    );
    await show(projectId, director, studio, previewAudio);
  } finally {
    // All acquired resources are released even if setup or another release fails.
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

    if (ownedDirector case final director?) await release(director.close);
    if (ownedServices case final services?) {
      await release(services.images.close);
    }
    if (ownedAudio case final audio?) await release(audio.dispose);
    if (ownedSpeech case final speech?) await release(speech.close);
    if (ownedStudio case final studio?) {
      await release(studio.close);
    } else if (ownedServices case final services?) {
      await release(services.planner.close);
    }
    if (ownedServices case final services?) {
      await release(services.spending.close);
    }
    if (failure != null) Error.throwWithStackTrace(failure!, failureStack!);
  }
}
