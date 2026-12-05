import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/media/application/waveform_cubit.dart';
import '../../core/media/audio_playback.dart';
import '../../core/platform/file_picker_memory.dart';
import '../editor/application/editor_cubit.dart';
import '../reference_studio/application/reference_production.dart';
import '../reference_studio/data/reference_services.dart';
import '../scene_sync/data/speech_engine.dart';
import '../script_studio/application/studio_cubit.dart';
import '../script_studio/data/studio_preferences.dart';
import '../script_studio/data/studio_repository.dart';
import '../technical_studio/application/technical_board_composer.dart';
import '../technical_studio/application/technical_board_production.dart';
import 'application/director_artwork_revision.dart';
import 'application/project_director_tools.dart';
import 'data/director_backup.dart';
import 'data/director_generation_services.dart';
import 'data/director_preparation.dart';
import 'data/director_repository.dart';
import 'presentation/director/director_cubit.dart';
import 'presentation/director/director_navigation.dart';

Future<void> openVideoDirector(
  BuildContext context, {
  required EditorCubit editor,
  required FilePickerMemory picker,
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
    if (!context.mounted || editor.state.project.id != projectId) return;
    await showVideoDirectorDialog(
      context,
      director: director,
      studio: studio,
      editor: editor,
      picker: picker,
      audio: previewAudio,
    );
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
