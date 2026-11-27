import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/script_studio/infrastructure/codex_rpc_client.dart';

import 'support/review_budget_rpc.dart';

class _Rpc implements CodexRpc {
  int turns = 0;
  bool fail = false;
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
    if (method == 'turn/start') turns++;
    if (fail) throw StateError('provider failure');
    return {};
  }
}

void main() {
  test('all retries share the actual turn budget; counters survive failure and blocked dispatch', () async {
    final root = await Directory.systemTemp.createTemp('review-budget-test-');
    addTearDown(() => root.delete(recursive: true));
    final inner = _Rpc();
    final file = File('${root.path}/budget.json');
    final rpc = ReviewBudgetRpc(inner, limit: 2, audit: file);
    await rpc.request('account/read', {});
    await rpc.request('turn/start', {});
    inner.fail = true;
    await expectLater(rpc.request('turn/start', {}), throwsStateError);
    await expectLater(rpc.request('turn/start', {}), throwsStateError);
    expect(inner.turns, 2);
    final saved = jsonDecode(await file.readAsString()) as Map;
    expect(saved['attemptedTurns'], 3);
    expect(saved['reservedTurns'], 2);
    expect(saved['failedTurns'], 1);
    expect(saved['blockedTurns'], 1);
    expect(saved['completedTurns'], 1);
  });
  test('concurrent requests cannot reserve beyond the limit', () async {
    final root = await Directory.systemTemp.createTemp('review-budget-test-');
    addTearDown(() => root.delete(recursive: true));
    final inner = _Rpc();
    final rpc = ReviewBudgetRpc(
      inner,
      limit: 1,
      audit: File('${root.path}/budget.json'),
    );
    final first = rpc.request('turn/start', {});
    final blocked = expectLater(
      rpc.request('turn/start', {}),
      throwsStateError,
    );
    await first;
    await blocked;
    expect(inner.turns, 1);
  });
}
