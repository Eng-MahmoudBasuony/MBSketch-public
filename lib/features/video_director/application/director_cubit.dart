import 'director_spend_operation.dart';
import '../domain/director_spend.dart';
import '../domain/director_preparation.dart' show directorPreparationChanged;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../../design_profiles/domain/design_profile.dart';
import '../../design_profiles/infrastructure/profile_ai_generation.dart';

import '../../../application/audio_file_reader.dart';
import '../../../domain/connection_clearance.dart'
    show connectionRoutingFailureMessage;

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../script_studio/domain/studio_document.dart';
import '../../script_studio/infrastructure/studio_ai.dart';
import '../domain/director_protocol.dart';
import '../domain/director_session.dart';
import '../domain/director_reference.dart';
import '../domain/director_review_budget.dart';
import '../domain/director_project_audio.dart';
import '../infrastructure/director_images.dart';
import '../infrastructure/director_repository.dart';
import 'director_tools.dart';

enum DirectorIntent { discuss, produce }

class DirectorState {
  const DirectorState({
    required this.session,
    this.busy = false,
    this.loaded = false,
    this.stage = '',
    this.error = '',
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
  final String stage, error, recordingName, transcript;
  final bool speechReady;
  final DirectorIntent intent;
  final List<DirectorReference> references;
  final DirectorEditScope editScope;
  final List<DirectorProjectAudioScene> audioChoices;
  final Set<String> selectedAudioSceneIds;
  final bool projectAudio;
  DirectorState copyWith({
    DirectorSession? session,
    bool? busy,
    bool? loaded,
    String? stage,
    String? error,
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

/// Borrows AI, tools and persistence. Generation epochs reject late replies;
/// busy stays set until work unwinds so a cancelled turn cannot overlap a retry.
class DirectorCubit extends Cubit<DirectorState> {
  DirectorCubit({
    required String projectId,
    required this.ai,
    required this.tools,
    required this.repository,
    required this.model,
    required this.effort,
    this.spending,
  }) : super(DirectorState(session: DirectorSession(projectId: projectId))) {
    _spendSubscription = spending?.changes.listen((value) {
      if (!isClosed) emit(state.copyWith(spending: value));
    });
  }
  final DirectorSpendOperation? spending;
  StreamSubscription<DirectorSpendSnapshot>? _spendSubscription;
  Future<void> changeSpendLimits(DirectorSpendLimits limits) async {
    if (state.busy || isClosed) return;
    try {
      await spending?.authorizeLimits(limits);
    } on FormatException catch (e) {
      if (!isClosed) emit(state.copyWith(error: e.message));
    }
  }

  void startNewSpendOperation() {
    if (state.busy || isClosed) return;
    spending?.startNewOperation();
    emit(state.copyWith(error: ''));
  }

  final StudioAi ai;
  final DirectorTools tools;
  final DirectorRepository repository;
  final String Function() model, effort;
  int _epoch = 0;
  Future<void>? _running;
  Future<void> _writes = Future.value();
  bool _active(int token) => !isClosed && token == _epoch;
  bool get supportsDesignProfiles => tools is DirectorDesignProfileTools;

  Future<void> setProfile(DesignProfile? profile) async {
    if (state.busy || !state.loaded || isClosed || !supportsDesignProfiles) {
      return;
    }
    final snapshot = profile == null
        ? null
        : DesignProfile.fromJson(profile.toJson());
    if (jsonEncode(snapshot?.toJson()) ==
        jsonEncode(state.session.profile?.toJson())) {
      return;
    }
    final token = ++_epoch;
    emit(state.copyWith(busy: true, error: ''));
    final session = state.session.withProfile(snapshot);
    _running = () async {
      try {
        _writes = _writes.then((_) => repository.write(session));
        await _writes;
        if (!_active(token)) return;
        (tools as DirectorDesignProfileTools).setDesignProfile(snapshot);
        final refs = snapshot == null
            ? state.references
            : state.references
                  .where((r) => r.role != DirectorImageRole.style)
                  .toList();
        final host = tools;
        if (host is DirectorReferenceTools) {
          (host as DirectorReferenceTools).setReferences(refs);
        }
        emit(state.copyWith(session: session, references: refs));
      } catch (_) {
        _writes = _writes.catchError((Object _) {});
        if (_active(token)) {
          emit(
            state.copyWith(
              error: 'Could not save the director profile. Your selection and artwork are unchanged.',
            ),
          );
        }
      }
    }();
    await _running;
    _running = null;
    if (!isClosed) emit(state.copyWith(busy: false, stage: ''));
  }

  bool get supportsProjectAudio => tools is DirectorProjectAudioTools;

  Future<void> loadProjectAudio() =>
      _projectAudioWork('Reading project narration…', (provider, active) async {
        final choices = await provider.projectAudio(active);
        if (active()) {
          emit(
            state.copyWith(
              audioChoices: choices,
              selectedAudioSceneIds: choices.map((s) => s.scene.id).toSet(),
            ),
          );
        }
      });

  void selectProjectAudio(String sceneId, bool selected) {
    if (state.busy || !state.audioChoices.any((s) => s.scene.id == sceneId)) {
      return;
    }
    emit(
      state.copyWith(
        selectedAudioSceneIds: {
          ...state.selectedAudioSceneIds.where((id) => id != sceneId),
          if (selected) sceneId,
        },
      ),
    );
  }

  Future<void> attachProjectAudio() => _projectAudioWork(
    'Transcribing project narration…',
    (provider, active) async {
      final narration = await provider.attachProjectAudio(
        state.selectedAudioSceneIds,
        active,
      );
      if (active()) {
        emit(
          state.copyWith(
            projectAudio: true,
            recordingName: 'Project narration',
            transcript: narration.map((n) => n.text).join('\n\n'),
          ),
        );
      }
    },
  );

  Future<void> _projectAudioWork(
    String stage,
    Future<void> Function(DirectorProjectAudioTools, bool Function()) work,
  ) async {
    final provider = tools;
    if (state.busy ||
        !state.loaded ||
        isClosed ||
        provider is! DirectorProjectAudioTools) {
      return;
    }
    final token = ++_epoch;
    emit(state.copyWith(busy: true, stage: stage, error: ''));
    _running = () async {
      try {
        await work(provider as DirectorProjectAudioTools, () => _active(token));
      } catch (e) {
        if (_active(token)) {
          emit(
            state.copyWith(
              error:
                  e is FormatException &&
                      e.message == directorProjectAudioChanged
                  ? directorProjectAudioChanged
                  : 'Could not analyze project narration. Check the selected clips and speech model.',
            ),
          );
        }
      }
    }();
    await _running;
    _running = null;
    if (!isClosed) emit(state.copyWith(busy: false, stage: ''));
  }

  Future<void> load() async {
    if (state.loaded || state.busy || isClosed) return;
    final token = ++_epoch;
    emit(state.copyWith(busy: true));
    try {
      await spending?.load();
      final session = await repository.read(state.session.projectId);
      if (session != null && session.projectId != state.session.projectId) {
        throw const FormatException('Wrong conversation');
      }
      final recording = tools;
      final ready = recording is DirectorRecordingTools
          ? await (recording as DirectorRecordingTools).speechReady()
          : false;
      if (_active(token)) {
        final host = tools;
        if (host is DirectorDesignProfileTools) {
          (host as DirectorDesignProfileTools).setDesignProfile(
            session?.profile,
          );
        }
        emit(
          state.copyWith(session: session, loaded: true, speechReady: ready),
        );
      }
    } catch (_) {
      if (_active(token)) {
        emit(
          state.copyWith(error: 'Could not restore the director conversation.'),
        );
      }
    } finally {
      if (!isClosed) emit(state.copyWith(busy: false));
    }
  }

  Future<void> attachRecording(SceneAudioFile file) async {
    final provider = tools;
    if (state.busy || !state.loaded || provider is! DirectorRecordingTools) {
      return;
    }
    final token = ++_epoch;
    emit(
      state.copyWith(
        busy: true,
        stage: 'Transcribing the recording…',
        error: '',
      ),
    );
    _running = () async {
      try {
        final recording = await (provider as DirectorRecordingTools)
            .attachRecording(file, () => _active(token));
        if (_active(token)) {
          emit(
            state.copyWith(
              recordingName: recording.clip.clip.name,
              transcript: recording.text,
              projectAudio: false,
            ),
          );
        }
      } catch (_) {
        if (_active(token)) {
          emit(
            state.copyWith(
              error: 'Could not analyze the recording. Check the speech model and audio file.',
            ),
          );
        }
      }
    }();
    await _running;
    _running = null;
    if (!isClosed) emit(state.copyWith(busy: false, stage: ''));
  }

  void removeRecording() {
    final provider = tools;
    if (state.busy || provider is! DirectorRecordingTools) return;
    (provider as DirectorRecordingTools).removeRecording();
    emit(
      state.copyWith(recordingName: '', transcript: '', projectAudio: false),
    );
  }

  Future<void> prepareSpeech() async {
    final provider = tools;
    if (state.busy || provider is! DirectorRecordingTools) return;
    final token = ++_epoch;
    emit(
      state.copyWith(
        busy: true,
        stage: 'Downloading the speech model…',
        error: '',
      ),
    );
    _running = () async {
      try {
        await (provider as DirectorRecordingTools).prepareSpeech((_) {});
        if (_active(token)) {
          emit(
            state.copyWith(
              speechReady: await (provider as DirectorRecordingTools)
                  .speechReady(),
            ),
          );
        }
      } catch (_) {
        if (_active(token)) {
          emit(state.copyWith(error: 'Could not download the speech model.'));
        }
      }
    }();
    await _running;
    _running = null;
    if (!isClosed) emit(state.copyWith(busy: false, stage: ''));
  }

  Future<void> _append(DirectorMessage message) async {
    if (isClosed) return;
    final next = state.session.append(
      DirectorMessage.fromJson(message.toJson()),
    );
    // Save conversation state before proceeding to avoid unrecorded side effects.
    _writes = _writes.then((_) => repository.write(next));
    await _writes;
    if (!isClosed) emit(state.copyWith(session: next));
  }

  void setIntent(DirectorIntent intent) {
    if (!state.busy && !isClosed) emit(state.copyWith(intent: intent));
  }

  void setEditScope(DirectorEditScope scope) {
    if (state.busy || isClosed) return;
    final provider = tools;
    if (provider is DirectorReferenceTools) {
      (provider as DirectorReferenceTools).setEditScope(scope);
    }
    emit(state.copyWith(editScope: scope));
  }

  Future<void> attachImage(
    DirectorImageRole role,
    String name,
    Uint8List bytes,
  ) async {
    if (state.busy || !state.loaded || isClosed) return;
    final token = ++_epoch;
    emit(
      state.copyWith(
        busy: true,
        error: '',
        stage: 'Preparing reference image…',
      ),
    );
    _running = () async {
      try {
        if (ai is! VisualStudioAi) {
          throw const FormatException('visual_model_required');
        }
        final image = await const DirectorImages().normalize(
          role,
          checkedText(name, 200),
          bytes,
        );
        if (!_active(token)) return;
        final refs = [
          for (final r in state.references)
            if (r.role != role) r,
          image,
        ];
        var session = state.session;
        if (role == DirectorImageRole.style && session.profile != null) {
          session = session.withProfile(null);
          await repository.write(session);
          if (!_active(token)) return;
          final host = tools;
          if (host is DirectorDesignProfileTools) {
            (host as DirectorDesignProfileTools).setDesignProfile(null);
          }
        }
        final provider = tools;
        if (provider is DirectorReferenceTools) {
          (provider as DirectorReferenceTools).setReferences(refs);
        }
        emit(state.copyWith(references: refs, session: session));
      } catch (_) {
        if (_active(token)) {
          emit(
            state.copyWith(
              error: 'Could not attach the image. Use a PNG or JPEG up to 10 MB with a visual model.',
            ),
          );
        }
      }
    }();
    await _running;
    _running = null;
    if (!isClosed) emit(state.copyWith(busy: false, stage: ''));
  }

  void removeImage(DirectorImageRole role) {
    if (state.busy || isClosed) return;
    final refs = state.references.where((r) => r.role != role).toList();
    final provider = tools;
    if (provider is DirectorReferenceTools) {
      (provider as DirectorReferenceTools).setReferences(refs);
    }
    emit(state.copyWith(references: refs));
  }

  Future<void> directFromAudio(String request, String brief) async {
    if (state.busy || !state.loaded || isClosed) return;
    try {
      brief = checkedText(brief, directorMaxBrief, empty: true);
    } on FormatException {
      emit(
        state.copyWith(
          error: 'Keep automatic visual direction within 2000 characters.',
        ),
      );
      return;
    }
    setIntent(DirectorIntent.produce);
    await _send(
      request,
      initial: DirectorCommand('', 'direct_video', {'brief': brief}),
    );
  }

  Future<void> send(String input) => _send(input);

  Future<void> _send(String input, {DirectorCommand? initial}) async {
    if (state.busy || !state.loaded || isClosed) return;
    try {
      input = checkedText(input, directorMaxInput);
    } on FormatException {
      emit(
        state.copyWith(
          error: 'Enter a request or script within the allowed length.',
        ),
      );
      return;
    }
    final token = ++_epoch;
    emit(
      state.copyWith(
        busy: true,
        stage: 'Thinking about your video…',
        error: '',
      ),
    );
    _running = _produce(input, token, initial: initial);
    await _running;
    _running = null;
    if (!isClosed) emit(state.copyWith(busy: false, stage: ''));
  }

  Future<void> _produce(
    String input,
    int token, {
    DirectorCommand? initial,
  }) async {
    try {
      final budget = spending;
      if (budget != null) {
        final provider = tools;
        if (provider is! DirectorSpendContextTools) {
          throw const FormatException(directorSpendUnavailable);
        }
        await budget.prepare(
          input: {
            ...(provider as DirectorSpendContextTools).spendingInput(),
            'request': input,
            'initial': initial?.arguments,
          },
          model: model(),
        );
      }
      final review = DirectorReviewBudget();
      var automaticAttentionComplete = false;
      await _append(DirectorMessage('user', input));
      if (tools is DirectorSourceMaterialTools) {
        (tools as DirectorSourceMaterialTools).setSourceMaterial(
          state.session.promptMessages
              .where((m) => m.role == 'user')
              .map((m) => m.text)
              .toSet() // Exact repeated retry messages add no new source material.
              .join('\n\n'),
        );
      }
      Uint8List? image;
      final provider = tools;
      if (state.references.isNotEmpty && provider is DirectorReferenceTools) {
        final imageVersion = tools.captureVersion();
        image = await (provider as DirectorReferenceTools).currentSceneImage();
        if (!_active(token)) return;
        if (!tools.isCurrent(imageVersion)) {
          throw const FormatException(
            'The project changed. Send your request again to use the current project.',
          );
        }
      }
      for (var step = 0; step < directorMaxSteps && _active(token); step++) {
        final version = tools.captureVersion();
        final profile = state.session.profile;
        final prompt = jsonEncode({
          if (profile != null)
            'designProfile': {
              'name': profile.name,
              // Embedded fonts belong to local native text rendering.
              'design': {'style': profile.design.style},
              'contract': 'Apply the selected style only to new or explicitly requested artwork. Preserve unrelated artwork, manual edits, timing and audio.',
              'contextImageOrder': 'Style references first, then the optional current-frame/target contact sheet.',
            },
          'conversation': state.session.promptMessages
              .map((m) => m.toJson())
              .toList(),
          'project': tools.context(),
          'remainingSteps': directorMaxSteps - step,
          'reviewBudget': review.context,
          'mode': state.intent.name,
          'editScope': state.editScope.name,
          'imagePanelsTopToBottom': [
            if (image != null) 'current rendered project frame',
            for (final r in state.references) '${r.role.name}: ${r.name}',
          ],
          'referenceImagesTemporary': state.references.isNotEmpty,
        });
        final visual = await const DirectorImages().context(
          frame: image,
          references: state.references,
        );
        if (!_active(token)) return;
        final response = step == 0 && initial != null
            ? null
            : profile != null
            ? await generateProfileJson(
                ai,
                profile: profile,
                instructions: directorInstructions,
                prompt: prompt,
                schema: directorSchema,
                model: model(),
                effort: effort(),
                contextImages: [?visual],
              )
            : visual != null && ai is VisualStudioAi
            ? await (ai as VisualStudioAi).generateVisual(
                instructions: directorInstructions,
                prompt: prompt,
                schema: directorSchema,
                model: model(),
                image: visual,
              )
            : await ai.generate(
                instructions: directorInstructions,
                prompt: prompt,
                schema: directorSchema,
                model: model(),
                effort: effort(),
              );
        if (!_active(token)) return;
        final command = response == null
            ? initial!
            : DirectorCommand.parse(response);
        if (!tools.isCurrent(version)) {
          throw const FormatException(
            'The project changed. Send your request again to use the current project.',
          );
        }
        await _append(DirectorMessage('assistant', command.reply));
        if (!_active(token)) return;
        if (command.action == 'finish') return;
        if (state.intent == DirectorIntent.produce ||
            const [
              'inspect_frame',
              'inspect_scene_timing',
            ].contains(command.action)) {
          review.accept(command);
        }
        await _append(
          DirectorMessage(
            'tool',
            jsonEncode({
              'requested': command.action,
              'arguments': command.arguments,
            }),
          ),
        );
        if (!_active(token)) return;
        final result =
            state.intent == DirectorIntent.discuss &&
                !const [
                  'inspect_frame',
                  'inspect_scene_timing',
                ].contains(command.action)
            ? const DirectorToolResult({
                'ok': false,
                'reason': 'discussion_mode_is_read_only_select_create_and_edit_to_produce',
              })
            : automaticAttentionComplete &&
                  (command.action == 'focus_scene' ||
                      (command.action == 'edit_scene' &&
                          command.arguments['camera'] != null))
            ? const DirectorToolResult({
                'ok': false,
                'reason': 'Automatic attention review is complete. Send a specific follow-up to reconsider camera motion.',
              })
            : await tools.execute(command, version, () => _active(token), (
                stage,
              ) {
                if (_active(token)) emit(state.copyWith(stage: stage));
              });
        if (!_active(token)) return;
        if (command.action == 'direct_video' &&
            result.data['ok'] == true &&
            result.data['timelineRebuilt'] == true) {
          automaticAttentionComplete = true;
        }
        image = result.image;
        await _append(
          DirectorMessage(
            'tool',
            jsonEncode({'action': command.action, 'result': result.data}),
          ),
        );
        if (!_active(token)) return;
        if (command.action == 'direct_video' && result.data['ok'] != true) {
          // Automatic production is atomic. A failed preparation has no new
          // scene to review; another model turn can obscure its original cause
          // with a timeout or start an unintended second production request.
          final reason = result.data['reason'];
          emit(
            state.copyWith(
              error: reason == connectionRoutingFailureMessage
                  ? directorConnectionRoutingRejected
                  : const {
                      ...directorSpendMessages,
                      directorPreparationChanged,
                      directorSeparationRejected,
                      directorArtworkReviewUnavailable,
                    }.contains(reason)
                  ? reason as String
                  : directorAutomaticFailedMessage,
            ),
          );
          return;
        }
        emit(state.copyWith(stage: 'Reviewing the result…'));
      }
      if (_active(token)) {
        emit(
          state.copyWith(
            error: 'The director reached the step limit. Review the project and continue the conversation.',
          ),
        );
      }
    } on FormatException catch (e) {
      if (_active(token)) {
        emit(
          state.copyWith(
            error:
                const [
                  ...directorSpendMessages,
                  directorPreparationChanged,
                  'The project changed. Send your request again to use the current project.',
                  directorChangedScopeMessage,
                  directorReviewLimitMessage,
                ].contains(e.message)
                ? e.message
                : 'The director returned an invalid operation. Completed edits remain undoable.',
          ),
        );
      }
    } on TimeoutException {
      _writes = _writes.catchError((Object _) {});
      if (_active(token)) {
        emit(
          state.copyWith(
            error: 'The director response timed out. Completed edits remain undoable. Retry with a specific request; do not recreate completed scenes.',
          ),
        );
      }
    } catch (error) {
      // A failed write must not permanently poison subsequent save attempts.
      _writes = _writes.catchError((Object _) {});
      if (_active(token)) {
        emit(
          state.copyWith(
            error:
                error.toString().replaceFirst('Exception: ', '') ==
                    'profileVisionRequired'
                ? 'This AI connection cannot send multiple reference images. Your saved work is unchanged.'
                : 'Could not complete the director request. Completed edits remain undoable.',
          ),
        );
      }
    }
  }

  Future<void> stop() async {
    ++_epoch;
    spending?.cancel();
    if (!isClosed) emit(state.copyWith(stage: 'Stopping…'));
    await Future.wait([ai.cancel(), tools.cancel()]);
  }

  @override
  Future<void> close() async {
    await stop();
    await _running;
    await _spendSubscription?.cancel();
    // All writes belong to _running and are awaited inside that operation.
    // Waiting for it also guarantees the serialized persistence tail is drained.
    return super.close();
  }
}
