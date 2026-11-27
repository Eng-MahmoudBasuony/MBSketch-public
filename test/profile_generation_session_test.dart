import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_profiles/application/profile_generation_journal.dart';
import 'package:mbsketch/features/design_profiles/application/profile_image_session.dart';
import 'package:mbsketch/features/design_profiles/domain/profile_generation_failure.dart';
import 'package:mbsketch/features/design_profiles/domain/profile_generation_snapshot.dart';
import 'package:mbsketch/features/design_profiles/infrastructure/profile_ai_generation.dart';
import 'package:mbsketch/features/design_profiles/infrastructure/profile_generation_sessions_io.dart';
import 'package:mbsketch/features/reference_studio/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/reference_document.dart';
import 'package:mbsketch/features/script_studio/infrastructure/codex_failure.dart';
import 'package:mbsketch/features/script_studio/infrastructure/studio_ai.dart';
import 'package:mbsketch/features/script_studio/domain/studio_generation_stopped.dart';

import 'design_profiles_test.dart' show profile, profilePng;
import 'design_profile_ai_test.dart' show ProfileImages;
import 'reference_studio_test.dart' show png, MemoryReferenceRepository;
import 'profile_visual_fidelity_test.dart' show Reviewer, rejected, repairPlan;
import 'profile_visual_review_fixture.dart';

class MemoryGenerationSessions implements ProfileGenerationSessionRepository {
  final snapshots = <String, ProfileGenerationSnapshot>{};
  final locked = <String>{};
  bool failWrites = false;
  void Function(ProfileGenerationSnapshot)? afterWrite;
  @override
  Future<ProfileGenerationSessionInfo?> describe(String scope) async =>
      snapshots[scope] == null
      ? null
      : ProfileGenerationSessionInfo.fromJson(
          snapshots[scope]!.toJson(inlineImages: false),
        );
  @override
  Future<ProfileGenerationSessionLease> open(String scope) async {
    if (!locked.add(scope)) {
      throw ProfileGenerationFailure(
        ProfileGenerationStage.generating,
        ProfileFailureKind.busy,
        code: 'session_locked',
      );
    }
    return _MemoryLease(this, scope);
  }
}

class _MemoryLease implements ProfileGenerationSessionLease {
  _MemoryLease(this.owner, this.scope);
  final MemoryGenerationSessions owner;
  final String scope;
  @override
  Future<ProfileGenerationSnapshot?> read() async => owner.snapshots[scope];
  @override
  Future<void> write(ProfileGenerationSnapshot s) async {
    if (owner.failWrites) {
      throw ProfileGenerationFailure(
        s.stage,
        ProfileFailureKind.storage,
        code: 'checkpoint_write',
      );
    }
    owner.snapshots[scope] = ProfileGenerationSnapshot.fromJson(s.toJson());
    owner.afterWrite?.call(s);
  }

  @override
  Future<void> archive() async {}
  @override
  Future<void> close() async {
    owner.locked.remove(scope);
  }
}

class _ImageSequence extends ProfileImages {
  _ImageSequence(this.sequence) : super(sequence.first);
  final List<Uint8List> sequence;
  @override
  Future<Uint8List> generate({
    required String model,
    required String prompt,
    required Uint8List reference,
    Uint8List? target,
  }) async {
    await super.generate(
      model: model,
      prompt: prompt,
      reference: reference,
      target: target,
    );
    return sequence.removeAt(0);
  }
}

class FailingReviewer extends Reviewer {
  Object? error;
  bool offline = false;
  int connections = 0;
  @override
  Future<StudioConnection> connect() {
    connections++;
    if (offline) throw const CodexFailure('connectionLost');
    return super.connect();
  }

