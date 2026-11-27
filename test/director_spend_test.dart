import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/script_studio/infrastructure/codex_rpc_client.dart';
import 'package:mbsketch/features/video_director/application/director_spend_operation.dart';
import 'package:mbsketch/features/video_director/domain/director_spend.dart';
import 'package:mbsketch/features/video_director/domain/director_spend_estimate.dart';
import 'package:mbsketch/features/video_director/infrastructure/director_spend_io.dart';
import 'package:mbsketch/features/video_director/infrastructure/director_spend_rpc.dart';

class _Rpc implements CodexRpc {
  int turns = 0;
  bool fail = false;
  Completer<void>? waiting;
  final account = <String, dynamic>{
    'type': 'chatgpt',
    'email': 'test@example.invalid',
  };
  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();
  @override
  Future<void> connect() async {}
  @override
  Future<void> close() async {}
  @override
  Future<Map<String, dynamic>> request(
    String method,
    Map<String, dynamic> params,
  ) async {
    if (method == 'account/read') return {'account': account};
    if (method == 'thread/start') {
      return {
        'thread': {'id': 'thread'},
      };
    }
    if (method == 'turn/start') {
      turns++;
      if (waiting != null) await waiting!.future;
      if (fail) throw StateError('Synthetic transport failure');
      return {
        'turn': {'id': 'turn'},
      };
    }
    return {};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  setUp(
    () async => directory = await Directory.systemTemp.createTemp(
      'director-spend-contract-',
    ),
  );
  tearDown(() async => directory.delete(recursive: true));

  Future<(DirectorSpendOperation, DirectorSpendRpc, _Rpc)> setup({
    int text = 2,
    int images = 1,
  }) async {
    final op = DirectorSpendOperation(
      FileDirectorSpendRepository(directory),
      scopeId: 'project',
      limits: DirectorSpendLimits(text: text, images: images),
    );
    final inner = _Rpc(),
        rpc = DirectorSpendRpc(_Rpc(), op, DirectorSpendKind.text);
    // Return the exact synthetic transport used by the decorator.
    await rpc.request('account/read', {});
    await op.prepare(
      input: {'project': 'unchanged', 'style': 'same'},
      model: 'model',
    );
    await rpc.close();
    final actual = DirectorSpendRpc(inner, op, DirectorSpendKind.text);
    await actual.request('account/read', {});
    return (op, actual, inner);
  }

  test('replacement estimates discard completed source work and check before further dispatch', () async {
    final (operation, rpc, inner) = await setup(text: 6, images: 1);
    await operation.plan(
      ['board'],
      1,
      prepared: {
        'board': DirectorEstimatedBoard(
          kind: DirectorEstimatedBoardKind.illustration,
          hasImage: true,
          completed: DirectorEstimatedStep.values.toSet(),
        ),
      },
    );
    expect(operation.snapshot.estimate!.textRemaining, 2);
    await operation.replacingBoard('board');
    expect(operation.snapshot.estimate!.textRemaining, 4);
    await operation.classified('board', false);
    expect(operation.snapshot.estimate!.textRemaining, 6);
    // All six text slots fit, but this generated branch also needs an image.
    // Use a separately constrained image limit to prove the durable barrier.
    await operation.authorizeLimits(DirectorSpendLimits(text: 6, images: 0));
    await expectLater(operation.verifyRemaining(), throwsFormatException);
    await expectLater(
      rpc.request('turn/start', {'model': 'model', 'threadId': 'thread'}),
      throwsFormatException,
    );
    expect(inner.turns, 0);
    await rpc.close();
    await operation.close();
  });

  const turn = <String, dynamic>{'model': 'model', 'threadId': 'thread'};

  test('successful, failed and unknown requests consume durable slots; restart does not reset', () async {
    final (op, rpc, inner) = await setup();
    await rpc.request('turn/start', turn);
    inner.fail = true;
    await expectLater(rpc.request('turn/start', turn), throwsStateError);
    await expectLater(rpc.request('turn/start', turn), throwsFormatException);
    expect(inner.turns, 2);
    expect(op.snapshot.record!.reservations.map((r) => r.outcome), [
      DirectorSpendOutcome.accepted,
      DirectorSpendOutcome.uncertain,
    ]);
    await rpc.close();
    await op.close();
    final (resumed, next, transport) = await setup(text: 100);
    expect(
      resumed.snapshot.record!.limits.text,
      2,
      reason: 'Restart cannot increase a persisted ceiling',
    );
    await expectLater(next.request('turn/start', turn), throwsFormatException);
    expect(transport.turns, 0);
    await next.close();
    await resumed.close();
  });

  test('text vision and segmenter clients share one reservation budget while images use their own ceiling', () async {
    final (op, text, first) = await setup();
    final visionInner = _Rpc(), imageInner = _Rpc();
    final vision = DirectorSpendRpc(visionInner, op, DirectorSpendKind.text);
    final image = DirectorSpendRpc(imageInner, op, DirectorSpendKind.image);
    await vision.request('account/read', {});
    await image.request('account/read', {});
    await Future.wait([
      text.request('turn/start', turn),
      vision.request('turn/start', turn),
    ]);
    await expectLater(
      vision.request('turn/start', turn),
      throwsFormatException,
    );
    await image.request('turn/start', turn);
    await expectLater(image.request('turn/start', turn), throwsFormatException);
    expect(first.turns + visionInner.turns, 2);
    expect(imageInner.turns, 1);
    await text.close();
    await vision.close();
    await image.close();
    await op.close();
  });

  test(
    'concurrent independent repositories cannot exceed the persisted ceiling',
    () async {
      final identity = 'a' * 64, account = 'b' * 64;
      await FileDirectorSpendRepository(directory).transact(
        identity,
        (_) => DirectorSpendRecord(
          identity: identity,
          account: account,
          model: 'model',
          limits: DirectorSpendLimits(text: 3),
        ),
      );
      final results = await Future.wait([
        for (var i = 0; i < 12; i++)
          () async {
            try {
              await FileDirectorSpendRepository(directory).transact(
                identity,
                (current) =>
                    current!.reserve('request-$i', DirectorSpendKind.text),
              );
              return true;
            } on FormatException {
              return false;
            }
          }(),
      ]);
      expect(results.where((v) => v).length, 3);
    },
  );

  test(
    'separate OS processes share the same atomic reservation lock',
    () async {
      final runs = await Future.wait([
        for (var i = 0; i < 3; i++)
          Process.run('dart', [
            '--packages=.dart_tool/package_config.json',
            'test/support/director_spend_worker.dart',
            directory.path,
            '$i',
          ]),
      ]);
      for (final r in runs) {
        expect(r.exitCode, 0, reason: '${r.stderr}');
      }
      final record = await FileDirectorSpendRepository(directory)
          .transact('a' * 64, (r) => r!);
      expect(record.used(DirectorSpendKind.text), 3);
    },
  );

  test(
    'cancellation never refunds a dispatched turn and blocks late new turns',
    () async {
      final (op, rpc, inner) = await setup();
      inner.waiting = Completer();
      final request = rpc.request('turn/start', turn);
      while (inner.turns == 0) {
        await Future<void>.delayed(Duration.zero);
      }
      op.cancel();
      await expectLater(rpc.request('turn/start', turn), throwsFormatException);
      inner.waiting!.complete();
      await request;
      expect(op.snapshot.record!.used(DirectorSpendKind.text), 1);
      expect(inner.turns, 1);
      await rpc.close();
      await op.close();
    },
  );

  test('wrong model/account, corrupt ledger and non-atomic missing state fail closed', () async {
    final (op, rpc, inner) = await setup();
    await expectLater(
      rpc.request('turn/start', {...turn, 'model': 'different'}),
      throwsFormatException,
    );
    inner.account['email'] = 'other@example.invalid';
    await rpc.request('account/read', {});
    await expectLater(rpc.request('turn/start', turn), throwsFormatException);
    expect(inner.turns, 0);
    final file = File('${directory.path}/${op.identity}.json');
    await file.writeAsString('{corrupt');
    await expectLater(
      FileDirectorSpendRepository(directory).transact(op.identity!, (r) => r!),
      throwsFormatException,
    );
    await rpc.close();
    await op.close();
  });

  test('unknown/native/illustration costs are distinguished and the first illustration stops before an image', () async {
    final (op, rpc, inner) = await setup(text: 20, images: 5);
    await rpc.request('turn/start', turn); // Paid storyboard, not a free read.
    await op.plan(['overview', 'manual', 'direct', 'graph'], 9);
    expect(op.snapshot.estimate!.textRemaining, 18);
    expect(op.snapshot.estimate!.illustrationTextRemaining, 30);
    await rpc.request('turn/start', turn); // First actual classification.
    await expectLater(op.classified('overview', false), throwsFormatException);
    await expectLater(rpc.request('turn/start', turn), throwsFormatException);
    final (resumed, resumedRpc, resumedInner) = await setup(text: 100);
    await expectLater(
      resumedRpc.request('turn/start', turn),
      throwsFormatException,
    );
    expect(resumedInner.turns, 0);
    await resumedRpc.close();
    await resumed.close();
    expect(op.snapshot.estimate!.textRemaining, 20);
    expect(inner.turns, 2);
    expect(op.snapshot.record!.used(DirectorSpendKind.image), 0);
    var estimate = DirectorSpendEstimate(
      boards: {
        for (final id in ['a', 'b', 'c', 'd']) id: DirectorEstimatedBoard(),
      },
      visits: 9,
      planningPending: true,
    );
    expect(estimate.textRemaining, 19);
    for (final id in estimate.boards.keys) {
      estimate = estimate.board(id, estimate.boards[id]!.classified(false));
    }
    // Classifications already happened; add their four paid requests back.
    expect(estimate.textRemaining + 4, 31);
    expect(estimate.imagesRemaining, 4);
    await rpc.close();
    await op.close();
  });
  test('account/model/input changes never silently reset; explicit new operations preserve the old journal', () async {
    final (op, rpc, inner) = await setup();
    await rpc.request('turn/start', turn);
    final oldOperationId = op.snapshot.record!.operationId;
    await expectLater(
      op.prepare(input: {'project': 'different'}, model: 'model'),
      throwsFormatException,
    );
    await expectLater(
      op.prepare(
        input: {'project': 'unchanged', 'style': 'same'},
        model: 'other-model',
      ),
      throwsFormatException,
    );
    inner.account['email'] = 'other@example.invalid';
    await rpc.request('account/read', {});
    await expectLater(
      op.prepare(
        input: {'project': 'unchanged', 'style': 'same'},
        model: 'model',
      ),
      throwsFormatException,
    );
    expect(op.snapshot.record!.used(DirectorSpendKind.text), 1);
    op.startNewOperation();
    await op.prepare(input: {'project': 'different'}, model: 'model');
    expect(op.snapshot.record!.used(DirectorSpendKind.text), 0);
    expect(op.snapshot.record!.operationId, isNot(oldOperationId));
    final archived = File(
      '${directory.path}/${op.identity}.history/$oldOperationId.json',
    );
    expect(await archived.exists(), true);
    expect(await archived.readAsString(), contains('accepted'));
    await rpc.close();
    await op.close();
  });

  test('account identity requires a nonempty stable identifier and metadata contains no email', () {
    for (final value in [
      {},
      {'type': 'chatgpt'},
      {'type': 'chatgpt', 'email': '', 'id': ' '},
    ]) {
      expect(
        () => directorSpendAccount(Map<String, dynamic>.from(value)),
        throwsFormatException,
      );
    }
    final identity = directorSpendAccount({
      'type': 'chatgpt',
      'email': 'user@example.invalid',
    });
    expect(directorSpendDigest(identity), true);
    expect(identity, isNot(contains('example.invalid')));
  });
  for (final limit in [10, 40]) {
    test(
      'reopen then explicit new operation retains the displayed $limit limit',
      () async {
        final (first, rpc, _) = await setup(text: limit);
        await rpc.request('turn/start', turn);
        await rpc.close();
        await first.close();
        final fresh = DirectorSpendOperation(
          FileDirectorSpendRepository(directory),
          scopeId: 'project',
        );
        await fresh.load();
        expect(fresh.requestedLimits.text, limit);
        fresh.observeAccount({
          'type': 'chatgpt',
          'email': 'test@example.invalid',
        });
        fresh.startNewOperation();
        await fresh.prepare(input: {'project': 'new input'}, model: 'model');
        expect(fresh.snapshot.record!.limits.text, limit);
        expect(fresh.snapshot.record!.used(DirectorSpendKind.text), 0);
        await fresh.close();
      },
    );
  }
}
