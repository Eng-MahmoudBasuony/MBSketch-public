import '../../../../core/generation/contracts/studio_generation_stopped.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/document/domain/project.dart' show newId;
import '../../domain/director_spend.dart';
import '../../domain/director_spend_estimate.dart';

class DirectorSpendSnapshot {
  const DirectorSpendSnapshot({
    this.record,
    this.estimate,
    this.newOperationRequested = false,
  });
  final DirectorSpendRecord? record;
  final DirectorSpendEstimate? estimate;
  final bool newOperationRequested;
}

class DirectorSpendPermit {
  const DirectorSpendPermit(this.identity, this.id, this.epoch);
  final String identity, id;
  final int epoch;
}

/// Composition owns this operation and its event stream. RPC clients borrow it;
/// the director Cubit owns the user-visible immutable state. Document history,
/// AI responses, account credentials and media are never owned by the ledger.
class DirectorSpendOperation {
  DirectorSpendOperation(
    this.repository, {
    required this.scopeId,
    DirectorSpendLimits? limits,
  }) : requestedLimits = limits ?? DirectorSpendLimits();
  final DirectorSpendRepository repository;
  final String scopeId;
  String get _scopeKey => directorSpendFingerprint({'projectId': scopeId});
  bool _replaceNext = false, _budgetBlocked = false;
  Future<void> load() async {
    _record = await repository.read(_scopeKey);
    if (_record != null) requestedLimits = _record!.limits;
    _publish();
  }

  void startNewOperation() {
    cancel();
    _replaceNext = true;
    _publish();
  }

  DirectorSpendLimits requestedLimits;
  final _changes = StreamController<DirectorSpendSnapshot>.broadcast();
  Stream<DirectorSpendSnapshot> get changes => _changes.stream;
  DirectorSpendRecord? _record;
  DirectorSpendEstimate? _estimate;
  String? _account;
  int _epoch = 0;
  bool _active = false, _closed = false;
  DirectorSpendSnapshot get snapshot => DirectorSpendSnapshot(
    record: _record,
    estimate: _estimate,
    newOperationRequested: _replaceNext,
  );
  String? get identity => _record?.identity;
  String? get preparationBinding => _record == null
      ? null
      : directorSpendFingerprint({
          'operation': _record!.operationId,
          'account': _record!.account,
          'model': _record!.model,
          'input': _record!.inputFingerprint,
        });
  void _publish() {
    if (!_closed) _changes.add(snapshot);
  }

  void observeAccount(Map<String, dynamic>? account) {
    String? fingerprint;
    try {
      if (account != null) fingerprint = directorSpendAccount(account);
    } on FormatException {
      fingerprint = null;
    }
    _account = fingerprint;
    if (_record != null && _record!.account != fingerprint) cancel();
  }

  Future<void> prepare({
    required Map<String, Object?> input,
    required String model,
  }) async {
    if (_closed || _account == null) {
      throw const StudioGenerationStopped(directorSpendUnavailable);
    }
    final token = ++_epoch, account = _account!;
    _active = false;
    final inputFingerprint = await compute(directorSpendFingerprint, {
      ...input,
      'account': account,
      'model': model,
    });
    if (_closed || token != _epoch || account != _account) {
      throw const StudioGenerationStopped(directorSpendIdentityChanged);
    }
    final identity = _scopeKey;
    final value = await repository.transact(identity, (current) {
      if (_closed || token != _epoch || account != _account) {
        throw const StudioGenerationStopped(directorSpendIdentityChanged);
      }
      if (current != null && !_replaceNext) {
        if (current.account != account ||
            current.model != model ||
            current.inputFingerprint != inputFingerprint) {
          throw const StudioGenerationStopped(directorSpendIdentityChanged);
        }
        return current;
      }
      return DirectorSpendRecord(
        identity: identity,
        account: account,
        model: model,
        limits: requestedLimits,
        inputFingerprint: inputFingerprint,
        operationId: newId(),
      );
    });
    if (_closed || token != _epoch || account != _account) {
      throw const StudioGenerationStopped(directorSpendIdentityChanged);
    }
    _record = value;
    requestedLimits = value.limits;
    _replaceNext = false;
    _estimate = null;
    _active = true;
    _budgetBlocked = value.completionBlocked;
    _publish();
  }

  Future<void> authorizeLimits(DirectorSpendLimits limits) async {
    // Called only by explicit idle UI intent, never by retries or prepare.
    if (_closed) return;
    final before = _record;
    if (before != null) {
      _record = await repository.transact(before.identity, (current) {
        if (current == null) {
          throw const StudioGenerationStopped(directorSpendUnavailable);
        }
        final revised = current.constrained(limits: limits);
        return revised.completionBlocked
            ? revised
            : revised.constrained(text: 0, images: 0);
      });
    }
    requestedLimits = limits;
    _budgetBlocked = _record?.completionBlocked ?? false;
    _publish();
  }

