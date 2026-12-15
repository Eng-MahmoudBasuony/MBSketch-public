// Explicit real-account QA on a COPY of the reported draft. Never changes user
// projects. Injects one interruption after durable image receipt and one invalid
// review response. All accepted reviews and image corrections use real inference.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_profiles/domain/profile_generation_failure.dart';
import 'package:mbsketch/features/design_profiles/domain/profile_generation_snapshot.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/data/reference_services_io.dart';
import 'package:mbsketch/features/script_studio/data/codex_rpc_client.dart';

import 'profile_fidelity_live_test.dart'
    show ObservedPlanner, ObservedImages, output;

class _ObservedSessions implements ProfileGenerationSessionRepository {
  _ObservedSessions(this.repository);
  final ProfileGenerationSessionRepository repository;
  bool active = true, interrupt = true;
  final events = <Map<String, dynamic>>[];
  @override
  Future<ProfileGenerationSessionInfo?> describe(String scope) =>
      repository.describe(scope);
  @override
  Future<ProfileGenerationSessionLease> open(String scope) async =>
      _Lease(await repository.open(scope), this);
}

class _Lease implements ProfileGenerationSessionLease {
  _Lease(this.inner, this.owner);
  final ProfileGenerationSessionLease inner;
  final _ObservedSessions owner;
  @override
  Future<ProfileGenerationSnapshot?> read() => inner.read();
  @override
  Future<void> write(ProfileGenerationSnapshot state) async {
    await inner.write(state);
    owner.events.add({
      'stage': state.stage.name,
      'imagesRequested': state.imagesRequested,
      'imagesCompleted': state.imagesCompleted,
      'textAttempts': state.textAttempts,
      'candidateHash': state.candidate == null
          ? null
          : profileGenerationDigest(state.candidate!),
      'failure': state.failure?.toJson(),
    });
    await File('$output/stages.json').writeAsString(jsonEncode(owner.events));
    if (owner.interrupt && state.stage == ProfileGenerationStage.validating) {
      owner.interrupt = false;
      owner.active = false;
    }
  }

  @override
  Future<void> archive() => inner.archive();
  @override
  Future<void> close() => inner.close();
}

class _MalformedOnce extends ObservedPlanner {
  _MalformedOnce(super.rpc);
  bool injected = false;
  @override
  Future<Map<String, dynamic>> generateReferences({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required List<Uint8List> images,
    String effort = '',
  }) async {
    if (!injected) {
      injected = true;
      return {'deliberatelyInvalidReview': true};
    }
    return super.generateReferences(
      instructions: instructions,
      prompt: prompt,
      schema: schema,
      model: model,
      images: images,
      effort: effort,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('real Without Pub resumes after process-boundary interruption and repairs an invalid review on the same pixels', () async {
    final home = Directory(Platform.environment['PROFILE_QA_HOME']!);
    final source =
        Platform.environment['PROFILE_QA_DRAFT'] ??
        'artifacts/qa/profile-generation-diagnosis/reported-draft.json';
    await Directory(output).create(recursive: true);
    final draft = ReferenceDocument.fromJson(
      jsonDecode(await File(source).readAsString()),
    );
    expect(draft.boards, hasLength(1));
    final board = draft.boards.single;
    expect(board.profile!.references, hasLength(4));
    final before = draft.encode();
    final repository = FileReferenceRepository(Directory('$output/drafts'));
    await repository.write('without-pub-resume', draft);
    final checkpoints = _ObservedSessions(repository);
    final firstAi = ObservedPlanner(CodexRpcClient(home: home))
      ..topic = 'first';
    final firstImages = ObservedImages(
      CodexRpcClient(home: home, imageGeneration: true),
      home: home,
    )..topic = 'first';
    final account = await firstAi.connect();
    expect(account.signedIn, true);
    ReferenceCubit create(dynamic ai, dynamic images) => ReferenceCubit(
      projectId: 'without-pub-resume',
      repository: repository,
      planner: ai,
      images: images,
      model: account.model,
      ownsImages: false,
      generationSessions: checkpoints,
      isOperationCurrent: () => checkpoints.active,
    );
    final first = create(firstAi, firstImages);
    await first.load();
    await first.generate(board.id, '');
    expect(first.state.document.encode(), before);
    expect(firstImages.call, 1);
    expect(firstAi.call, 0);
    final scope = 'reference:without-pub-resume:board:${board.id}';
    expect(
      (await checkpoints.describe(scope))!.stage,
      ProfileGenerationStage.validating,
    );
    await first.close();
    await firstImages.close();
    await firstAi.close();
    // New controller, new RPC clients, and a new file repository instance read
    // only durable data, so the old in-memory Future cannot satisfy this run.
    checkpoints.active = true;
    final nextAi = _MalformedOnce(CodexRpcClient(home: home))
      ..topic = 'resumed';
    final nextImages = ObservedImages(
      CodexRpcClient(home: home, imageGeneration: true),
      home: home,
    )..topic = 'resumed';
    final reopenedRepository = FileReferenceRepository(
      Directory('$output/drafts'),
    );
    final resumed = ReferenceCubit(
      projectId: 'without-pub-resume',
      repository: reopenedRepository,
      planner: nextAi,
      images: nextImages,
      model: account.model,
      ownsImages: false,
      generationSessions: checkpoints,
    );
    final messages = <String>[];
    final subscription = resumed.stream.listen((s) {
      if (s.message.isNotEmpty) messages.add(s.message);
    });
    try {
      await resumed.load();
      expect(resumed.canResumeBoardGeneration(board.id), true);
      await resumed.resumeGeneration(board.id);
      final result = resumed.state.document.boards.single;
      await File('$output/result.json').writeAsString(
        jsonEncode({
          'reviewedCandidate': result.candidate != null,
          'message': resumed.state.message,
          'details': resumed.state.details,
          'failure': resumed.state.generationFailure?.toJson(),
          'firstRemoteImages': firstImages.call,
          'resumedRemoteImages': nextImages.call,
          'realVisionRequests': nextAi.call,
          'injectedInvalidReviews': nextAi.injected ? 1 : 0,
          'progress': messages,
          'model': account.model,
        }),
      );
      await File('$output/draft.json')
          .writeAsString(resumed.state.document.encode());
      expect(
        result.candidate,
        isNotNull,
        reason: '${resumed.state.message}\n${resumed.state.details}',
      );
      expect(result.image, board.image);
      expect(result.approved, board.approved);
      await File('$output/without-pub-accepted.png')
          .writeAsBytes(base64Decode(result.candidate!));
      final lease = await checkpoints.open(scope);
      try {
        final saved = (await lease.read())!;
        expect(saved.stage, ProfileGenerationStage.ready);
        expect(saved.imagesRequested, firstImages.call + nextImages.call);
        expect(
          saved.textAttempts['review:1'],
          2,
          reason: 'Invalid protocol reply repaired against saved first image.',
        );
      } finally {
        await lease.close();
      }
    } finally {
      await subscription.cancel();
      await resumed.close();
      await nextImages.close();
      await nextAi.close();
    }
  }, timeout: const Timeout(Duration(minutes: 45)));
}
