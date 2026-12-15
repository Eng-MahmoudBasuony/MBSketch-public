import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_profiles/domain/profile_generation_snapshot.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';

import 'reference_studio_test.dart'
    show MemoryReferenceRepository, FakeImages, FakeVectorizer;
import 'script_studio_test.dart' show FakeStudioAi;

class _PausedSessions extends Fake
    implements ProfileGenerationSessionRepository {
  final entered = Completer<void>();
  final release = Completer<void>();
  bool pause = false;

  @override
  Future<ProfileGenerationSessionInfo?> describe(String scope) async {
    if (pause) {
      if (!entered.isCompleted) entered.complete();
      await release.future;
    }
    return null;
  }
}

class _PausedCrop extends ReferenceCubit {
  _PausedCrop({
    required super.repository,
    required super.vectorizer,
    required super.planner,
    super.generationSessions,
  }) : super(
         projectId: 'test',
         images: FakeImages(Uint8List(0)),
         model: 'test',
       );

  final entered = Completer<void>();
  final release = Completer<Uint8List>();

  @override
  Future<Uint8List> cropImage(String png, Rect r) {
    entered.complete();
    return release.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MemoryReferenceRepository repo;
  late FakeVectorizer tracer;
  late _PausedSessions sessions;
  late _PausedCrop cubit;

  setUp(() async {
    repo = MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        script: 'keep',
        reference: 'AQID',
        boards: [
          ReferenceBoard(
            id: 'board',
            title: 'Board',
            prompt: 'Draw',
            image: 'AQID',
            approved: true,
            parts: [
              ReferencePart(
                id: 'part',
                name: 'Part',
                crop: const Rect.fromLTWH(0, 0, 1, 1),
              ),
            ],
          ),
        ],
      );
    tracer = FakeVectorizer();
    sessions = _PausedSessions();
    final planner = FakeStudioAi();
    addTearDown(planner.close);
    cubit = _PausedCrop(
      repository: repo,
      vectorizer: tracer,
      planner: planner,
      generationSessions: sessions,
    );
    addTearDown(() async {
      if (!cubit.isClosed) await cubit.close();
    });
    await cubit.load();
  });

  test(
    'close during cancellation checkpoint refresh cannot emit after close',
    () async {
      sessions.pause = true;
      final work = cubit.traceRegions('board');
      await cubit.entered.future;
      final stopping = cubit.cancelGeneration();
      await sessions.entered.future;
      expect(await cubit.clearDraft(), isFalse);
      await cubit.close();
      sessions.release.complete();
      cubit.release.complete(Uint8List(0));
      await Future.wait([work, stopping]);
      expect(repo.doc!.script, 'keep');
      expect(tracer.calls, 0);
    },
  );

  for (final batch in [false, true]) {
    test(
      'cancel during crop prevents a late native trace (batch: $batch)',
      () async {
        final work = batch
            ? cubit
                  .prepareScenes(const Size(960, 540), separateElements: true)
                  .then<void>((result) => expect(result, isNull))
            : cubit.traceRegions('board');
        await cubit.entered.future;
        if (batch) {
          await cubit.cancelPreparation();
        } else {
          await cubit.cancelGeneration();
        }
        cubit.release.complete(Uint8List(0));
        await work;
        expect(tracer.calls, 0);
        expect(cubit.state.busy, isFalse);
        expect(repo.doc!.boards.single.parts.single.svg, isNull);
      },
    );
  }
}