  Future<DirectorSpendPermit> reserve(
    DirectorSpendKind kind, {
    required String model,
    required String account,
  }) async {
    final before = _record, token = _epoch;
    if (_budgetBlocked) {
      throw const StudioGenerationStopped(directorSpendTooSmall);
    }
    if (!_active || _closed || before == null) {
      throw const StudioGenerationStopped(directorSpendUnavailable);
    }
    if (before.model != model ||
        before.account != account ||
        _account != account) {
      throw const StudioGenerationStopped(directorSpendIdentityChanged);
    }
    final id = newId();
    final value = await repository.transact(before.identity, (current) {
      if (!_active || _closed || token != _epoch) {
        throw const StudioGenerationStopped(directorSpendStopped);
      }
      if (current == null ||
          current.account != account ||
          current.model != model ||
          current.operationId != before.operationId) {
        throw const StudioGenerationStopped(directorSpendIdentityChanged);
      }
      return current.reserve(id, kind);
    });
    // A cancellation racing persistence consumes the reservation conservatively.
    // It must still be checked again immediately before the real dispatch.
    _record = value;
    _publish();
    return DirectorSpendPermit(value.identity, id, token);
  }

  void checkPermit(DirectorSpendPermit permit) {
    if (!_active ||
        _closed ||
        permit.epoch != _epoch ||
        permit.identity != _record?.identity) {
      throw const StudioGenerationStopped(directorSpendStopped);
    }
  }

  Future<void> settle(
    DirectorSpendPermit permit,
    DirectorSpendOutcome outcome,
  ) async {
    final value = await repository.transact(permit.identity, (current) {
      if (current == null) {
        throw const StudioGenerationStopped(directorSpendUnavailable);
      }
      return current.settle(permit.id, outcome);
    });
    if (_record?.identity == permit.identity) {
      _record = value;
      _publish();
    }
  }

  Future<void> plan(
    Iterable<String> boards,
    int visits, {
    Map<String, DirectorEstimatedBoard> prepared = const {},
  }) async {
    _estimate = DirectorSpendEstimate(
      boards: {
        for (final id in boards) id: prepared[id] ?? DirectorEstimatedBoard(),
      },
      visits: visits,
    );
    await verifyRemaining();
  }

  Future<void> classified(String id, bool native) =>
      _updateBoard(id, (b) => b.classified(native));
  Future<void> imageReady(String id) => _updateBoard(id, (b) => b.withImage());
  Future<void> completed(String id, DirectorEstimatedStep step) =>
      _updateBoard(id, (b) => b.finish(step));
  // A rejected board needs fresh composition and downstream review. Do not
  // carry completed steps from its old artwork into a replacement estimate.
  Future<void> replacingBoard(String id) =>
      _updateBoard(id, (_) => DirectorEstimatedBoard());
  Future<void> replacingRegions(String id) =>
      _updateBoard(id, (board) => board.withoutRegions());
  Future<void> synchronizedVisit() async {
    _estimate = _estimate?.synchronizedVisit();
    await verifyRemaining();
  }

  Future<void> _updateBoard(
    String id,
    DirectorEstimatedBoard Function(DirectorEstimatedBoard) change,
  ) async {
    final before = _estimate;
    if (before == null) return;
    final board = before.boards[id];
    if (board == null) {
      throw const StudioGenerationStopped(directorSpendUnavailable);
    }
    _estimate = before.board(id, change(board));
    await verifyRemaining();
  }

  Future<void> verifyRemaining() async {
    _publish();
    final record = _record, estimate = _estimate;
    if (record == null || !_active) {
      throw const StudioGenerationStopped(directorSpendUnavailable);
    }
    if (estimate != null &&
        (record.remaining(DirectorSpendKind.text) < estimate.textRemaining ||
            record.remaining(DirectorSpendKind.image) <
                estimate.imagesRemaining)) {
      _budgetBlocked = true;
      _record = await repository.transact(record.identity, (current) {
        if (current == null || current.operationId != record.operationId) {
          throw const StudioGenerationStopped(directorSpendUnavailable);
        }
        return current.constrained(
          text: estimate.textRemaining,
          images: estimate.imagesRemaining,
        );
      });
      _publish();
      throw const StudioGenerationStopped(directorSpendTooSmall);
    }
  }

  void cancel() {
    _active = false;
    _epoch++;
  }

  Future<void> close() async {
    cancel();
    _closed = true;
    await _changes.close();
  }
}
