import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart' show compute;

import '../../../core/document/domain/project.dart';
import '../../../core/document/domain/raster_artwork.dart';
import '../../../core/generation/contracts/reference_image_ai.dart';
import '../../../core/media/audio_file_reader.dart';
import '../../../core/media/waveform_cubit.dart';
import '../../../core/rendering/renderer.dart';
import '../../../core/rendering/timeline.dart';
import '../../design_profiles/domain/design_profile.dart';
import '../../design_profiles/domain/profile_visual_contract.dart';
import '../../design_profiles/domain/project_design_profiles.dart';
import '../../editor/domain/document/editor_cubit.dart';
import '../../editor/domain/editor_context.dart';
import '../../editor/domain/use_cases/commit_document_edit.dart';
import '../../editor/domain/use_cases/prepare_document_edit.dart';
import '../../editor/domain/use_cases/read_editor_context.dart';
import '../../output_variants/domain/use_cases/output_scene_snapshot.dart';
import '../../reference_studio/domain/reference_narration.dart';
import '../../reference_studio/domain/reference_production.dart';
import '../../scene_sync/data/scene_linker.dart';
import '../../scene_sync/data/speech_engine.dart';
import '../../scene_sync/domain/sessions/scene_sync_cubit.dart';
import '../../scene_sync/domain/sync_document.dart';
import '../../scene_sync/domain/sync_scheduler.dart';
import '../../script_studio/domain/sessions/studio_cubit.dart';
import '../../script_studio/domain/studio_document.dart';
import '../domain/contracts/director_tools.dart';
import '../domain/director_artwork_scope.dart';
import '../domain/director_automatic_scope.dart';
import '../domain/director_edits.dart';
import '../domain/director_focus.dart';
import '../domain/director_preparation.dart';
import '../domain/director_project_audio.dart';
import '../domain/director_protocol.dart';
import '../domain/director_recording.dart';
import '../domain/director_reference.dart';
import '../domain/director_storyboard.dart';
import '../domain/director_sync_failure.dart';
import '../domain/director_visual_production.dart';
import '../domain/production/director_artwork_revision.dart';
import '../domain/production/director_automatic_production.dart';
import '../domain/production/director_story_planner.dart';
import '../domain/reviews/director_attention_review.dart';
import '../domain/reviews/director_board_integrity.dart';
import '../domain/use_cases/director_spend_operation.dart';
import 'director_backup.dart';

part 'commands/director_command.dart';
part 'commands/synchronize_scene_audio.dart';
part 'commands/project_context.dart';
part 'commands/project_audio.dart';
part 'commands/create_video.dart';
part 'commands/scene_edits.dart';
part 'commands/artwork_edits.dart';
part 'commands/scene_focus.dart';
part 'commands/direct_video.dart';
part 'commands/replace_drawings.dart';
part 'commands/visual_video.dart';