  @override
  Future<Map<String, dynamic>> generateReferences({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required List<Uint8List> images,
    String effort = '',
  }) {
    if (error != null) {
      contexts.add(images);
      return Future.error(error!);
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
  late Uint8List image;
  late ProfileImages images;
  late FailingReviewer ai;
  late MemoryGenerationSessions repository;
  final sourceKey = profileGenerationDigest(utf8.encode('unchanged board'));
  setUp(() async {
    image = await png(const Color(0xff376b91));
    images = ProfileImages(image);
    ai = FailingReviewer();
    repository = MemoryGenerationSessions();
  });
  tearDown(() async {
    await ai.close();
    await images.close();
  });
  Future<Uint8List> run({
    bool Function()? active,
    bool resume = false,
    String request = 'Without Pub?',
    String? source,
    ProfileGenerationSessionRepository? store,
  }) async {
    final lease = await (store ?? repository).open('qa:board');
    try {
      return await generateProfileImage(
        images,
        reviewer: ai,
        model: 'test',
        prompt: request,
        reference: profilePng(),
        profile: profile(),
        journal: ProfileGenerationJournal(lease),
        sourceKey: source ?? sourceKey,
        active: active,
        resumeOnly: resume,
      );
    } finally {
      await lease.close();
    }
  }

  test('the durable text budget bounds repeated reopening without regenerating pixels', () async {
    for (var attempt = 0; attempt < 7; attempt++) {
      ai.reviews.addAll(List.generate(3, (_) => {'invalid': true}));
      await expectLater(
        run(resume: attempt > 0),
        throwsA(
          isA<ProfileGenerationFailure>().having(
            (e) => e.kind,
            'kind',
            ProfileFailureKind.invalidResponse,
          ),
        ),
      );
    }
    expect(
      repository.snapshots['qa:board']!.textAttempts['review:1'],
      profileGenerationTextRequestLimit,
    );
    await expectLater(
      run(resume: true),
      throwsA(
        isA<ProfileGenerationFailure>().having(
          (e) => e.code,
          'code',
          'text_request_limit',
        ),
      ),
    );
    expect(images.calls, 1);
    expect(ai.contexts, hasLength(profileGenerationTextRequestLimit));
  });
  test('an oversized native image is rejected before any candidate checkpoint is written', () async {
    images = ProfileImages(Uint8List(profileGenerationImageByteLimit + 1));
    await expectLater(
      run(),
      throwsA(
        isA<ProfileGenerationFailure>().having(
          (e) => e.kind,
          'kind',
          ProfileFailureKind.invalidImage,
        ),
      ),
    );
    expect(images.calls, 2);
    expect(repository.snapshots['qa:board']!.candidate, isNull);
    expect(repository.snapshots['qa:board']!.imagesRequested, 2);
    expect(ai.contexts, isEmpty);
  });
  test('unreadable image validation retries once and reviews only the next readable result', () async {
    images = _ImageSequence([
      Uint8List.fromList([1, 2, 3]),
      image,
    ]);
    ai.reviews.add(passingProfileReview(1));
    expect(await run(), image);
    expect(images.calls, 2);
    expect(ai.contexts, hasLength(1));
    expect(repository.snapshots['qa:board']!.imagesCompleted, 1);
  });
  test('a recovered in-memory checkpoint retains monotonic revisions and cannot overwrite another run', () async {
    ai.reviews.add(passingProfileReview(1));
    await run();
    final saved = repository.snapshots['qa:board']!;
    final lease = await repository.open('qa:board');
    try {
      var journal = ProfileGenerationJournal(
        lease,
        cached: saved.copyWith(revision: saved.revision + 4),
      );
      final current = (await journal.load())!;
      await journal.save(current);
      expect(repository.snapshots['qa:board']!.revision, saved.revision + 5);
      final other = ProfileGenerationSnapshot.fromJson({
        ...saved.toJson(),
        'runId': profileGenerationDigest(utf8.encode('another run')),
        'revision': 1,
      });
      repository.snapshots['qa:board'] = other;
      journal = ProfileGenerationJournal(lease, cached: current);
      expect((await journal.load())!.runId, other.runId);
    } finally {
      await lease.close();
    }
  });
  test('a spending barrier is preserved and checkpointed as a budget failure, never malformed output', () async {
    const barrier = StudioGenerationStopped('operation budget reached');
    ai.error = barrier;
    await expectLater(run(), throwsA(same(barrier)));
    expect(
      repository.snapshots['qa:board']!.failure!.kind,
      ProfileFailureKind.budget,
    );
    expect(repository.snapshots['qa:board']!.textAttempts['review:1'], 1);
    expect(ai.contexts, hasLength(1));
    expect(images.calls, 1);
  });
  test('a rejected provider request stops at its stage without response-schema retries', () async {
    ai.error = const CodexFailure('invalidRequest');
    await expectLater(
      run(),
      throwsA(
        isA<ProfileGenerationFailure>().having(
          (e) => e.kind,
          'kind',
          ProfileFailureKind.requestRejected,
        ),
      ),
    );
    expect(ai.contexts, hasLength(1));
    expect(images.calls, 1);
  });
  test('a persistence failure after review retains the completed response and never retries inference as a schema repair', () async {
    ai.reviews.add(passingProfileReview(1));
    repository.afterWrite = (s) {
      if (s.stage == ProfileGenerationStage.reviewing && s.inFlight) {
        repository.failWrites = true;
      }
    };
    final operation = ProfileImageSession(repository);
    Future<void> work() => operation.run(
      scope: 'qa:board',
      sourceKey: sourceKey,
      intent: '',
      images: images,
      reviewer: ai,
      model: 'test',
      prompt: 'Without Pub?',
      reference: profilePng(),
      profile: profile(),
      active: () => true,
      normalize: (b) async => b,
      deliver: (_) async {},
    );
    await expectLater(
      work(),
      throwsA(
        isA<ProfileGenerationFailure>().having(
          (e) => e.kind,
          'kind',
          ProfileFailureKind.storage,
        ),
      ),
    );
    expect(ai.contexts, hasLength(1));
    repository.afterWrite = null;
    repository.failWrites = false;
    await work();
    expect(ai.contexts, hasLength(1));
    expect(images.calls, 1);
  });
  test('a persisted executable repair plan resumes at image correction without repeating planning', () async {
    ai.reviews.addAll([rejected(1), rejected(1), rejected(1), repairPlan()]);
    var active = true;
    repository.afterWrite = (s) {
      if (s.repairPlan != null &&
          s.stage == ProfileGenerationStage.generating) {
        active = false;
      }
    };
    await expectLater(
      run(active: () => active),
      throwsA(isA<StudioGenerationStopped>()),
    );
    expect(ai.contexts, hasLength(4));
    expect(images.calls, 3);
    repository.afterWrite = null;
    ai.reviews.add(passingProfileReview(1));
    await run(resume: true);
    expect(ai.contexts, hasLength(5));
    expect(images.calls, 4);
  });
  test(
    'account identity changes cannot continue inference into an old session',
    () async {
      ai.error = const CodexFailure('limitReached');
      await expectLater(run(), throwsA(isA<ProfileGenerationFailure>()));
      final state = repository.snapshots['qa:board']!;
      repository.snapshots['qa:board'] = state.copyWith(
        accountKey: profileGenerationDigest(utf8.encode('another account')),
      );
      ai.error = null;
      ai.reviews.add(passingProfileReview(1));
      await expectLater(
        run(resume: true),
        throwsA(
          isA<ProfileGenerationFailure>().having(
            (e) => e.code,
            'code',
            'account_changed',
          ),
        ),
      );
      expect(images.calls, 1);
      expect(ai.contexts, hasLength(1));
    },
  );
  test(
    'protocol classifications preserve safe categories and discard raw text',
    () {
      for (final entry in <Map<String, dynamic>, String>{
        {
          'data': {'httpStatusCode': 429, 'message': 'secret-token'},
        }: 'limitReached',
        {
          'error': {'httpStatusCode': 401},
        }: 'authenticationRejected',
        {
          'codexErrorInfo': {'httpConnectionFailed': {}},
        }: 'connectionLost',
        {'codexErrorInfo': 'contextWindowExceeded'}: 'invalidRequest',
        {'message': 'secret-token'}: 'requestFailed',
      }.entries) {
        expect(codexFailureCode(entry.key), entry.value);
      }
      final cyclic = <String, dynamic>{};
      cyclic['data'] = cyclic;
      expect(codexFailureCode(cyclic), 'requestFailed');
    },
  );
  test('cold resume after image delivery starts at validation and never regenerates completed pixels', () async {
    final reported =
        jsonDecode(
              File('test/fixtures/profile_fidelity/without_pub_resumption.json')
                  .readAsStringSync(),
            )['prompt']
            as String;
    var active = true;
    repository.afterWrite = (s) {
      if (s.stage == ProfileGenerationStage.validating) active = false;
    };
    await expectLater(
      run(active: () => active, request: reported),
      throwsA(isA<StudioGenerationStopped>()),
    );
    expect(images.calls, 1);
    expect(repository.snapshots['qa:board']!.candidate, image);
    repository.afterWrite = null;
    ai.reviews.add(passingProfileReview(1));
    expect(await run(resume: true, request: reported), image);
    expect(images.calls, 1);
    expect(ai.contexts, hasLength(1));
  });
  test('cold resume after normalized image starts at review with no duplicate image request', () async {
    var active = true;
    repository.afterWrite = (s) {
      if (s.stage == ProfileGenerationStage.reviewing &&
          s.review == null &&
          !s.inFlight) {
        active = false;
      }
    };
    await expectLater(
      run(active: () => active),
      throwsA(isA<StudioGenerationStopped>()),
    );
    repository.afterWrite = null;
    ai.reviews.add(passingProfileReview(1));
    await run(resume: true);
    expect(images.calls, 1);
    expect(repository.snapshots['qa:board']!.imagesRequested, 1);
  });
  test('cold resume after a completed passing review sends neither image nor review again', () async {
    var active = true;
    ai.reviews.add(passingProfileReview(1));
    repository.afterWrite = (s) {
      if (s.review != null) active = false;
    };
    await expectLater(
      run(active: () => active),
      throwsA(isA<StudioGenerationStopped>()),
    );
    repository.afterWrite = null;
    await run(resume: true);
    expect(images.calls, 1);
    expect(ai.contexts, hasLength(1));
  });
  test(
    'invalid review is repaired automatically using the same image',
    () async {
      ai.reviews.addAll([
        {'bad': 'response'},
        passingProfileReview(1),
      ]);
      await run();
      expect(images.calls, 1);
      expect(ai.contexts, hasLength(2));
      final second = jsonDecode(ai.prompts.last)['request'];
      expect(second['repairInvalidResponse']['code'], 'review_schema');
      expect(repository.snapshots['qa:board']!.textAttempts['review:1'], 2);
    },
  );
  test('invalid repair response is repaired automatically and every failed dimension remains mandatory', () async {
    ai.reviews.addAll([
      rejected(1),
      rejected(1),
      rejected(1),
      {'repairs': []},
      repairPlan(),
      passingProfileReview(1),
    ]);
    await run();
    expect(images.calls, 4);
    expect(ai.contexts, hasLength(6));
    final repaired = jsonDecode(ai.prompts[4])['request'];
    expect(repaired['repairInvalidResponse']['requiredFailedDimensions'], [
      'detailRichness',
    ]);
    expect(repository.snapshots['qa:board']!.textAttempts['replan:3'], 2);
  });
  test('reopen during failed repair planning resumes planning rather than regenerating or re-reviewing the first three images', () async {
    ai.reviews.addAll([
      rejected(1),
      rejected(1),
      rejected(1),
      {'invalid': true},
      {'invalid': true},
      {'invalid': true},
    ]);
    await expectLater(
      run(),
      throwsA(
        isA<ProfileGenerationFailure>()
            .having((e) => e.stage, 'stage', ProfileGenerationStage.replanning)
            .having((e) => e.kind, 'kind', ProfileFailureKind.invalidResponse),
      ),
    );
    expect(images.calls, 3);
    final previous = ai.contexts.length;
    ai.reviews.addAll([repairPlan(), passingProfileReview(1)]);
    await run(resume: true);
    expect(images.calls, 4);
    expect(ai.contexts.length - previous, 2);
    expect(repository.snapshots['qa:board']!.history, hasLength(3));
  });
  test('a transient review connection failure recovers automatically without a new image', () async {
    var first = true;
    repository.afterWrite = (s) {
      if (s.stage == ProfileGenerationStage.reviewing && s.inFlight) {
        ai.error = first ? const CodexFailure('connectionLost') : null;
        first = false;
      }
    };
    ai.reviews.add(passingProfileReview(1));
    await run();
    expect(images.calls, 1);
    expect(ai.contexts, hasLength(2));
  });
  test('usage limit is diagnosed at its real stage and reopening retries only that stage', () async {
    ai.error = const CodexFailure('limitReached');
    await expectLater(
      run(),
      throwsA(
        isA<ProfileGenerationFailure>()
            .having((e) => e.kind, 'kind', ProfileFailureKind.usageLimit)
            .having((e) => e.stage, 'stage', ProfileGenerationStage.reviewing),
      ),
    );
    expect(images.calls, 1);
    ai.error = null;
    ai.reviews.add(passingProfileReview(1));
    await run(resume: true);
    expect(images.calls, 1);
  });
  test('source, model input and requested wording changes cannot resume an old session or spend inference', () async {
    ai.error = const CodexFailure('limitReached');
    await expectLater(run(), throwsA(isA<ProfileGenerationFailure>()));
    ai.error = null;
    for (final changes in [
      (sourceKey, 'Changed request'),
      (profileGenerationDigest([2]), 'Without Pub?'),
    ]) {
      await expectLater(
        run(resume: true, source: changes.$1, request: changes.$2),
        throwsA(
          isA<ProfileGenerationFailure>().having(
            (e) => e.kind,
            'kind',
            ProfileFailureKind.staleInput,
          ),
        ),
      );
    }
    expect(images.calls, 1);
    expect(ai.contexts, hasLength(1));
  });
  test('image reservations survive a crash before dispatch and cannot reset the request ceiling', () async {
    for (var n = 0; n < 6; n++) {
      var active = true;
      repository.afterWrite = (s) {
        if (s.stage == ProfileGenerationStage.generating &&
            s.inFlight &&
            s.imagesRequested == n + 1) {
          active = false;
        }
      };
      await expectLater(
        run(active: () => active),
        throwsA(isA<StudioGenerationStopped>()),
      );
    }
    repository.afterWrite = null;
    await expectLater(
      run(resume: true),
      throwsA(
        isA<ProfileGenerationFailure>().having(
          (e) => e.kind,
          'kind',
          ProfileFailureKind.budget,
        ),
      ),
    );
    expect(repository.snapshots['qa:board']!.imagesRequested, 6);
    expect(images.calls, 0);
  });
  test('a failed checkpoint write after image output retains the pixels for an in-process save retry', () async {
    final operation = ProfileImageSession(repository);
    repository.afterWrite = (s) {
      if (s.stage == ProfileGenerationStage.generating && s.inFlight) {
        repository.failWrites = true;
      }
    };
    Future<void> work() => operation.run(
      scope: 'qa:board',
      sourceKey: sourceKey,
      intent: '',
      images: images,
      reviewer: ai,
      model: 'test',
      prompt: 'Without Pub?',
      reference: profilePng(),
      profile: profile(),
      active: () => true,
      normalize: (b) async => b,
      deliver: (_) async {},
    );
    await expectLater(
      work(),
      throwsA(
        isA<ProfileGenerationFailure>().having(
          (e) => e.kind,
          'kind',
          ProfileFailureKind.storage,
        ),
      ),
    );
    expect(images.calls, 1);
    repository.failWrites = false;
    repository.afterWrite = null;
    ai.reviews.add(passingProfileReview(1));
    await work();
    expect(images.calls, 1);
    expect(
      repository.snapshots['qa:board']!.stage,
      ProfileGenerationStage.ready,
    );
  });
  test('candidate write failure survives reopening without generation or visual review replay', () async {
    final operation = ProfileImageSession(repository);
    ai.reviews.add(passingProfileReview(1));
    Future<void> work(ProfileImageSession op, bool fail) => op.run(
      scope: 'qa:board',
      sourceKey: sourceKey,
      intent: '',
      images: images,
      reviewer: ai,
      model: 'test',
      prompt: 'Without Pub?',
      reference: profilePng(),
      profile: profile(),
      active: () => true,
      normalize: (b) async => b,
      deliver: (_) async {
        if (fail) throw const FileSystemException('disk');
      },
    );
    await expectLater(
      work(operation, true),
      throwsA(
        isA<ProfileGenerationFailure>().having(
          (e) => e.code,
          'code',
          'candidate_write',
        ),
      ),
    );
    expect(
      repository.snapshots['qa:board']!.stage,
      ProfileGenerationStage.ready,
    );
    final connections = ai.connections;
    ai.offline = true;
    await work(ProfileImageSession(repository), false);
    expect(
      ai.connections,
      connections,
      reason: 'Reviewed delivery is offline local work.',
    );
    expect(images.calls, 1);
    expect(ai.contexts, hasLength(1));
  });
  test('the actual cubit reopens a saved session without changing approved art or the source draft until reviewed delivery', () async {
    final draft = MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        reference: base64Encode(profilePng()),
        profile: profile(),
        boards: [
          ReferenceBoard(
            id: 'board',
            title: 'Without Pub?',
            prompt: 'Detailed board',
            profile: profile(),
            image: base64Encode(profilePng()),
            approved: true,
          ),
        ],
      );
    ReferenceCubit cubit() => ReferenceCubit(
      projectId: 'saved-project',
      repository: draft,
      images: images,
      planner: ai,
      model: 'test',
      generationSessions: repository,
      ownsImages: false,
    );
    var c = cubit();
    await c.load();
    final before = c.state.document.encode();
    ai.error = const CodexFailure('limitReached');
    await c.generate('board', 'Retain original wording');
    expect(c.state.document.encode(), before);
    expect(c.state.generationFailure!.stage, ProfileGenerationStage.reviewing);
    await c.close();
    ai.error = null;
    ai.reviews.add(passingProfileReview(1));
    // A future single-reference selection cannot replace this board's frozen profile.
    draft.doc = draft.doc!.copyWith(reference: base64Encode(image));
    c = cubit();
    await c.load();
    expect(c.hasPendingBoardGeneration('board'), true);
    await c.resumeGeneration('board');
    expect(images.calls, 1);
    expect(c.state.document.boards.single.image, base64Encode(profilePng()));
    expect(c.state.document.boards.single.approved, true);
    expect(c.state.document.boards.single.candidate, isNotNull);
    expect(c.hasPendingBoardGeneration('board'), false);
    await c.close();
  });

  test('an operating-system process lock rejects a second owner and releases after a crash', () async {
    final root = await Directory.systemTemp.createTemp(
      'profile-session-process-lock-',
    );
    Process? child;
    try {
      final files = FileProfileGenerationSessions(root);
      final path =
          '${root.path}/${profileGenerationDigest(utf8.encode('qa:board'))}.json.lock';
      child = await Process.start('python3', [
        '-u',
        '-c',
        "import fcntl,sys; f=open(sys.argv[1],'a'); fcntl.lockf(f,fcntl.LOCK_EX|fcntl.LOCK_NB); print('locked',flush=True); sys.stdin.read()",
        path,
      ]);
      expect(
        await child.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .first,
        'locked',
      );
      await expectLater(
        files.open('qa:board'),
        throwsA(
          isA<ProfileGenerationFailure>().having(
            (e) => e.kind,
            'kind',
            ProfileFailureKind.busy,
          ),
        ),
      );
      child.kill(ProcessSignal.sigkill);
      await child.exitCode;
      child = null;
      final lease = await files.open('qa:board');
      await lease.close();
    } finally {
      child?.kill();
      await root.delete(recursive: true);
    }
  });
  test('missing or changed content-addressed image blobs cannot be delivered or trigger inference', () async {
    final root = await Directory.systemTemp.createTemp(
      'profile-session-image-corruption-',
    );
    try {
      final files = FileProfileGenerationSessions(root);
      ai.reviews.add(passingProfileReview(1));
      await run(store: files);
      final folder = root.listSync().whereType<Directory>().single;
      final pngFile = folder.listSync().whereType<File>().single;
      final original = await pngFile.readAsBytes();
      for (final missing in [false, true]) {
        if (missing) {
          await pngFile.delete();
        } else {
          await pngFile.writeAsBytes([1, 2, 3]);
        }
        await expectLater(
          run(store: files, resume: true),
          throwsA(
            isA<ProfileGenerationFailure>().having(
              (e) => e.kind,
              'kind',
              ProfileFailureKind.corruptSession,
            ),
          ),
        );
        await pngFile.writeAsBytes(original);
      }
      expect(images.calls, 1);
      expect(ai.contexts, hasLength(1));
    } finally {
      await root.delete(recursive: true);
    }
  });
  test('file sessions use small manifests and immutable images, and exclude concurrent owners', () async {
    final root = await Directory.systemTemp.createTemp(
      'profile-session-contract-',
    );
    try {
      final files = FileProfileGenerationSessions(root);
      ai.reviews.add(passingProfileReview(1));
      await run(store: files);
      final manifest = root.listSync().whereType<File>().singleWhere(
        (f) => f.path.endsWith('.json'),
      );
      final json = jsonDecode(await manifest.readAsString()) as Map;
      expect(json['candidate'].containsKey('png'), false);
      final lock = await files.open('qa:board');
      await expectLater(
        FileProfileGenerationSessions(root).open('qa:board'),
        throwsA(
          isA<ProfileGenerationFailure>().having(
            (e) => e.kind,
            'kind',
            ProfileFailureKind.busy,
          ),
        ),
      );
      await lock.close();
      final reopened = FileProfileGenerationSessions(root);
      await run(store: reopened, resume: true);
      expect(images.calls, 1);
      expect(ai.contexts, hasLength(1));
    } finally {
      await root.delete(recursive: true);
    }
  });
  test('damaged file checkpoints fail closed and an explicit new run preserves the damaged manifest', () async {
    final root = await Directory.systemTemp.createTemp(
      'profile-session-corrupt-',
    );
    try {
      final files = FileProfileGenerationSessions(root);
      ai.reviews.add(passingProfileReview(1));
      await run(store: files);
      final manifest = root.listSync().whereType<File>().singleWhere(
        (f) => f.path.endsWith('.json'),
      );
      await manifest.writeAsString('{broken');
      await expectLater(
        run(store: files, resume: true),
        throwsA(
          isA<ProfileGenerationFailure>().having(
            (e) => e.kind,
            'kind',
            ProfileFailureKind.corruptSession,
          ),
        ),
      );
      expect(images.calls, 1);
      final lease = await files.open('qa:board');
      try {
        ai.reviews.add(passingProfileReview(1));
        await generateProfileImage(
          images,
          reviewer: ai,
          model: 'test',
          prompt: 'Without Pub?',
          reference: profilePng(),
          profile: profile(),
          sourceKey: sourceKey,
          journal: ProfileGenerationJournal(lease),
          startNew: true,
        );
      } finally {
        await lease.close();
      }
      expect(
        root.listSync().whereType<File>().where(
          (f) => f.path.contains('.preserved-'),
        ),
        hasLength(1),
      );
      expect(images.calls, 2);
    } finally {
      await root.delete(recursive: true);
    }
  });
}
