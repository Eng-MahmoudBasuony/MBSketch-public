import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../editor/domain/document/editor_cubit.dart';
import '../../scene_sync/data/speech_engine.dart';
import '../../script_studio/data/studio_ai.dart';
import '../domain/narration/narration_services.dart';
import '../data/visual_narration.dart';
import '../data/visual_separation.dart';
import '../domain/editor_grant.dart';
import '../domain/editor_edits.dart';

enum ConnectionPhase { off, starting, running, failed }

final class ConnectionCubit extends Cubit<ConnectionPhase> {
  ConnectionCubit(this._editor, this._bind) : super(ConnectionPhase.off);

  final EditorCubit _editor;
  final Future<EditorEndpoint> Function(EditorGrant) _bind;
  final verified = ValueNotifier(false);
  StreamSubscription<void>? _reads;
  EditorGrant? _grant;
  EditorEndpoint? _endpoint;
  StreamSubscription<EditorState>? _subscription;
  EditorEndpoint? get endpoint => _endpoint;

  String get projectTitle => _editor.state.project.title;
  DesktopClient _client = DesktopClient.codex;
  DesktopClient get client => _client;
  EditAccess get access => _grant?.access ?? EditAccess.readOnly;
  bool get visual => _grant?.visual ?? false;

  Future<void> start({
    bool visual = false,
    bool visualSync = false,
    EditAccess access = EditAccess.readOnly,
    void Function(EditorEdits)? onReview,
    DesktopClient client = DesktopClient.codex,
  }) async {
    if (isClosed || _editor.isClosed || _grant != null) return;
    _client = client;
    final allowStudio = visualSync && access != EditAccess.readOnly;
    final grant = _grant = EditorGrant(
      _editor,
      visual: visual || access != EditAccess.readOnly,
      client: client,
      access: access,
      narration: NarrationServices(
        speech: createSpeechTimingEngine,
        separate: allowStudio
            ? VisualSeparation(createStudioAi).separate
            : null,
        match: allowStudio ? VisualNarration(createStudioAi).match : null,
      ),
      onReview: onReview,
    );
    emit(ConnectionPhase.starting);
    _subscription = _editor.stream.listen((_) {
      if (!grant.active) {
        unawaited(stop());
      } else {
        grant.edits.invalidate();
      }
    }, onDone: stop);
    try {
      final server = await _bind(grant);
      if (!grant.active || isClosed) {
        await server.close();
        return;
      }
      _endpoint = server;
      if (server case DesktopActivity activity) {
        _reads = activity.reads.listen((_) {
          if (identical(_grant, grant)) verified.value = true;
        });
      }
      emit(ConnectionPhase.running);
    } catch (_) {
      if (!isClosed && identical(grant, _grant)) {
        await _disconnect(ConnectionPhase.failed);
      }
    }
  }

  Future<void> stop() => _disconnect(ConnectionPhase.off);

  Future<void> _disconnect(ConnectionPhase phase) async {
    _grant?.revoke();
    final reads = _reads;
    _reads = null;
    if (!isClosed) verified.value = false;
    _grant = null;
    final server = _endpoint;
    final subscription = _subscription;
    _endpoint = null;
    _subscription = null;
    if (!isClosed) emit(phase);
    await Future.wait([
      if (reads != null) reads.cancel(),
      if (subscription != null) subscription.cancel(),
      if (server != null) server.close(),
    ]);
  }

  @override
  Future<void> close() async {
    await stop();
    await super.close();
    verified.dispose();
  }
}
