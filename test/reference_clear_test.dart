import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';

import 'reference_studio_test.dart' as helpers;
import 'script_studio_test.dart';

class LatePlanner extends FakeStudioAi {
  int cancels = 0;
  @override
  Future<void> cancel() async {
    cancels++;
  }
}

class LateImages extends helpers.FakeImages {
  LateImages() : super(Uint8List(0));
  final reply = Completer<Uint8List>();
  int cancels = 0;
  int generations = 0;
  @override
  Future<Uint8List> generate({
    required String model,
    required String prompt,
    required Uint8List reference,
    Uint8List? target,
  }) {
    generations++;
    return reply.future;
  }

  @override
  Future<void> cancel() async {
    cancels++;
  }
}

class SlowRepository extends helpers.MemoryReferenceRepository {
  Completer<void>? hold;
  final entered = Completer<void>();
  @override
  Future<void> write(String id, ReferenceDocument doc) async {
    final wait = hold;
    if (wait != null) {
      if (!entered.isCompleted) entered.complete();
      await wait.future;
    }
    await super.write(id, doc);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late helpers.MemoryReferenceRepository repo;
  late LatePlanner planner;
  late LateImages images;
  late ReferenceCubit c;
  ReferenceDocument initial() => ReferenceDocument(
    reference: base64Encode([1, 2, 3]),
    referenceName: 'Style',
    script: 'Old script',
    boards: [
      ReferenceBoard(
        id: 'approved',
        title: 'Kept',
        prompt: 'kept',
        approved: true,
        image: 'original',
        wholeSvg: 'original-svg',
      ),
      ReferenceBoard(id: 'draft', title: 'Draft', prompt: 'pending'),
    ],
  );
  setUp(() {
    repo = helpers.MemoryReferenceRepository()..doc = initial();
    planner = LatePlanner();
    images = LateImages();
    c = ReferenceCubit(
      projectId: 'p',
      repository: repo,
      images: images,
      planner: planner,
      model: 'test',
    );
  });
  tearDown(() async {
    await c.close();
    await planner.close();
  });
  test('clear and undo preserve reference and approved art; fresh plans still work', () async {
    await c.load();
    final before = c.state.document.encode();
    expect(await c.clearDraft(), true);
    expect(c.state.document.script, '');
    expect(c.state.document.referenceName, 'Style');
    expect(c.state.document.boards.single.wholeSvg, 'original-svg');
    expect(repo.doc!.encode(), c.state.document.encode());
    expect(c.canUndoClear, true);
    await c.undoClear();
    expect(c.state.document.encode(), before);
    await c.clearDraft();
    planner.answers.add({
      'scenes': [
        {'title': 'New', 'prompt': 'New content'},
      ],
    });
    await c.plan('Replacement script');
    expect(c.state.document.script, 'Replacement script');
    expect(c.state.document.boards.map((b) => b.title), ['Kept', 'New']);
  });
  test('late planning result cannot resurrect cleared draft or finish a newer request', () async {
    await c.load();
    final old = Completer<Map<String, dynamic>>();
    planner.pending = old;
    final work = c.plan('In flight');
    await Future<void>.delayed(Duration.zero);
    await c.clearDraft();
    final next = Completer<Map<String, dynamic>>();
    planner.pending = next;
    final newWork = c.plan('New');
    await Future<void>.delayed(Duration.zero);
    old.complete({
      'scenes': [
        {'title': 'Stale', 'prompt': 'Stale'},
      ],
    });
    await work;
    expect(c.state.busy, true);
    expect(c.state.document.script, '');
    next.complete({
      'scenes': [
        {'title': 'Fresh', 'prompt': 'Fresh'},
      ],
    });
    await newWork;
    expect(repo.doc!.boards.last.title, 'Fresh');
    expect(c.state.busy, false);
  });
  test(
    'clear before model resolution prevents starting an obsolete image request',
    () async {
      await c.load();
      final work = c.generate('draft', '');
      final clear = c.clearDraft();
      await work;
      expect(await clear, true);
      expect(images.generations, 0);
      expect(c.state.document.script, '');
    },
  );
  test('late generated image cannot change approved art after clear', () async {
    await c.load();
    final work = c.generate('draft', '');
    await Future<void>.delayed(Duration.zero);
    await c.clearDraft();
    images.reply.complete(Uint8List.fromList([1, 2, 3]));
    await work;
    expect(c.state.document.boards.single.id, 'approved');
    expect(c.state.message, contains('Prompt cleared'));
    expect(images.cancels, 1);
    expect(planner.cancels, 1);
  });
  test('reset write follows an already running repository write', () async {
    await c.close();
    final slow = SlowRepository()..doc = initial();
    repo = slow;
    c = ReferenceCubit(
      projectId: 'p',
      repository: slow,
      images: images,
      planner: planner,
      model: 'test',
    );
    await c.load();
    slow.hold = Completer<void>();
    planner.answers.add({
      'scenes': [
        {'title': 'Soon stale', 'prompt': 'Old'},
      ],
    });
    final work = c.plan('In flight');
    await slow.entered.future;
    final clear = c.clearDraft();
    slow.hold!.complete();
    await work;
    expect(await clear, true);
    expect(repo.doc!.script, '');
    expect(repo.doc!.boards.single.id, 'approved');
  });
  test(
    'failed undo remains retryable without changing the cleared document',
    () async {
      await c.load();
      final before = c.state.document.encode();
      await c.clearDraft();
      final cleared = c.state.document.encode();
      repo.fail = true;
      expect(await c.undoClear(), false);
      expect(c.state.document.encode(), cleared);
      expect(c.canUndoClear, true);
      repo.fail = false;
      expect(await c.undoClear(), true);
      expect(c.state.document.encode(), before);
    },
  );
  test('failed clear preserves the previous document', () async {
    await c.load();
    final before = c.state.document.encode();
    repo.fail = true;
    expect(await c.clearDraft(), false);
    expect(c.state.document.encode(), before);
    expect(c.state.busy, false);
    expect(c.state.message, contains('Could not clear'));
  });
}
