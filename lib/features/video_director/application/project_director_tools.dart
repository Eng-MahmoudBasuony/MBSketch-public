import 'director_spend_operation.dart';
import '../../design_profiles/domain/profile_visual_contract.dart';

import 'dart:math' as math;
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart' show compute;

import '../../../application/editor_cubit.dart';
import '../../../application/audio_file_reader.dart';
import '../../../application/waveform_cubit.dart';
import '../../../domain/project.dart';
import '../../../domain/raster_artwork.dart';
import '../../../engine/renderer.dart';
import '../../../engine/timeline.dart';
import '../../output_variants/output_scene_snapshot.dart';
import '../../scene_sync/application/scene_sync_cubit.dart';
import '../../scene_sync/domain/sync_document.dart';
import '../../scene_sync/domain/sync_scheduler.dart';
import '../../scene_sync/infrastructure/scene_linker.dart';
import '../../scene_sync/infrastructure/speech_engine.dart';
import '../../script_studio/application/studio_cubit.dart';
import '../../script_studio/domain/studio_document.dart';
import '../../reference_studio/reference_image_ai.dart';
import '../../design_profiles/domain/design_profile.dart';
import '../../design_profiles/domain/project_design_profiles.dart';
import '../../reference_studio/reference_production.dart';
import '../../reference_studio/reference_narration.dart';
import '../domain/director_edits.dart';
import '../domain/director_focus.dart';
import '../domain/director_protocol.dart';
import '../domain/director_recording.dart';
import '../domain/director_project_audio.dart';
import '../domain/director_visual_production.dart';
import '../domain/director_reference.dart';
import '../domain/director_sync_failure.dart';
import '../domain/director_preparation.dart';
import '../domain/director_artwork_scope.dart';
import 'director_artwork_revision.dart';
import 'director_tools.dart';
import 'director_automatic_production.dart';
import 'director_story_planner.dart';
import 'director_board_integrity.dart';
import 'director_attention_review.dart';
import '../domain/director_storyboard.dart';
import '../domain/director_automatic_scope.dart';
import '../infrastructure/director_backup.dart';

