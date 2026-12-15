import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/script_studio/domain/sessions/studio_cubit.dart';
import 'package:mbsketch/features/script_studio/domain/studio_document.dart';
import 'package:mbsketch/features/video_director/domain/director_session.dart';
import 'package:mbsketch/features/video_director/presentation/director/director_cubit.dart';

import 'script_studio_test.dart'
    show FakeStudioAi, MemoryStudioRepository, planJson, drawingJson;
import 'video_director_cubit_test.dart' show Sessions, Tools, answer;
import 'video_director_widget_test.dart' show ProjectAudioChoices;

class _DelayedRead extends Sessions {
  final started = Completer<void>();
  final result = Completer<DirectorSession?>();
  @override
  Future<DirectorSession?> read(String id) {
    started.complete();
    return result.future;
  }
}

class _SpeechProbe extends ProjectAudioChoices {
  int checks = 0;
  @override
  Future<bool> speechReady() async {
    checks++;
    return true;
  }
}

class _HeldDraft extends MemoryStudioRepository {
  final started = Completer<void>();
  final resume = Completer<void>();

  @override
  Future<void> saveDraft(String projectId, StudioDocument document) async {
    if (!started.isCompleted) started.complete();
    await resume.future;
    await super.saveDraft(projectId, document);
  }
}

class _RejectedSession extends Sessions {
  @override
  Future<void> write(DirectorSession next) async {
    if (this.fail) throw const FormatException('Cannot serialize session');
    await super.write(next);
  }
}

class _DelayedStop extends Tools {
  final cancellationGate = Completer<void>();
  @override
  Future<void> cancel() => cancellationGate.future;
}

void main() {
  test('a late conversation read cannot restart speech after close', () async {
    final tools = _SpeechProbe();
    final ai = FakeStudioAi();
    addTearDown(ai.close);
    final repo = _DelayedRead();
    final director = DirectorCubit(
      projectId: 'p',
      ai: ai,
      tools: tools,
      repository: repo,
      model: () => 'test',
      effort: () => 'low',
    );
    final loading = director.load();
    await repo.started.future;
    await director.close();
    repo.result.complete(null);
    await loading;
    expect(tools.checks, 0);
    expect(director.state.loaded, isFalse);
  });

  test(
    'director rejects late turns and closes even if cancellation fails',
    () async {
      final tools = _DelayedStop();
      final ai = FakeStudioAi();
      addTearDown(ai.close);
      final repo = Sessions();
      final director = DirectorCubit(
        projectId: 'p',
        ai: ai,
        tools: tools,
        repository: repo,
        model: () => 'test',
        effort: () => 'low',
      );
      await director.load();
      final closing = director.close();
      final failure = expectLater(closing, throwsStateError);
      await director.send('late request');
      tools.cancellationGate.completeError(StateError('cancel'));
      await failure;
      expect(director.isClosed, isTrue);
      expect(ai.prompts, isEmpty);
      expect(repo.session, isNull);
    },
  );

  test('late account choices do not publish after close', () async {
    final art = ArtworkStore();
    addTearDown(art.dispose);
    final studio = StudioCubit(
      projectId: 'p',
      ai: FakeStudioAi(),
      repository: MemoryStudioRepository(),
      artworks: art,
      size: const Size(960, 540),
    );
    await studio.load();
    await studio.connect();
    await studio.close();
    studio.selectModel('test-model');
    studio.selectEffort('high');
  });

  test(
    'closing the studio drains accepted input and rejects later input',
    () async {
      final repo = MemoryStudioRepository();
      final art = ArtworkStore();
      addTearDown(art.dispose);
      final studio = StudioCubit(
        projectId: 'p',
        ai: FakeStudioAi(),
        repository: repo,
        artworks: art,
        size: const Size(960, 540),
      );
      final accepted = studio.saveInput('accepted', '');
      final closing = studio.close();
      await studio.saveInput('too late', '');
      await Future.wait([accepted, closing]);
      expect(repo.draft?.inputScript, 'accepted');
      expect(repo.writes, 1);
    },
  );

  test(
    'switching selection during redraw updates only the requested scene',
    () async {
      final repo = MemoryStudioRepository();
      final ai = FakeStudioAi()
        ..answers.addAll([planJson(scenes: 2), drawingJson()]);
      final art = ArtworkStore();
      final studio = StudioCubit(
        projectId: 'p',
        ai: ai,
        repository: repo,
        artworks: art,
        size: const Size(960, 540),
      );
      addTearDown(() async {
        await studio.close();
        await art.dispose();
      });
      await studio.load();
      await studio.connect();
      await studio.plan('Cloud backup', '');
      await studio.generateScene();
      final before = studio.state.document.scenes;
      final response = Completer<Map<String, dynamic>>();
      ai.pending = response;
      final update = studio.redrawElement(0, 'Use a diagonal');
      await Future<void>.delayed(Duration.zero);
      expect(ai.prompts, hasLength(3));
      studio.select(1);
      final drawing = drawingJson();
      (drawing['paths'] as List).first['d'] = 'M10 10L90 90';
      response.complete(drawing);
      await update;
      expect(studio.state.document.scenes.first.id, isNot(before.first.id));
      expect(studio.state.document.scenes.last.id, before.last.id);
      expect(studio.state.scene?.id, before.last.id);
      expect(repo.draft?.scenes.last.id, before.last.id);
    },
  );

  test(
    'cancel while waiting for input storage prevents a queued plan',
    () async {
      final repository = _HeldDraft();
      final ai = FakeStudioAi()..answers.add(planJson());
      final art = ArtworkStore();
      final studio = StudioCubit(
        projectId: 'draft',
        repository: repository,
        ai: ai,
        size: const Size(960, 540),
        artworks: art,
      );
      addTearDown(() async {
        if (!repository.resume.isCompleted) repository.resume.complete();
        await studio.close();
        await art.dispose();
      });

      await studio.load();
      await studio.connect();
      final saving = studio.saveInput('retained input', '');
      await repository.started.future;
      final cancelled = studio.plan('cancelled input', '');
      await studio.cancel();
      repository.resume.complete();
      await Future.wait([saving, cancelled]);
      expect(ai.prompts, isEmpty);
      expect(repository.draft?.inputScript, 'retained input');
      expect(studio.state.busy, isFalse);

      await studio.plan('retry', '');
      expect(ai.prompts, hasLength(1));
      expect(studio.state.document.scenes, hasLength(1));
    },
  );

  test('rejected conversation cannot poison the following turn', () async {
    final repository = _RejectedSession()..fail = true;
    final ai = FakeStudioAi()..answers.add(answer('finish'));
    final tools = Tools();
    final director = DirectorCubit(
      projectId: 'session',
      ai: ai,
      tools: tools,
      repository: repository,
      model: () => 'test',
      effort: () => 'low',
    );
    addTearDown(ai.close);
    addTearDown(director.close);
    await director.load();
    await director.send('first');
    expect(director.state.error, isNotEmpty);
    expect(director.state.busy, isFalse);
    expect(ai.prompts, isEmpty);
    expect(tools.calls, 0);
    repository.fail = false;
    await director.send('retry');
    expect(director.state.error, isEmpty);
    expect(ai.prompts, hasLength(1));
    expect(repository.session, isNotNull);
  });
}
