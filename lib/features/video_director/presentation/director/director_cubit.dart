import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/generation/contracts/studio_ai.dart';
import '../../../../core/media/audio_file_reader.dart';
import '../../../design_profiles/domain/design_profile.dart';
import '../../../script_studio/domain/studio_document.dart';
import '../../domain/contracts/director_repository.dart';
import '../../domain/contracts/director_tools.dart';
import '../../domain/director_media_selection.dart';
import '../../domain/director_project_audio.dart';
import '../../domain/director_protocol.dart';
import '../../domain/director_reference.dart';
import '../../domain/director_session.dart';
import '../../domain/director_spend.dart';
import '../../domain/director_turn_policy.dart';
import '../../domain/use_cases/director_session_writer.dart';
import '../../domain/use_cases/director_spend_operation.dart';
import '../../domain/use_cases/director_style_selection.dart';
import '../../domain/use_cases/import_director_media.dart';
import '../../domain/use_cases/request_director_command.dart';
import '../../domain/use_cases/restore_director_session.dart';
import '../../domain/use_cases/run_director_turn.dart';
import 'director_failure.dart';

export '../../domain/director_turn_policy.dart' show DirectorIntent;

part 'director_state.dart';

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
  }) : _writer = DirectorSessionWriter(repository),
       super(DirectorState(session: DirectorSession(projectId: projectId))) {
    _spendSubscription = spending?.changes.listen((value) {
      if (!_unavailable) emit(state.copyWith(spending: value));
    });
  }
  final DirectorSpendOperation? spending;
  StreamSubscription<DirectorSpendSnapshot>? _spendSubscription;
  Future<void> changeSpendLimits(DirectorSpendLimits limits) async {
    if (state.busy || _unavailable) return;
    try {
      await spending?.authorizeLimits(limits);
    } on FormatException catch (e) {
      if (!_unavailable) emit(state.copyWith(error: e.message));
    }
  }

  void startNewSpendOperation() {
    if (state.busy || _unavailable) return;
    spending?.startNewOperation();
    emit(state.copyWith(error: ''));
  }

  final StudioAi ai;
  final DirectorTools tools;
  final DirectorRepository repository;
  final String Function() model, effort;
  int _epoch = 0;
  Future<void>? _running;
  Future<void>? _shutdown;
  bool _closing = false;
  bool get _unavailable => _closing || isClosed;
  final DirectorSessionWriter _writer;
  late final _style = DirectorStyleSelection(tools, _writer, _publishStyle);
  final _media = ImportDirectorMedia();
  bool _active(int token) => !_unavailable && token == _epoch;
  bool get _ready => !_unavailable && state.canSubmit;

  /// Hold the busy flag until even cancelled work has unwound. A stale
  /// operation cannot overwrite the error or progress of a later turn.
  Future<void> _perform({
    required String stage,
    required Future<void> Function(bool Function() active) work,
    required String Function(Object) failure,
  }) async {
    if (state.busy || _unavailable) return;
    final token = ++_epoch;
    bool active() => _active(token);
    emit(state.copyWith(busy: true, stage: stage, error: ''));
    // close() awaits the guarded future too. A cancelled service failure
    // must never skip subscription cleanup while closing the dialog.
    Future<void> execute() async {
      try {
        await work(active);
      } catch (error) {
        if (active()) emit(state.copyWith(error: failure(error)));
      }
    }

    try {
      _running = execute();
      await _running;
    } finally {
      _running = null;
      if (!_unavailable) emit(state.copyWith(busy: false, stage: ''));
    }
  }

  bool get supportsDesignProfiles => tools is DirectorDesignProfileTools;

  Future<void> setProfile(DesignProfile? profile) async {
    if (!_ready || !supportsDesignProfiles) return;
    final next = _style.changeProfile(state.session, profile);
    if (next == null) return;
    await _perform(
      stage: state.stage,
      failure: (_) => 'Could not save the director profile. Your selection and artwork are unchanged.',
      work: (active) async {
        await _style.applyProfile(next, state.references, active);
      },
    );
  }

  void _publishStyle(DirectorStyleUpdate update) => emit(
    state.copyWith(session: update.session, references: update.references),
  );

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
    if (_unavailable ||
        state.busy ||
        !state.audioChoices.any((s) => s.scene.id == sceneId)) {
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
    if (!_ready || provider is! DirectorProjectAudioTools) return;
    await _perform(
      stage: stage,
      failure: directorAudioError,
      work: (active) => work(provider as DirectorProjectAudioTools, active),
    );
  }

  Future<void> load() async {
    if (state.loaded || state.busy || _unavailable) return;
    final token = ++_epoch;
    emit(state.copyWith(busy: true));
    try {
      final restored = await restoreDirectorSession(
        projectId: state.session.projectId,
        repository: repository,
        tools: tools,
        spending: spending,
        active: () => _active(token),
      );
      if (restored == null || !_active(token)) return;
      if (tools case DirectorDesignProfileTools host) {
        host.setDesignProfile(restored.session?.profile);
      }
      emit(
        state.copyWith(
          session: restored.session,
          loaded: true,
          speechReady: restored.speechReady,
        ),
      );
    } catch (_) {
      if (_active(token)) {
        emit(
          state.copyWith(error: 'Could not restore the director conversation.'),
        );
      }
    } finally {
      if (!_unavailable) emit(state.copyWith(busy: false));
    }
  }

  Future<void> importRecording(
    SelectDirectorMedia choose, {
    required bool Function() isOpen,
  }) => _importMedia(choose, isOpen: isOpen, imageRole: null);

  Future<void> importImage(
    DirectorImageRole role,
    SelectDirectorMedia choose, {
    required bool Function() isOpen,
  }) => _importMedia(choose, isOpen: isOpen, imageRole: role);

  Future<void> _importMedia(
    SelectDirectorMedia choose, {
    required bool Function() isOpen,
    required DirectorImageRole? imageRole,
  }) async {
    if (state.busy || _unavailable) return;
    await _media(
      choose,
      isOpen: () => !_unavailable && isOpen(),
      imageRole: imageRole,
      audio: (file) {
        emit(state.copyWith(mediaImportError: ''));
        return attachRecording(file);
      },
      image: (role, name, bytes) {
        emit(state.copyWith(mediaImportError: ''));
        return attachImage(role, name, bytes);
      },
      failed: () => emit(
        state.copyWith(
          mediaImportError: imageRole == null
              ? 'Unable to import audio.'
              : directorImageError,
        ),
      ),
    );
  }

  Future<void> attachRecording(SceneAudioFile file) async {
    final provider = tools;
    if (!_ready || provider is! DirectorRecordingTools) return;
    await _perform(
      stage: 'Transcribing the recording…',
      failure: (_) => 'Could not analyze the recording. Check the speech model and audio file.',
      work: (active) async {
        final recording = await (provider as DirectorRecordingTools)
            .attachRecording(file, active);
        if (active()) {
          emit(
            state.copyWith(
              recordingName: recording.clip.clip.name,
              transcript: recording.text,
              projectAudio: false,
            ),
          );
        }
      },
    );
  }

  void removeRecording() {
    final provider = tools;
    if (_unavailable || state.busy || provider is! DirectorRecordingTools) {
      return;
    }
    (provider as DirectorRecordingTools).removeRecording();
    emit(
      state.copyWith(recordingName: '', transcript: '', projectAudio: false),
    );
  }

  Future<void> prepareSpeech() async {
    final provider = tools;
    if (provider is! DirectorRecordingTools) return;
    await _perform(
      stage: 'Downloading the speech model…',
      failure: (_) => 'Could not download the speech model.',
      work: (active) async {
        final speech = provider as DirectorRecordingTools;
        await speech.prepareSpeech((_) {});
        if (!active()) return;
        final ready = await speech.speechReady();
        if (active()) emit(state.copyWith(speechReady: ready));
      },
    );
  }

  Future<void> _append(DirectorMessage message) async {
    if (_unavailable) return;
    final next = state.session.append(
      DirectorMessage.fromJson(message.toJson()),
    );
    // Save conversation state before proceeding to avoid unrecorded side effects.
    await _writer.save(next);
    if (!_unavailable) emit(state.copyWith(session: next));
  }

  void setIntent(DirectorIntent intent) {
    if (!state.busy && !_unavailable) emit(state.copyWith(intent: intent));
  }

  void setEditScope(DirectorEditScope scope) {
    if (state.busy || _unavailable) return;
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
    if (!_ready) return;
    await _perform(
      stage: 'Preparing reference image…',
      failure: (_) => directorImageError,
      work: (active) async {
        if (ai is! VisualStudioAi) {
          throw const FormatException('visual_model_required');
        }
        await _style.attach(
          session: state.session,
          references: state.references,
          role: role,
          name: name,
          bytes: bytes,
          active: active,
        );
      },
    );
  }

  void removeImage(DirectorImageRole role) {
    if (state.busy || _unavailable) return;
    final refs = state.references.where((r) => r.role != role).toList();
    _style.setReferences(refs);
    emit(state.copyWith(references: refs));
  }

  Future<void> directFromAudio(String request, String brief) async {
    if (!_ready) return;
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
    if (!_ready) return;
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
    await _perform(
      stage: 'Thinking about your video…',
      failure: directorTurnError,
      work: (active) async {
        final turn = RunDirectorTurn(
          tools: tools,
          request: RequestDirectorCommand(ai: ai, model: model, effort: effort),
          spending: spending,
          session: () => state.session,
          append: _append,
          active: active,
          progress: (stage) {
            if (active()) emit(state.copyWith(stage: stage));
          },
        );
        final failure = await turn(
          input,
          intent: state.intent,
          editScope: state.editScope,
          references: state.references,
          initial: initial,
        );
        if (active() && failure != null) emit(state.copyWith(error: failure));
      },
    );
  }

  Future<void> stop() async {
    ++_epoch;
    spending?.cancel();
    if (!_unavailable) emit(state.copyWith(stage: 'Stopping…'));
    await Future.wait([
      Future<void>.sync(ai.cancel),
      Future<void>.sync(tools.cancel),
    ]);
  }

  @override
  Future<void> close() =>
      _shutdown ??= _release().whenComplete(() => super.close());

  Future<void> _release() async {
    _closing = true;
    _media.close();
    // Await outstanding writes even if a provider fails to cancel.
    await Future.wait<void>([stop(), ?_running, ?_spendSubscription?.cancel()]);
  }
}