class _ProjectVersion {
  const _ProjectVersion(
    this.project,
    this.epoch,
    this.revision,
    this.sceneId,
    this.selection,
  );
  final DoodleProject project;
  final int epoch, revision;
  final String sceneId;
  final Set<String> selection;
}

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
    'selectedAudioScenes': _projectNarration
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
  DirectorRecording? recording;
  List<DirectorProjectAudioScene> _audioChoices = const [];
  List<DirectorProjectNarration> _projectNarration = const [];
  Object? _audioVersion;
  ProjectPlan? _audioPlan;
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
  Future<bool> speechReady() => speech.ready();
  @override
  Future<void> prepareSpeech(void Function(double) progress) =>
      speech.prepare(progress);
  @override
  void removeRecording() {
    recording = null;
    _projectNarration = const [];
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

  Object? _choiceVersion;
  ProjectPlan? _choicePlan;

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
    _projectNarration = List.unmodifiable(result);
    _audioVersion = version;
    _audioPlan = _choicePlan;
    recording = null;
    return _projectNarration;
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
    _projectNarration = const [];
    return next;
  }

  @override
  Object captureVersion() => _ProjectVersion(
    editor.state.project,
    editor.documentEpoch,
    editor.state.revision,
    editor.state.scene.id,
    Set.unmodifiable(editor.state.selection),
  );
  @override
  bool isCurrent(Object version) =>
      version is _ProjectVersion &&
      !editor.isClosed &&
      editor.state.project.id == _projectId &&
      editor.state.project.settings.size == _canvas &&
      identical(version.project, editor.state.project) &&
      version.epoch == editor.documentEpoch &&
      version.revision == editor.state.revision &&
      (_editScope == DirectorEditScope.request ||
          version.sceneId == editor.state.scene.id) &&
      (_editScope != DirectorEditScope.selection ||
          (version.selection.length == editor.state.selection.length &&
              version.selection.containsAll(editor.state.selection)));

  @override
  Map<String, dynamic> context() {
    final project = editor.state.project;
    if (project.id != _projectId || project.settings.size != _canvas) {
      throw const FormatException(directorChangedScopeMessage);
    }
    if (project.scenes.fold<int>(0, (n, s) => n + s.graphics.length) >
        directorMaxElements) {
      throw const FormatException('Project exceeds director context limit');
    }
    final currentPlan = identical(_preparedPlan?.project, project)
        ? _preparedPlan
        : identical(editor.state.plan?.project, project)
        ? editor.state.plan
        : null;
    return {
      'projectId': project.id,
      if (_automaticBackup != null) 'automaticOriginalBackup': _automaticBackup,
      'activeSceneId': editor.state.scene.id,
      'selectedGraphicIds': editor.state.selection.toList(),
      'editScope': _editScope.name,
      'title': project.title,
      'canvas': {
        'width': project.settings.size.width,
        'height': project.settings.size.height,
      },
      'duration': currentPlan?.duration,
      'sceneTimes': [
        for (final segment in currentPlan?.segments ?? <SceneSegment>[])
          {
            'sceneId': segment.plan.scene.id,
            'start': segment.contentStart,
            'end': segment.end,
          },
      ],
      'recording': _projectNarration.isNotEmpty
          ? {
              'source': 'projectTimeline',
              'operation': 'replace_drawings_or_explicit_automatic_reflow',
              'requiresRefresh':
                  _audioVersion == null || !isCurrent(_audioVersion!),
              'transcript': _projectNarration.map((n) => n.text).join(' '),
              'scenes': [
                for (final n in _projectNarration)
                  {
                    'sceneId': n.source.scene.id,
                    'start': n.source.start,
                    'duration': n.source.duration,
                    'transcript': n.text,
                    'clips': [
                      for (final c in n.source.clips)
                        {
                          'name': c.clip.name,
                          'start': c.start,
                          'duration': c.duration,
                        },
                    ],
                  },
              ],
            }
          : recording == null
          ? null
          : {
              'name': recording!.clip.clip.name,
              'duration': recording!.clip.sourceDuration,
              'transcript': recording!.text,
            },
      'scenes': [
        for (final s in project.scenes)
          {
            'id': s.id,
            'name': s.name,
            'hold': s.holdDuration,
            'hasAudio': s.audioClips.isNotEmpty,
            'cameraFocus': s.sourceJson[directorFocusKey],
            'narration': s.sourceJson['MBSketchStudio'] is Map
                ? (s.sourceJson['MBSketchStudio'] as Map)['narration']
                : null,
            'cameras': [for (final c in s.cameras) c.toJson()],
            'elements': [
              for (final g in s.graphics)
                {
                  'id': g.id,
                  'artworkRevisionIssue': directorArtworkRevisionIssue(g),
                  'kind': g.text != null
                      ? 'text'
                      : g.sourceJson['FlutterConnection'] is Map
                      ? 'connector'
                      : rasterArtwork(g) != null
                      ? 'image'
                      : 'vector',
                  'name': g.name,
                  'text': g.text,
                  'x': g.x,
                  'y': g.y,
                  'width': g.width,
                  'height': g.height,
                  'fontSize': g.fontSize,
                  'color':
                      '#${(g.color & 0xffffff).toRadixString(16).padLeft(6, '0')}',
                  'bold': g.bold,
                  'italic': g.italic,
                  'rotation': g.rotation * 180 / math.pi,
                  'delay': g.delay,
                  'duration': g.duration,
                  'locked': g.locked,
                  'visible': g.visible,
                  'groupId': g.groupId,
                  'synchronized': g.sourceJson[graphicSyncKey] is Map,
                  'hasRichText': g.formatRuns.isNotEmpty,
                },
            ],
          },
      ],
    };
  }

  Future<bool> _commit(
    DoodleProject next,
    Object version,
    bool Function() active, {
    int? sceneIndex,
    ProjectPlan? preserveTimeline,
    Map<String, double> sceneDurations = const {},
  }) async {
    if (!active() || !isCurrent(version)) return false;
    if (identical(next, editor.state.project)) return true;
    next = embedSceneDesignProfiles(next, next.scenes);
    // Prepare through the shared renderer before accepting a document change.
    final plan = await ProjectPlan.build(next, editor.artworks);
    if (!active() || !isCurrent(version)) return false;
    if (plan.segments.any(
      (s) =>
          sceneDurations.containsKey(s.plan.scene.id) &&
          (s.plan.duration - sceneDurations[s.plan.scene.id]!).abs() >
              syncTimeTolerance,
    )) {
      throw const FormatException('Recording boundaries need review');
    }
    if (preserveTimeline != null &&
        (plan.segments.length != preserveTimeline.segments.length ||
            plan.segments.indexed.any((entry) {
              final before = preserveTimeline.segments[entry.$1],
                  after = entry.$2;
              return before.plan.scene.id != after.plan.scene.id ||
                  (before.contentStart - after.contentStart).abs() >
                      syncTimeTolerance ||
                  (before.end - after.end).abs() > syncTimeTolerance;
            }))) {
      throw const FormatException(
        'Generated drawings would change the project timing. No scenes were changed.',
      );
    }
    editor.change(next, sceneIndex: sceneIndex);
    _preparedPlan = plan;
    return true;
  }

  @override
  Future<DirectorToolResult> execute(
    DirectorCommand command,
    Object version,
    bool Function() active,
    void Function(String) progress,
  ) async {
    if (!active() || !isCurrent(version)) return _failed('stale_project');
    final source = editor.state.project;
    final args = command.arguments;
    try {
      switch (command.action) {
        case 'direct_video':
          return await _directVideo(
            source,
            version,
            active,
            progress,
            checkedText(args['brief'], directorMaxBrief, empty: true),
          );
        case 'create_video':
          progress('Planning complete scenes…');
          final reference = _styleReference;
          final artworkMode = _artworkMode(args);
          final referenceImages =
              artworkMode == DirectorArtworkMode.referenceImage ||
              (reference != null && artworkMode != DirectorArtworkMode.vector);
          final revision = artworkRevision;
          if (referenceImages &&
              reference == null &&
              (revision?.images == null ||
                  !await revision!.images!.available())) {
            return _failed(
              'Reference-style image generation is unavailable. No artwork was changed. Choose vector artwork explicitly or retry with image generation available.',
            );
          }
          final script = checkedText(
            args['script'],
            directorMaxInput,
            empty: true,
          );
          final brief = checkedText(args['brief'], 2000, empty: true);
          final projectNarration = _projectNarration;
          final effective = projectNarration.isNotEmpty
              ? projectNarration.map((n) => n.text).join(' ')
              : recording?.text ?? script;
          if (effective.trim().isEmpty) {
            return _failed('script_or_recording_required');
          }
          // Recording is the timing/content authority. A differing script may
          // be used only after the user has corrected/replaced the recording.
          if ((recording != null || projectNarration.isNotEmpty) &&
              script.isNotEmpty &&
              searchText(script) != searchText(effective)) {
            return _failed('script_does_not_match_recording');
          }
          if (projectNarration.isNotEmpty) {
            return await _replaceProjectDrawings(
              source,
              version,
              active,
              progress,
              narration: projectNarration,
              brief: brief,
              reference: reference,
              artworkMode: artworkMode,
            );
          }
          if (reference != null && artworkMode != DirectorArtworkMode.vector) {
            return await _createVisualVideo(
              source,
              version,
              active,
              progress,
              script: effective,
              brief: brief,
              reference: reference,
            );
          }
          await _prepareStudioProfile();
          await studio.plan(effective, brief);
          if (!active() || !isCurrent(version)) return _failed('stale_project');
          if (studio.state.document.script != effective ||
              studio.state.document.scenes.isEmpty ||
              studio.state.document.brief != brief) {
            return _failed('scene_planning_failed');
          }
          final doc = studio.state.document;
          if (referenceImages &&
              doc.scenes.fold<int>(
                    0,
                    (n, s) => n + s.elements.where((e) => !e.isText).length,
                  ) >
                  directorRevisionLimit) {
            return _failed('reference_artwork_batch_exceeds_limit');
          }
          final resultingElements =
              source.scenes.fold<int>(0, (n, s) => n + s.graphics.length) +
              doc.scenes.fold<int>(
                0,
                (n, s) => n + s.elements.length + s.links.length,
              );
          if (resultingElements > directorMaxElements) {
            return _failed('scene_plan_exceeds_director_context_limit');
          }
          if (doc.scenes.any(
            (s) => source.scenes.any((old) => old.id == s.id),
          )) {
            return _failed('these_scenes_are_already_in_the_project');
          }
          // Validate speech partitioning before consuming drawing requests.
          final parts = recording == null
              ? null
              : partitionDirectorRecording(
                  recording!,
                  doc.scenes.map((s) => s.narration).toList(),
                );
          final scenes = <Scene>[];
          final synchronizationNotes = <Map<String, Object?>>[];
          final referenceStyledIds = <String>[];
          for (var i = 0; i < doc.scenes.length; i++) {
            if (!active() || !isCurrent(version)) {
              return _failed('stale_project');
            }
            progress('Generating scene drawings…');
            studio.select(i);
            await studio.generateScene();
            if (!active() || !isCurrent(version)) {
              return _failed('stale_project');
            }
            final current = studio.state.document;
            if (!current.ready(current.scenes[i])) {
              return _failed('drawing_generation_failed');
            }
            var scene = current.buildScene(
              current.scenes[i],
              source.settings.size,
            );
            if (referenceImages) {
              progress(
                'Generating reference-style artwork. This may take several minutes; you can stop.',
              );
              final graphics = <Graphic>[];
              for (final graphic in scene.graphics) {
                if (!active() || !isCurrent(version)) {
                  return _failed('stale_project');
                }
                if (graphic.text != null ||
                    graphic.sourceJson['FlutterConnection'] is Map) {
                  graphics.add(graphic);
                  continue;
                }
                graphics.add(
                  await revision!.revise(
                    graphic,
                    instruction: brief,
                    model: studio.state.model,
                    effort: studio.state.effort,
                    style: current.drawingStyle,
                    reference: reference,
                    profile: _profile,
                    mode: artworkMode,
                    entrance: source.settings.entrance,
                    active: () => active() && isCurrent(version),
                  ),
                );
                referenceStyledIds.add(graphic.id);
              }
              scene = scene.copyWith(graphics: graphics);
            }
            if (parts != null) {
              // New, uncommitted artwork has no manual timing to retain. Seed
              // a minimal drawing lane so the shared scheduler derives timing
              // from speech. Zero-duration artwork at zero is intentionally
              // treated as already present by the existing sync policy.
              scene = scene.copyWith(
                graphics: [
                  for (final g in scene.graphics)
                    g.copyWith(
                      duration: WhiteboardSyncPolicy.minDrawingSeconds,
                      delay: 0,
                    ),
                ],
                audioClips: [parts[i].clip],
                holdDuration: 0,
                transitionOverride: 1,
              );
              progress('Synchronizing drawings with the recording…');
              final synchronized = await _synchronized(
                source.copyWith(scenes: [scene]),
                0,
                current.scenes[i].narration,
                active,
                transcript: parts[i].transcript,
              );
              final fitted = fitDirectorRecordingScene(
                synchronized.scene,
                parts[i].clip.duration,
                minEntranceSeconds:
                    source.settings.entrance == Entrance.handDrawn ? 0 : .1,
              );
              scene = fitted.scene;
              synchronizationNotes.addAll([
                for (final note in [...synchronized.notes, ...fitted.notes])
                  {'sceneId': scene.id, ...note},
              ]);
            }
            scenes.add(scene);
          }
          final next = source.copyWith(scenes: [...source.scenes, ...scenes]);
          if (!await _commit(
            next,
            version,
            active,
            sceneIndex: source.scenes.length,
          )) {
            return _failed('stale_project');
          }
          return DirectorToolResult({
            'ok': true,
            'sceneIds': scenes.map((s) => s.id).toList(),
            'synchronizedWithRecording': parts != null,
            'synchronizationNotes': synchronizationNotes,
            'referenceStyledGraphicIds': referenceStyledIds,
            if (referenceImages) 'artworkRendering': 'Per-subject reference images retain texture; native text/connectors stay editable. Images use the existing raster reveal, not synthetic pen strokes.',
            'undoSteps': 1,
          });
        case 'edit_scene':
          if (args['move'] != null) {
            return _failed('use_move_layers_for_drawing_order');
          }
          progress('Applying scene edits…');
          if ((_editScope != DirectorEditScope.request &&
                  args['sceneId'] != editor.state.scene.id) ||
              (_editScope == DirectorEditScope.selection &&
                  const ['name', 'hold', 'camera'].any(args.containsKey))) {
            return _failed('element_outside_requested_scope');
          }
          for (final value in checkedList(
            args['edits'] ?? [],
            directorMaxElements,
          )) {
            final edit = object(value);
            if (!_scopeAllows(
              checkedText(args['sceneId'], 100),
              checkedText(edit['graphicId'], 100),
            )) {
              return _failed('element_outside_requested_scope');
            }
          }
          final next = editDirectorScene(source, args);
          return DirectorToolResult({
            'ok': await _commit(next, version, active),
            'changed': !identical(next, source),
          });
        case 'revise_elements':
          final sceneId = checkedText(args['sceneId'], 100);
          final index = source.scenes.indexWhere((s) => s.id == sceneId);
          if (index < 0) return _failed('unknown_scene');
          final ids = checkedList(
            args['ids'],
            directorRevisionLimit,
          ).map((v) => checkedText(v, 100)).toList();
          if (ids.isEmpty || ids.toSet().length != ids.length) {
            return _failed('invalid_revision_scope');
          }
          final instruction = checkedText(args['instruction'], 2000);
          final scene = source.scenes[index];
          final byId = {for (final g in scene.graphics) g.id: g};
          if (byId.length != scene.graphics.length) {
            return _failed('duplicate_elements');
          }
          final revision =
              artworkRevision ??
              DirectorArtworkRevision(studio.ai, editor.artworks);
          final nativeEdits = checkedList(
            args['edits'] ?? [],
            directorMaxElements,
          ).map(object).toList();
          // Validate the complete batch before inference. It cannot partially
          // overwrite a saved project when a later target is invalid/protected.
          for (final id in ids) {
            final g = byId[id];
            if (g == null || !_scopeAllows(sceneId, id)) {
              return _failed('element_outside_requested_scope');
            }
            final issue = directorArtworkRevisionIssue(g);
            if (issue != null) return _failed(issue);
          }
          for (final edit in nativeEdits) {
            final native = byId[checkedText(edit['graphicId'], 100)];
            if (native == null ||
                (native.text == null &&
                    native.sourceJson['FlutterConnection'] is! Map) ||
                !const [
                  'color',
                  'bold',
                  'italic',
                  'fontSize',
                  'text',
                ].contains(edit['property'])) {
              return _failed('invalid_native_revision');
            }
            if (!_scopeAllows(sceneId, checkedText(edit['graphicId'], 100))) {
              return _failed('element_outside_requested_scope');
            }
          }
          final validated = editDirectorScene(source, {
            'sceneId': sceneId,
            'edits': nativeEdits,
          });
          final graphics = [...validated.scenes[index].graphics];
          final style = _styleReference;
          final artworkMode = _artworkMode(args);
          progress(
            style != null && artworkMode != DirectorArtworkMode.vector
                ? 'Generating reference-style artwork. This may take several minutes; you can stop.'
                : 'Revising the requested artwork…',
          );
          for (final id in ids) {
            if (!active() || !isCurrent(version)) {
              return _failed('stale_project');
            }
            final at = graphics.indexWhere((g) => g.id == id);
            graphics[at] = await revision.revise(
              graphics[at],
              instruction: instruction,
              model: studio.state.model,
              effort: studio.state.effort,
              style: studio.state.document.drawingStyle,
              reference: style,
              profile: _profile,
              mode: artworkMode,
              entrance: source.settings.entrance,
              active: () => active() && isCurrent(version),
            );
            if (!active() || !isCurrent(version)) {
              return _failed('stale_project');
            }
          }
          final next = validated.copyWith(
            scenes: [...validated.scenes]
              ..[index] = validated.scenes[index].copyWith(graphics: graphics),
          );
          if (jsonEncode(next.toJson()) == jsonEncode(source.toJson())) {
            return const DirectorToolResult({
              'ok': true,
              'changed': false,
              'undoSteps': 0,
            });
          }
          return DirectorToolResult({
            'ok': await _commit(next, version, active),
            'graphicIds': ids,
            'undoSteps': 1,
          });
        case 'redraw_element':
          final sceneId = checkedText(args['sceneId'], 100);
          final graphicId = checkedText(args['graphicId'], 100);
          if (!_scopeAllows(sceneId, graphicId)) {
            return _failed('element_outside_requested_scope');
          }
          final instruction = checkedText(args['instruction'], 1000);
          final index = source.scenes.indexWhere((s) => s.id == sceneId);
          if (index < 0) return _failed('unknown_scene');
          final scene = source.scenes[index];
          final at = scene.graphics.indexWhere((g) => g.id == graphicId);
          if (at < 0) return _failed('unknown_element');
          final graphic = scene.graphics[at];
          if (graphic.locked ||
              !graphic.visible ||
              graphic.svg == null ||
              rasterArtwork(graphic) != null ||
              graphic.text != null) {
            return _failed('protected_or_non_vector_element');
          }
          final assetId = graphic.sourceJson['StudioAssetId'];
          final drafts = studio.state.document.scenes;
          final draftIndex = drafts.indexWhere(
            (s) => s.elements.any((e) => !e.isText && e.assetId == assetId),
          );
          if (assetId is! String || assetId.isEmpty || draftIndex < 0) {
            return _failed('drawing_is_not_in_the_current_director_draft');
          }
          final originalAsset = studio.state.document.assets[assetId];
          if (originalAsset == null || graphic.svg != originalAsset.svg) {
            return _failed(
              'drawing_has_manual_changes_outside_the_director_draft',
            );
          }
          final elementIndex = drafts[draftIndex].elements.indexWhere(
            (e) => !e.isText && e.assetId == assetId,
          );
          studio.select(draftIndex);
          progress('Revising the selected drawing…');
          await studio.redrawElement(elementIndex, instruction);
          if (!active() || !isCurrent(version)) return _failed('stale_project');
          final revised =
              studio.state.document.scenes[draftIndex].elements[elementIndex];
          final asset = studio.state.document.assetFor(revised);
          if (asset == null || asset.id == assetId) {
            return _failed('drawing_revision_failed_or_unchanged');
          }
          final replacement = graphic.copyWith(
            svg: asset.svg,
            sourceJson: {...graphic.sourceJson, 'StudioAssetId': asset.id},
          );
          final next = source.copyWith(
            scenes: [...source.scenes]
              ..[index] = scene.copyWith(
                graphics: [...scene.graphics]..[at] = replacement,
              ),
          );
          return DirectorToolResult({
            'ok': await _commit(next, version, active),
            'graphicId': graphic.id,
          });
        case 'move_layers':
          final id = checkedText(args['sceneId'], 100);
          if (checkedList(
            args['ids'],
            directorMaxElements,
          ).any((value) => !_scopeAllows(id, checkedText(value, 100)))) {
            return _failed('element_outside_requested_scope');
          }
          final index = source.scenes.indexWhere((s) => s.id == id);
          if (index < 0) return _failed('unknown_scene');
          final next = editDirectorScene(source, {
            'sceneId': id,
            'move': {
              'ids': args['ids'],
              'placement': args['placement'],
              if (args['reference'] != null) 'reference': args['reference'],
              if (args['position'] != null) 'position': args['position'],
            },
          });
          final prepared = await ProjectPlan.build(next, editor.artworks);
          if (!active() || !isCurrent(version)) return _failed('stale_project');
          editor.selectScene(index);
          final result = editor.applyDrawingOrder(
            sceneId: id,
            documentEpoch: editor.documentEpoch,
            sourceOrder: source.scenes[index].graphics
                .map((g) => g.id)
                .toList(),
            resultOrder: next.scenes[index].graphics.map((g) => g.id).toList(),
          );
          if (result == DrawingOrderCommitResult.applied) {
            _preparedPlan = prepared;
          }
          return DirectorToolResult({
            'ok':
                result == DrawingOrderCommitResult.applied ||
                result == DrawingOrderCommitResult.unchanged,
            'changed': result == DrawingOrderCommitResult.applied,
          });
        case 'reorder_scenes':
          if (_editScope != DirectorEditScope.request) {
            return _failed('scope_does_not_allow_scene_reordering');
          }
          final next = reorderDirectorScenes(source, args);
          return DirectorToolResult({
            'ok': await _commit(
              next,
              version,
              active,
              sceneIndex: next.scenes.indexWhere(
                (s) => s.id == editor.state.scene.id,
              ),
            ),
            'changed': !identical(next, source),
          });
        case 'inspect_frame':
          progress('Rendering a review frame…');
          final plan = await ProjectPlan.build(source, editor.artworks);
          final time = checkedNumber(args['time'], 0, plan.duration);
          final image = await DoodleRenderer(editor.artworks).frame(
            plan,
            time,
            scale: directorReviewEdge / source.settings.size.longestSide,
          );
          try {
            final bytes = await image.toByteData(format: ImageByteFormat.png);
            if (!active() || !isCurrent(version)) {
              return _failed('stale_project');
            }
            final segment = plan.segments
                .where((s) => time >= s.contentStart && time <= s.end)
                .lastOrNull;
            if (segment != null) {
              _focusFrame = (version: version, sceneId: segment.plan.scene.id);
            }
            return DirectorToolResult(
              {'ok': true, 'time': time, 'duration': plan.duration},
              image: bytes!.buffer.asUint8List(
                bytes.offsetInBytes,
                bytes.lengthInBytes,
              ),
            );
          } finally {
            image.dispose();
          }
        case 'synchronize_scene':
          if (_editScope == DirectorEditScope.selection ||
              (_editScope == DirectorEditScope.scene &&
                  args['sceneId'] != editor.state.scene.id)) {
            return _failed('synchronization_requires_whole_requested_scene');
          }
          final id = checkedText(args['sceneId'], 100);
          final index = source.scenes.indexWhere((s) => s.id == id);
          if (index < 0) return _failed('unknown_scene');
          if (source.scenes[index].audioClips.isEmpty) {
            return _failed('scene_recording_required');
          }
          if (!await speech.ready()) {
            return _failed('prepare_speech_model_in_scene_sync');
          }
          progress('Synchronizing drawings with the recording…');
          final synchronized = await _synchronized(
            source,
            index,
            checkedText(args['script'] ?? '', directorMaxInput, empty: true),
            active,
          );
          final next = source.copyWith(
            scenes: [...source.scenes]..[index] = synchronized.scene,
          );
          return DirectorToolResult({
            'ok': await _commit(next, version, active),
            'synchronizationNotes': synchronized.notes,
          });
        case 'inspect_scene_timing':
          final id = checkedText(args['sceneId'], 100);
          if (!source.scenes.any((s) => s.id == id)) {
            return _failed('unknown_scene');
          }
          final page = args['firstWord'] ?? 0;
          if (page is! int || page < 0) {
            return _failed('Invalid camera focus request.');
          }
          var reading = _focusReading;
          if (reading == null ||
              !isCurrent(reading.version) ||
              reading.narration.source.scene.id != id) {
            if (!await speech.ready()) {
              return _failed('prepare_speech_model_in_scene_sync');
            }
            progress('Reading current scene speech…');
            final choices = await projectAudio(active);
            final choice = choices.where((s) => s.scene.id == id).firstOrNull;
            if (choice == null) return _failed('scene_recording_required');
            final transcripts = <SpeechTranscript>[];
            for (final clip in choice.clips) {
              transcripts.add(await speech.analyze(clip, language: 'auto'));
              if (!active() || !isCurrent(version)) {
                return _failed('stale_project');
              }
            }
            reading = (
              id: newId(),
              version: version,
              narration: DirectorProjectNarration(choice, transcripts),
            );
            _focusReading = reading;
          }
          final words = reading.narration.transcript.words;
          if (page >= words.length) {
            return _failed('Invalid camera focus request.');
          }
          final end = math.min(words.length, page + directorSpeechPageWords);
          return DirectorToolResult({
            'ok': true,
            'inspectionId': reading.id,
            'sceneId': id,
            'start': reading.narration.source.start,
            'duration': reading.narration.source.duration,
            'totalWords': words.length,
            'nextWord': end < words.length ? end : null,
            'words': [
              for (var i = page; i < end; i++)
                {'index': i, ...words[i].toJson()},
            ],
            'focus': source.scenes
                .firstWhere((s) => s.id == id)
                .sourceJson[directorFocusKey],
          });
        case 'focus_scene':
          final id = checkedText(args['sceneId'], 100);
          if (_editScope == DirectorEditScope.selection ||
              (_editScope == DirectorEditScope.scene &&
                  id != editor.state.scene.id)) {
            return _failed('synchronization_requires_whole_requested_scene');
          }
          final index = source.scenes.indexWhere((s) => s.id == id);
          if (index < 0) return _failed('unknown_scene');
          final reading = _focusReading;
          if (args['operation'] != 'clear' &&
              (reading == null ||
                  reading.id != args['inspectionId'] ||
                  !isCurrent(reading.version) ||
                  reading.narration.source.scene.id != id ||
                  _focusFrame?.sceneId != id ||
                  !isCurrent(_focusFrame!.version))) {
            return _failed(
              'Read current scene speech before focusing the camera.',
            );
          }
          final plan = identical(editor.state.plan?.project, source)
              ? editor.state.plan!
              : await ProjectPlan.build(source, editor.artworks);
          if (!active() || !isCurrent(version)) return _failed('stale_project');
          final candidate = focusDirectorScene(
            scene: source.scenes[index],
            canvas: _canvas,
            duration: plan.segments[index].plan.duration,
            availability: {
              for (final g in plan.segments[index].plan.graphics)
                g.graphic.id: (
                  revealStart: g.start,
                  revealedAt: g.start + g.duration,
                  visibleUntil:
                      g.exit?.start ?? plan.segments[index].plan.duration,
                ),
            },
            args: args,
            transcript: args['operation'] == 'clear'
                ? null
                : reading!.narration.transcript,
          );
          final changed = !identical(candidate, source.scenes[index]);
          final next = changed
              ? source.copyWith(scenes: [...source.scenes]..[index] = candidate)
              : source;
          return DirectorToolResult({
            'ok': await _commit(next, version, active, preserveTimeline: plan),
            'changed': changed,
            'focus': candidate.sourceJson[directorFocusKey],
          });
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

  Future<DirectorToolResult> _directVideo(
    DoodleProject source,
    Object version,
    bool Function() active,
    void Function(String) progress,
    String brief,
  ) async {
    final production = visualProduction,
        reference = _styleReference,
        store = backups;
    if (production == null || reference == null || store == null) {
      return _failed(
        'Automatic direction needs audio, a style reference and original-project backup support.',
      );
    }
    final selected = _projectNarration;
    if (selected.isEmpty && recording == null) {
      return _failed('Attach narration before automatic direction.');
    }
    var first = source.scenes.length, last = first - 1;
    var removedEmptySceneIds = const <String>[];
    var replacedSilentSceneIds = const <String>[];
    if (selected.isNotEmpty) {
      if (_audioVersion == null || !isCurrent(_audioVersion!)) {
        return _failed(directorProjectAudioChanged);
      }
      final scope = DirectorAutomaticScope(
        source,
        selected.map((n) => n.source.scene.id).toSet(),
      );
      first = scope.first;
      last = scope.last;
      removedEmptySceneIds = scope.removedEmptySceneIds;
      replacedSilentSceneIds = scope.replacedSilentSceneIds;
    }
    bool current() => active() && isCurrent(version);
    progress('Saving the original project before automatic direction…');
    final backup = await store.write(source);
    _automaticBackup = backup;
    if (!current()) return _failed('stale_project');
    final narration = <DirectorProjectNarration>[];
    if (selected.isEmpty) {
      final r = recording!;
      narration.add(
        DirectorProjectNarration(
          DirectorProjectAudioScene(
            scene: Scene(),
            start: 0,
            duration: r.clip.duration,
            clips: [r.clip],
          ),
          [r.transcript],
        ),
      );
    } else {
      // Automatic reflow deliberately reads each complete original trim, rather
      // than truncating it to obsolete drawing/camera boundaries as create_video
      // must do. Keep clip order and internal silence; discard placement gaps.
      for (final input in selected) {
        final clips = <SceneAudioClip>[];
        final transcripts = <SpeechTranscript>[];
        final originals = [...input.source.scene.audioClips]
          ..sort((a, b) => a.start.compareTo(b.start));
        for (final original in originals) {
          if (original.clip.volume == 0) continue;
          final duration = original.sourceDuration > 0
              ? original.sourceDuration
              : (await waveforms.load(original.clip.data)).duration;
          if (!current()) return _failed('stale_project');
          final clip = SceneAudioClip(
            id: original.id,
            clip: original.clip,
            start: original.start,
            sourceDuration: duration,
          );
          if (!clip.duration.isFinite || clip.duration <= 0) {
            throw const FormatException('Invalid audio timing.');
          }
          clips.add(clip);
          final cached = input.source.clips.indexWhere(
            (c) =>
                c.id == clip.id &&
                c.start == clip.start &&
                c.clip.trimStart == clip.clip.trimStart &&
                c.duration == clip.duration,
          );
          transcripts.add(
            cached >= 0
                ? input.transcripts[cached]
                : await speech.analyze(clip, language: 'auto'),
          );
          if (!current()) return _failed('stale_project');
        }
        narration.add(
          DirectorProjectNarration(
            DirectorProjectAudioScene(
              scene: input.source.scene,
              start: input.source.start,
              duration: input.source.duration,
              clips: clips,
            ),
            transcripts,
          ),
        );
      }
    }
    final track = DirectorNarrationTrack(narration);
    final identity = await compute(directorVisualProductionIdentity, {
      'script': track.text,
      'direction': brief,
      'recording': jsonEncode(
        narration.map((n) => n.transcript.fingerprint).toList(),
      ),
      'reference': reference.png,
      if (_profile != null) 'designProfile': _profile!.toJson(),
    });
    if (!current()) return _failed('stale_project');
    if (source.scenes.any(
      (s) =>
          s.sourceJson[directorStoryKey] is Map &&
          (s.sourceJson[directorStoryKey] as Map)['identity'] == identity,
    )) {
      return _failed('these_scenes_are_already_in_the_project');
    }
    final result =
        await DirectorAutomaticProduction(
          DirectorStoryPlanner(studio.ai),
          production,
          DirectorBoardIntegrity(editor.artworks, production.vectorizer),
          DirectorAttentionReview(studio.ai, editor.artworks),
        ).run(
          source: source,
          track: track,
          reference: reference,
          profile: _profile,
          direction: brief,
          model: studio.state.model,
          providedSourceMaterial: _sourceMaterial,
          effort: studio.state.effort,
          backup: backup,
          identity: identity,
          preparations: preparations,
          spending: spending,
          active: current,
          progress: progress,
          synchronize: (scene, audio) => _synchronized(
            source.copyWith(scenes: [scene]),
            0,
            audio.transcript.words.map((w) => w.text).join(' '),
            current,
            transcript: audio.transcript,
            transcriptsByClip: audio.byClip,
          ),
        );
    final generated = [...result.scenes];
    if (selected.isNotEmpty) {
      generated[generated.length - 1] = generated.last.copyWith(
        transitionOverride: source.scenes[last].transitionOverride,
      );
    }
    final next = source.copyWith(
      scenes: [
        ...source.scenes.take(first),
        ...generated,
        ...source.scenes.skip(last + 1),
      ],
    );
    if (next.scenes.fold<int>(0, (n, s) => n + s.graphics.length) >
        directorMaxElements) {
      throw const FormatException('Too many generated elements.');
    }
    if (!await _commit(
      next,
      version,
      active,
      sceneIndex: first,
      sceneDurations: {
        for (final scene in generated)
          scene.id:
              (scene.sourceJson[directorStoryKey] as Map)['duration'] as double,
      },
    )) {
      return _failed('stale_project');
    }
    return DirectorToolResult({
      'ok': true,
      'backup': backup,
      'productionPipeline': 'reference-studio-automatic-storyboard',
      'sceneIds': generated.map((s) => s.id).toList(),
      'recordingDuration': track.duration,
      'timelineRebuilt': true,
      'reusedReviewedStoryboard': result.reusedStoryboard,
      'reusedReviewedBoardIds': result.reusedBoardIds.toList(),
      'reusedPendingBoardIds': result.reusedPendingBoardIds.toList(),
      'removedEmptySceneIds': removedEmptySceneIds,
      'replacedSilentSceneIds': replacedSilentSceneIds,
      'synchronizationNotes': result.notes,
      'returningBoardsAppearIntact': true,
      'sourceAudioPreserved': true,
    });
  }

  Future<DirectorToolResult> _replaceProjectDrawings(
    DoodleProject source,
    Object version,
    bool Function() active,
    void Function(String) progress, {
    required List<DirectorProjectNarration> narration,
    required String brief,
    required DirectorReference? reference,
    required DirectorArtworkMode? artworkMode,
  }) async {
    if (_audioVersion == null ||
        !isCurrent(_audioVersion!) ||
        _audioPlan == null ||
        !identical(_audioPlan!.project, source)) {
      return _failed(directorProjectAudioChanged);
    }
    // Replacing artwork is explicit, but the established locked/hidden policy
    // still applies. Reject the entire batch before consuming image requests.
    if (narration.any(
      (n) => n.source.scene.graphics.any((g) => g.locked || !g.visible),
    )) {
      return _failed(
        'Selected scenes contain locked or hidden drawings. Unlock or show them before replacing the drawings.',
      );
    }
    final useReference =
        reference != null && artworkMode != DirectorArtworkMode.vector;
    if (artworkMode == DirectorArtworkMode.referenceImage &&
        reference == null) {
      return _failed(
        'Attach a style reference before generating project scenes in reference-image mode.',
      );
    }
    if (useReference && visualProduction == null) {
      return _failed(
        'Visual scene production is unavailable. No artwork was changed.',
      );
    }
    final replacements = <String, Scene>{};
    final notes = <Map<String, Object?>>[];
    for (final input in narration) {
      if (!active() || !isCurrent(version)) return _failed('stale_project');
      final original = input.source.scene;
      final transcript = input.transcript;
      final identity = await compute(directorVisualProductionIdentity, {
        'script': input.text,
        'direction': brief,
        'recording': transcript.fingerprint,
        'reference': useReference ? reference.png : Uint8List(0),
        if (_profile != null) 'designProfile': _profile!.toJson(),
      });
      if (!active() || !isCurrent(version)) return _failed('stale_project');
      if (original.sourceJson[directorVisualProductionKey] == identity) {
        return _failed('these_scenes_are_already_in_the_project');
      }
      late Scene generated;
      if (useReference) {
        final result = await visualProduction!.produce(
          profile: _profile,
          model: studio.state.model,
          script: input.text,
          direction: brief,
          reference: reference.png,
          canvas: source.settings.size,
          sceneCount: 1,
          words: transcript.words.map((w) => w.text).toList(),
          timings: transcript.words
              .map((w) => ReferenceWordTiming(w.start, w.end))
              .toList(),
          active: () => active() && isCurrent(version),
          progress: progress,
          validateNarration: (parts) {
            if (parts.length != 1 ||
                searchText(parts.single) != searchText(input.text)) {
              throw const FormatException(
                'Narration does not match the recording',
              );
            }
          },
        );
        generated = result.scenes.single;
      } else {
        // Existing scene boundaries are user-owned. This path uses Script
        // Studio's normal planner/generator, with a checked single-board plan.
        await _prepareStudioProfile();
        await studio.plan(input.text, brief, sceneCount: 1);
        if (!active() || !isCurrent(version)) return _failed('stale_project');
        final doc = studio.state.document;
        if (doc.script != input.text ||
            doc.brief != brief ||
            doc.scenes.length != 1 ||
            searchText(doc.scenes.single.narration) != searchText(input.text)) {
          return _failed(
            'Project narration needs one complete board per selected scene. No scenes were changed.',
          );
        }
        studio.select(0);
        await studio.generateScene();
        final ready = studio.state.document;
        if (!ready.ready(ready.scenes.single)) {
          return _failed('drawing_generation_failed');
        }
        generated = ready.buildScene(ready.scenes.single, source.settings.size);
      }
      if (!active() || !isCurrent(version)) return _failed('stale_project');
      // Retain the actual source scene identity, audio placements and cameras.
      // Only drawings and their synchronization metadata are replaced.
      var scene = original.copyWith(
        graphics: [
          for (final g in generated.graphics)
            g.copyWith(
              duration: WhiteboardSyncPolicy.minDrawingSeconds,
              delay: 0,
            ),
        ],
        audioClips: input.source.clips,
        holdDuration: 0,
        sourceJson: {
          for (final entry in original.sourceJson.entries)
            if (entry.key != sceneSyncKey) entry.key: entry.value,
          ...generated.sourceJson,
          directorVisualProductionKey: identity,
        },
      );
      progress('Synchronizing drawings with the recording…');
      final synchronized = await _synchronized(
        source.copyWith(scenes: [scene]),
        0,
        input.text,
        active,
        transcript: transcript,
        transcriptsByClip: {
          for (var i = 0; i < input.source.clips.length; i++)
            input.source.clips[i].id: input.transcripts[i],
        },
      );
      final fitted = fitDirectorRecordingScene(
        synchronized.scene,
        input.source.duration,
        minEntranceSeconds: source.settings.entrance == Entrance.handDrawn
            ? 0
            : .1,
      );
      scene = fitted.scene.copyWith(audioClips: original.audioClips);
      replacements[original.id] = scene;
      notes.addAll([
        for (final note in [...synchronized.notes, ...fitted.notes])
          {'sceneId': original.id, ...note},
      ]);
    }
    final next = source.copyWith(
      scenes: [
        for (final scene in source.scenes) replacements[scene.id] ?? scene,
      ],
    );
    if (next.scenes.fold<int>(0, (n, s) => n + s.graphics.length) >
        directorMaxElements) {
      return _failed('scene_plan_exceeds_director_context_limit');
    }
    if (!await _commit(
      next,
      version,
      active,
      preserveTimeline: _audioPlan,
      sceneIndex: source.scenes.indexWhere(
        (s) => replacements.containsKey(s.id),
      ),
    )) {
      return _failed('stale_project');
    }
    return DirectorToolResult({
      'ok': true,
      'operation': 'replaced_project_scene_drawings',
      'sceneIds': replacements.keys.toList(),
      'synchronizedWithRecording': true,
      'synchronizationNotes': notes,
      'productionPipeline': useReference ? 'referenceStudio' : 'scriptStudio',
      'referenceStyledGraphicIds': useReference
          ? [
              for (final scene in replacements.values)
                for (final g in scene.graphics) g.id,
            ]
          : <String>[],
      'preservedAudioAndTimeline': true,
      'undoSteps': 1,
    });
  }

  Future<DirectorToolResult> _createVisualVideo(
    DoodleProject source,
    Object version,
    bool Function() active,
    void Function(String) progress, {
    required String script,
    required String brief,
    required DirectorReference reference,
  }) async {
    final production = visualProduction;
    if (production == null) {
      return _failed(
        'Visual scene production is unavailable. No artwork was changed.',
      );
    }
    final audio = recording;
    final identity = await compute(directorVisualProductionIdentity, {
      'script': script,
      'direction': brief,
      'recording': audio?.transcript.fingerprint,
      'reference': reference.png,
      if (_profile != null) 'designProfile': _profile!.toJson(),
    });
    if (!active() || !isCurrent(version)) return _failed('stale_project');
    if (source.scenes.any(
      (scene) => scene.sourceJson[directorVisualProductionKey] == identity,
    )) {
      return _failed('these_scenes_are_already_in_the_project');
    }
    List<DirectorAudioScene>? partitions;
    final result = await production.produce(
      profile: _profile,
      model: studio.state.model,
      script: script,
      direction: brief,
      providedMaterial: _sourceMaterial,
      reference: reference.png,
      canvas: source.settings.size,
      words: audio?.transcript.words.map((w) => w.text).toList(),
      timings: audio?.transcript.words
          .map((w) => ReferenceWordTiming(w.start, w.end))
          .toList(),
      active: () => active() && isCurrent(version),
      progress: progress,
      validateNarration: (narration) {
        if (audio != null) {
          partitions = partitionDirectorRecording(audio, narration);
        }
      },
    );
    if (!active() || !isCurrent(version)) return _failed('stale_project');
    final count =
        source.scenes.fold<int>(0, (n, s) => n + s.graphics.length) +
        result.scenes.fold<int>(0, (n, s) => n + s.graphics.length);
    if (count > directorMaxElements) {
      return _failed('scene_plan_exceeds_director_context_limit');
    }
    final scenes = <Scene>[];
    final notes = <Map<String, Object?>>[];
    for (var i = 0; i < result.scenes.length; i++) {
      if (!active() || !isCurrent(version)) return _failed('stale_project');
      var scene = result.scenes[i].copyWith(
        sourceJson: {
          ...result.scenes[i].sourceJson,
          directorVisualProductionKey: identity,
        },
      );
      if (partitions != null) {
        final part = partitions![i];
        scene = scene.copyWith(
          graphics: [
            for (final graphic in scene.graphics)
              graphic.copyWith(
                duration: WhiteboardSyncPolicy.minDrawingSeconds,
                delay: 0,
              ),
          ],
          audioClips: [part.clip],
          holdDuration: 0,
          transitionOverride: 1,
        );
        progress('Synchronizing drawings with the recording…');
        final synchronized = await _synchronized(
          source.copyWith(scenes: [scene]),
          0,
          result.narration[i],
          active,
          transcript: part.transcript,
        );
        final fitted = fitDirectorRecordingScene(
          synchronized.scene,
          part.clip.duration,
          minEntranceSeconds: source.settings.entrance == Entrance.handDrawn
              ? 0
              : .1,
        );
        scene = fitted.scene;
        notes.addAll([
          for (final note in [...synchronized.notes, ...fitted.notes])
            {'sceneId': scene.id, ...note},
        ]);
      }
      scenes.add(scene);
    }
    if (!await _commit(
      source.copyWith(scenes: [...source.scenes, ...scenes]),
      version,
      active,
      sceneIndex: source.scenes.length,
    )) {
      return _failed('stale_project');
    }
    return DirectorToolResult({
      'ok': true,
      'sceneIds': scenes.map((s) => s.id).toList(),
      'synchronizedWithRecording': partitions != null,
      'synchronizationNotes': notes,
      'referenceStyledGraphicIds': [
        for (final s in scenes)
          for (final g in s.graphics) g.id,
      ],
      'artworkRendering': 'Visual studio full-board generation, element separation and shared vector preparation. Lettering inside artwork remains drawn artwork, not native editable text.',
      'productionPipeline': 'referenceStudio',
      'undoSteps': 1,
    });
  }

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

  static DirectorToolResult _failed(String reason) =>
      DirectorToolResult({'ok': false, 'reason': reason});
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
