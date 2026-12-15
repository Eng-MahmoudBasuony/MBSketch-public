import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_draft_edits.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_draft_writer.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_operation_controller.dart';

import 'reference_studio_test.dart' as helpers;
import 'script_studio_test.dart' show FakeStudioAi;

class _PausedImages extends helpers.FakeImages {
  _PausedImages() : super(Uint8List(0));
  final started = Completer<void>();
  final resume = Completer<void>();
  @override
  Future<void> cancel() {
    started.complete();
    return resume.future;
  }
}

void main() {
  test(
    'superseding a clear while providers cancel cannot claim a saved reset',
    () async {
      var active = true;
      final original = ReferenceDocument(script: 'keep this');
      final repository = helpers.MemoryReferenceRepository()..doc = original;
      final images = _PausedImages();
      final planner = FakeStudioAi();
      addTearDown(planner.close);
      final session = ReferenceCubit(
        projectId: 'p',
        repository: repository,
        images: images,
        planner: planner,
        model: 'test',
        isOperationCurrent: () => active,
      );
      addTearDown(session.close);
      await session.load();
      final clear = session.clearDraft();
      await images.started.future;
      expect(await session.clearDraft(), isFalse);
      active = false;
      images.resume.complete();
      expect(await clear, isFalse);
      expect(repository.doc, same(original));
      expect(session.state.document.script, 'keep this');
      expect(session.state.busy, isFalse);
      expect(session.canUndoClear, isFalse);
    },
  );

  test(
    'a failed queued write does not prevent the next draft from saving',
    () async {
      final repo = helpers.MemoryReferenceRepository()..fail = true;
      final writer = ReferenceDraftWriter(repo, 'p');
      final published = <String>[];
      Future<void> save(String text) => writer.save(
        ReferenceDocument(script: text),
        active: () => true,
        onSaved: (doc) => published.add(doc.script),
      );
      await expectLater(save('failed'), throwsException);
      repo.fail = false;
      await save('recovered');
      await writer.drained;
      expect(repo.doc?.script, 'recovered');
      expect(published, ['recovered']);
    },
  );

  test('nested drafts have independent operation identities and reset invalidates old work', () async {
    final outer = ReferenceOperationController();
    final inner = ReferenceOperationController();
    final completions = <String>[];
    Future<void> run(
      ReferenceOperationController owner,
      Future<void> Function() work,
    ) => owner.run(
      work,
      onComplete: () => completions.add('done'),
      onFailure: (error) => fail('$error'),
    );
    await run(outer, () async {
      expect(inner.obsolete, isFalse);
      await run(inner, () async {
        await inner.reset(() async {});
        expect(inner.obsolete, isTrue);
        expect(outer.obsolete, isFalse);
      });
    });
    expect(completions, ['done']);
  });

  test(
    'scene editing validates original input and keeps the prior snapshot',
    () {
      final draft = ReferenceDocument(reference: 'a');
      final text = 'x' * 81;
      final updated = draft.appendScene(' $text ', transition: 2);
      expect(draft.boards, isEmpty);
      expect(updated.boards.single.title, 'x' * 80);
      expect(updated.boards.single.prompt, text);
      expect(updated.sceneTransition, 2);
      expect(() => draft.withTransition(4), throwsFormatException);
      expect(
        () => draft.appendScene(' ', transition: 1),
        throwsFormatException,
      );
      expect(
        () => draft.appendScene('x' * 5001, transition: 1),
        throwsFormatException,
      );
    },
  );
}
