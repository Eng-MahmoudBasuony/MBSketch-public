import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:mbsketch/features/script_studio/infrastructure/codex_rpc_client.dart';

/// QA-only guard at the real RPC boundary, including retries and vision turns.
/// A reserved slot is persisted before dispatch; failures still consume it.
class ReviewBudgetRpc implements CodexRpc {
  ReviewBudgetRpc(this.inner, {required this.limit, required this.audit});
  final CodexRpc inner;
  final int limit;
  final File audit;
  final counts = <String, int>{};
  int attemptedTurns = 0, reservedTurns = 0, blockedTurns = 0;
  int completedTurns = 0, failedTurns = 0;
  Future<void> _writes = Future.value();
  Map<String, dynamic> get snapshot => {
    'limit': limit,
    'attemptedTurns': attemptedTurns,
    'reservedTurns': reservedTurns,
    'blockedTurns': blockedTurns,
    'completedTurns': completedTurns,
    'failedTurns': failedTurns,
    'dispatchedMethods': Map<String, int>.of(counts),
  };
  Future<void> _save() {
    final next = _writes.then((_) async {
      await audit.parent.create(recursive: true);
      await audit.writeAsString(jsonEncode(snapshot), flush: true);
    });
    _writes = next.catchError((Object _) {});
    return next;
  }

  @override
  Stream<Map<String, dynamic>> get events => inner.events;
  @override
  Future<void> connect() async {
    await _save();
    await inner.connect();
  }

  @override
  Future<void> close() async {
    await _save();
    await inner.close();
  }

  @override
  Future<Map<String, dynamic>> request(
    String method,
    Map<String, dynamic> params,
  ) async {
    final turn = method == 'turn/start';
    if (turn) {
      attemptedTurns++;
      if (reservedTurns >= limit) {
        blockedTurns++;
        await _save();
        throw StateError('The bounded review RPC budget is exhausted.');
      }
      reservedTurns++;
      await _save();
    }
    counts.update(method, (n) => n + 1, ifAbsent: () => 1);
    try {
      final result = await inner.request(method, params);
      if (turn) completedTurns++;
      return result;
    } catch (_) {
      if (turn) failedTurns++;
      rethrow;
    } finally {
      await _save();
    }
  }
}