/// Borrows all dependencies. Native save/export remain at the existing host
/// boundary; AI receives compact metadata, never embedded audio or font bytes.
class ProjectDirectorTools
    implements
        DirectorTools,
        DirectorRecordingTools,
        DirectorReferenceTools,
        DirectorSourceMaterialTools,
        DirectorProjectAudioTools,
        DirectorSpendContextTools,
        DirectorDesignProfileTools {
  ProjectDirectorTools({
    required this.editor,
    required this.studio,
    required this.speech,
    required this.waveforms,
    required this.save,
    required this.export,
    this.artworkRevision,
    this.visualProduction,
    this.backups,
    this.preparations,
    this.spending,
  }) : _projectId = editor.state.project.id,
       _canvas = editor.state.project.settings.size;
  final String _projectId;
  final Size _canvas;
  final EditorCubit editor;
  final StudioCubit studio;
  final SpeechTimingEngine speech;
  final WaveformRepository waveforms;
  final Future<bool> Function() save;
  final Future<void> Function() export;
  final DirectorArtworkRevision? artworkRevision;
  final ReferenceProduction? visualProduction;
  final DirectorBackupStore? backups;
  final DirectorPreparationRepository? preparations;
  final DirectorSpendOperation? spending;
  @override
  Map<String, Object?> spendingInput() => {
    'project': editor.state.project.toJson(),
    'attachedRecording': recording?.clip.toJson(),
    'selectedAudioScenes': _audio.narration
        .map((n) => n.source.scene.id)
        .toList(),
    if (_profile != null) 'designProfile': _profile!.toJson(),
    if (_profile != null) 'profileVisualPolicy': profileVisualPolicyRevision,
    'references': [
      for (final r in _references)
        {'role': r.role.name, 'png': base64Encode(r.png)},
    ],
  };
  String? _automaticBackup;
  String _sourceMaterial = '';
  @override
  void setSourceMaterial(String material) => _sourceMaterial = material;
  DesignProfile? _profile;
  @override
  void setDesignProfile(DesignProfile? profile) => _profile = profile;

  Future<void> _prepareStudioProfile() async {
    // The conversation owns the next-request profile, including an explicit
    // clear. A restored Studio draft must not resurrect an older reference set.
    await studio.setProfile(_profile);
    if (jsonEncode(studio.state.document.profile?.toJson()) !=
        jsonEncode(_profile?.toJson())) {
      throw const FormatException(
        'Could not save the director profile. Your selection and artwork are unchanged.',
      );
    }
  }

  List<DirectorReference> _references = const [];
  DirectorEditScope _editScope = DirectorEditScope.request;
  @override
  void setReferences(List<DirectorReference> references) {
    _references = List.unmodifiable(references);
  }

  @override
  void setEditScope(DirectorEditScope scope) {
    _editScope = scope;
  }

  @override
  Future<Uint8List> currentSceneImage() =>
      OutputSceneSnapshot(editor.artworks)
          .capture(editor.state.project, editor.state.sceneIndex);

  bool _scopeAllows(String sceneId, String graphicId) => switch (_editScope) {
    DirectorEditScope.request => true,
    DirectorEditScope.selection =>
      sceneId == editor.state.scene.id &&
          editor.state.selection.contains(graphicId),
    DirectorEditScope.scene => sceneId == editor.state.scene.id,
  };

  late final _ProjectAudio _audio = _ProjectAudio(
    editor: editor,
    speech: speech,
    waveforms: waveforms,
    captureVersion: captureVersion,
    isCurrent: isCurrent,
  );
  DirectorRecording? get recording => _audio.recording;
  set recording(DirectorRecording? value) => _audio.recording = value;
  SceneSyncCubit? _sync;
  ProjectPlan? _preparedPlan;
  // One inspected scene is borrowed for a bounded follow-up camera command.
  ({String id, Object version, DirectorProjectNarration narration})?
  _focusReading;
  ({Object version, String sceneId})? _focusFrame;

  DirectorReference? get _styleReference {
    final profile = _profile;
    if (profile != null && profile.references.isNotEmpty) {
      final reference = profile.references.first;
      return DirectorReference(
        DirectorImageRole.style,
        profile.name,
        reference.png,
      );
    }
    return _references
        .where((r) => r.role == DirectorImageRole.style)
        .firstOrNull;
  }

  DirectorArtworkMode? _artworkMode(Map<String, dynamic> args) =>
      switch (args['artworkMode']) {
        null => null,
        'vector' => DirectorArtworkMode.vector,
        'referenceImage' => DirectorArtworkMode.referenceImage,
        _ => throw const FormatException('invalid_artwork_mode'),
      };

  @override
  Future<bool> speechReady() => _audio.speechReady();
  @override
  Future<void> prepareSpeech(void Function(double) progress) =>
      _audio.prepareSpeech(progress);
  @override
  void removeRecording() => _audio.removeRecording();
  @override
  Future<List<DirectorProjectAudioScene>> projectAudio(
    bool Function() active,
  ) => _audio.projectAudio(active);
  @override
  Future<List<DirectorProjectNarration>> attachProjectAudio(
    Set<String> sceneIds,
    bool Function() active,
  ) => _audio.attachProjectAudio(sceneIds, active);
  @override
  Future<DirectorRecording> attachRecording(
    SceneAudioFile file,
    bool Function() active,
  ) => _audio.attachRecording(file, active);
  @override
  Object captureVersion() => ReadEditorContext(editor)();
  @override
  bool isCurrent(Object version) =>
      version is EditorContext &&
      editor.state.project.id == _projectId &&
      editor.state.project.settings.size == _canvas &&
      ReadEditorContext(editor).isCurrent(
        version,
        scope: switch (_editScope) {
          DirectorEditScope.request => DocumentEditScope.project,
          DirectorEditScope.scene => DocumentEditScope.scene,
          DirectorEditScope.selection => DocumentEditScope.selection,
        },
      );

  @override
  Map<String, dynamic> context() => _readContext();

  @override
  Future<DirectorToolResult> execute(
    DirectorCommand command,
    Object version,
    bool Function() active,
    void Function(String) progress,
  ) async {
    if (!active() || !isCurrent(version)) return _failed('stale_project');

    final request = _DirectorCommand(
      this,
      command.arguments,
      version,
      active,
      progress,
    );
    try {
      switch (command.action) {
        case 'direct_video':
          return await request._directVideo(
            checkedText(request.args['brief'], directorMaxBrief, empty: true),
          );
        case 'create_video':
          return await request._createVideo();
        case 'edit_scene':
          return await request._editScene();
        case 'revise_elements':
          return await request._reviseElements();
        case 'redraw_element':
          return await request._redrawElement();
        case 'move_layers':
          return await request._moveLayers();
        case 'reorder_scenes':
          return await request._reorderScenes();
        case 'inspect_frame':
          return await request._inspectFrame();
        case 'synchronize_scene':
          return await request._synchronizeScene();
        case 'inspect_scene_timing':
          return await request._inspectSceneTiming();
        case 'focus_scene':
          return await request._focusScene();
        case 'save_project':
          progress('Saving the project…');
          return DirectorToolResult({'ok': await save()});
        case 'export_video':
          progress('Choose export settings and destination');
          await export();
          return const DirectorToolResult({
            'ok': true,
            'status': 'export_flow_returned',
            'fileDeliveryVerified': false,
            'note': 'Report only that the existing export flow returned; native host reports saved/cancelled/errors.',
          });
        default:
          return _failed('unsupported_command');
      }
    } on ReferenceImageFailure catch (e) {
      return _failed(e.userMessage);
    } on TimeoutException {
      return _failed(
        'Artwork generation timed out. No candidate artwork was committed. Retry or stop the request.',
      );
    } on DirectorStoryPlanFailure catch (e) {
      return DirectorToolResult({
        'ok': false,
        'reason': e.message,
        'planningValidation': e.diagnostic,
      });
    } on DirectorSyncFailure catch (e) {
      return DirectorToolResult({
        'ok': false,
        'reason': e.message,
        'synchronizationValidation': e.diagnostic,
      });
    } on FormatException catch (e) {
      return _failed(e.message);
    } catch (_) {
      return _failed('operation_failed_or_cancelled');
    }
  }

  @override
  Future<void> cancel() async {
    _focusReading = null;
    _focusFrame = null;
    await visualProduction?.cancel();
    await _sync?.cancel();
    await studio.cancel();
    await speech.cancel();
    await artworkRevision?.images?.cancel();
  }
}

const directorReviewEdge = 1024.0;

DirectorToolResult _failed(String reason) =>
    DirectorToolResult({'ok': false, 'reason': reason});
