import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/reference_document.dart';
import 'package:mbsketch/features/video_director/domain/director_preparation.dart';
import 'package:mbsketch/features/video_director/infrastructure/director_preparation_io.dart';
import 'package:mbsketch/features/video_director/infrastructure/director_preparation_stub.dart'
    as memory;

import 'reference_studio_test.dart' show png;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late FileDirectorPreparationRepository store;
  late DirectorPreparation prepared;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('mbsketch-preparation-test-');
    store = FileDirectorPreparationRepository(root);
    final image = base64Encode(await png(const Color(0xffffffff)));
    final board = ReferenceBoard(
      id: 'board',
      title: 'Named files',
      prompt: 'Complete files',
      narration: 'A complete explanation',
      approved: true,
      image: image,
      parts: [
        for (var i = 0; i < 2; i++)
          ReferencePart(
            id: 'part-$i',
            name: 'File $i',
            crop: Rect.fromLTWH(i * .5, 0, .5, 1),
            image: image,
            svg: '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="10" height="10"/></svg>',
          ),
      ],
    );
    prepared = DirectorPreparation(
      projectId: 'project',
      input: 'a' * 64,
      reference: 'b' * 64,
      story: {'boards': [], 'scenes': []},
      boards: [board],
    );
  });
  tearDown(() async {
    await root.delete(recursive: true);
  }); // Only this test's newly created temporary cache.

  test('source, style, audio bytes/order/trims, model and canvas participate in exact preparation identity', () {
    final input = <String, Object?>{
      'audio': ['first', 'second'],
      'sources': [
        {'trimStart': 0, 'duration': 2},
      ],
      'reference': Uint8List.fromList([1, 2]),
      'model': 'model',
      'settings': {'width': 960},
      'sourceMaterial': 'verbatim source',
    };
    final original = directorPreparationIdentity(input);
    for (final changed in [
      {
        ...input,
        'audio': ['second', 'first'],
      },
      {
        ...input,
        'audio': ['different', 'second'],
      },
      {
        ...input,
        'audio': ['first', 'second', 'third'],
      },
      {
        ...input,
        'sources': [
          {'trimStart': 1, 'duration': 1},
        ],
      },
      {
        ...input,
        'reference': Uint8List.fromList([1, 3]),
      },
      {...input, 'model': 'different'},
      {
        ...input,
        'settings': {'width': 1920},
      },
      {...input, 'sourceMaterial': 'changed source'},
    ]) {
      expect(directorPreparationIdentity(changed), isNot(original));
    }
    expect(directorPreparationIdentity(input), original);
  });

  test('atomic save/reopen retains source/region hashes and only the matching project owns it', () async {
    await store.write('project', prepared, active: () => true);
    final restored = await FileDirectorPreparationRepository(root)
        .read('project');
    expect(restored!.toJson(), prepared.toJson());
    expect(await store.read('other'), isNull);
    await expectLater(
      store.write('other', prepared, active: () => true),
      throwsFormatException,
    );
    expect(
      root
          .listSync()
          .whereType<File>()
          .map((f) => f.path)
          .where((p) => p.endsWith('.pending')),
      isEmpty,
    );
  });

  test('corrupt JSON, wrong types, changed story/source/regions and oversize files cannot be reused', () async {
    await store.write('project', prepared, active: () => true);
    final file = root.listSync().whereType<File>().single;
    final valid = prepared.toJson();
    final variants = <Object>[
      'not-json',
      [],
      {'boards': 'wrong'},
      {...valid, 'projectId': 'other'},
      {...valid, 'story': []},
      for (final revision in [1.0, 2.0, 0, 3, '2', false])
        {...valid, 'sourceIdentityRevision': revision},
      {
        ...valid,
        'story': {'changed': true},
      },
      {
        ...valid,
        'boards': [
          {
            'board': {'parts': false},
          },
        ],
      },
    ];
    final source = jsonDecode(jsonEncode(valid)) as Map;
    source['boards'][0]['board']['image'] = base64Encode([9, 8, 7]);
    variants.add(source);
    final bounds = jsonDecode(jsonEncode(valid)) as Map;
    bounds['boards'][0]['board']['parts'][0]['crop'][0] = .25;
    variants.add(bounds);
    for (final value in variants) {
      await file.writeAsString(
        value == 'not-json' ? 'not-json' : jsonEncode(value),
      );
      expect(
        await store.read('project'),
        isNull,
        reason: 'Malformed preparation must not be reused',
      );
    }
    final sparse = await file.open(mode: FileMode.write);
    await sparse.truncate(directorPreparationMaxBytes + 1);
    await sparse.close();
    expect(await store.read('project'), isNull);
  });

  test(
    'late cancellation leaves the previously reviewed checkpoint intact',
    () async {
      await store.write('project', prepared, active: () => true);
      final before = root
          .listSync()
          .whereType<File>()
          .single
          .readAsStringSync();
      var active = true;
      final pending = store.write(
        'project',
        DirectorPreparation(
          projectId: 'project',
          input: 'c' * 64,
          reference: prepared.reference,
          story: prepared.story,
        ),
        active: () => active,
      );
      active = false;
      await pending;
      expect(
        root.listSync().whereType<File>().single.readAsStringSync(),
        before,
      );
    },
  );
  test('file and memory repositories share ownership, snapshot and cancellation contracts', () async {
    for (final repository in <DirectorPreparationRepository>[
      store,
      await memory.createDirectorPreparationRepository(),
    ]) {
      await repository.write('project', prepared, active: () => true);
      expect((await repository.read('project'))!.toJson(), prepared.toJson());
      expect(await repository.read('other'), isNull);
      await expectLater(
        repository.write('other', prepared, active: () => true),
        throwsFormatException,
      );
      await repository.write(
        'project',
        DirectorPreparation(
          projectId: 'project',
          input: 'c' * 64,
          reference: prepared.reference,
          story: prepared.story,
        ),
        active: () => false,
      );
      expect((await repository.read('project'))!.toJson(), prepared.toJson());
    }
  });
  test('pending source/regions and classifications survive reopen without becoming reviewed', () async {
    final candidate = ReferenceBoard.fromJson({
      ...prepared.boards.first.toJson(),
      'id': 'pending-board',
    });
    final pending = DirectorPreparation(
      projectId: 'project',
      input: prepared.input,
      reference: prepared.reference,
      story: prepared.story,
    ).classified(candidate.id, false).pending(candidate);
    await store.write('project', pending, active: () => true);
    final restored = (await store.read('project'))!;
    expect(restored.boards, isEmpty);
    expect(restored.pendingBoards.single.toJson(), candidate.toJson());
    expect(restored.classifiedKinds[candidate.id], false);
    final promoted = restored.reviewed(candidate);
    expect(promoted.pendingBoards, isEmpty);
    expect(promoted.boards, hasLength(1));
    final broken = restored.toJson();
    broken['pendingBoards'][0]['state'] = 'approved';
    expect(() => DirectorPreparation.fromJson(broken), throwsFormatException);
  });
  test(
    'a region correction is durably bounded without approving pending artwork',
    () async {
      final pending = prepared.pendingBoards.isEmpty
          ? DirectorPreparation(
              projectId: prepared.projectId,
              input: prepared.input,
              reference: prepared.reference,
              story: prepared.story,
              pendingBoards: [prepared.boards.first],
            )
          : prepared;
      final corrected = pending.separationRepairStarted('board');
      await store.write('project', corrected, active: () => true);
      final reopened = (await store.read('project'))!;
      expect(reopened.separationRepairs['board'], 1);
      expect(reopened.boards, isEmpty);
      expect(
        reopened.pendingBoards.single.image,
        pending.pendingBoards.single.image,
      );
      expect(
        () => reopened.separationRepairStarted('board'),
        throwsFormatException,
      );
      expect(
        reopened
            .reviewed(reopened.pendingBoards.single)
            .separationRepairs['board'],
        1,
      );
      for (final invalid in [0, 2, -1, '1']) {
        final json = reopened.toJson()
          ..['separationRepairs'] = {'board': invalid};
        expect(() => DirectorPreparation.fromJson(json), throwsFormatException);
      }
    },
  );
}
