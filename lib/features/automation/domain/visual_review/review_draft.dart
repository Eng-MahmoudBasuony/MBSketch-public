part of 'review_session.dart';

final class _Draft {
  _Draft(this.result);
  final RepairResult result;
  final id = newGrantSecret();
  final age = Stopwatch()..start();
  final served = <int>{};
  final pairs = <int, (String, String)>{};
  Map<String, Object> summary() => {
    'fixId': id,
    'changes': result.changes,
    'candidate': result.after,
    if (pairs[0] case final pair?) ...{'before': pair.$1, 'after': pair.$2},
  };
}

extension ReviewDraft on ReviewSession {
  void _expire() {
    final draft = _draft;
    if (draft == null || draft.age.elapsed < EditorEdits.lifetime) return;
    _draft = null;
    status = 'reviewed';
  }

  Future<void> prepare(bool Function() valid) async {
    _expire();
    if (status != 'reviewed') throw const EditFailure('SUBMIT_REVIEW_FIRST');
    if (round >= 2) throw const EditFailure('REPAIR_LIMIT');
    final result = await prepareRepair(plan, grant.edits.editor.artworks, [
      ...visual,
      ...(technical['issues'] as List).cast<Map<String, dynamic>>(),
    ], valid);
    if (!valid()) throw const EditFailure('STALE_CONTEXT');
    if (identical(result.plan, plan) || result.changes.isEmpty) {
      status = 'unchanged';
      return;
    }
    final draft = _Draft(result);
    final candidate = ReviewImages(renderer, result.plan);
    for (final (i, change) in result.changes.indexed) {
      final frame = ((change['seconds'] as num) * frames.fps).round().clamp(
        0,
        plan.exportClock.frameCount - 1,
      );
      final before = await images.png(frame, valid, edge: 512);
      final after = await candidate.png(frame, valid, edge: 512);
      draft.pairs[i] = (before, after);
    }
    if (!valid()) throw const EditFailure('STALE_CONTEXT');
    _draft = draft;
    status = 'prepared';
  }

  _Draft _require(String key) {
    _expire();
    final draft = _draft;
    if (draft == null || draft.id != key) {
      throw const EditFailure('STALE_FIX');
    }
    return draft;
  }

  List<String> compare(String key, int index) {
    final pair = _require(key).pairs[index];
    if (pair == null) throw const EditFailure('INVALID_CHANGE');
    _draft!.served.add(index);
    return [pair.$1, pair.$2];
  }

  Map<String, dynamic> decide(String key, bool accept) {
    final draft = _require(key);
    if (!accept) {
      _draft = null;
      status = 'rejected';
      return {'status': status, 'proposalId': id};
    }
    if (draft.served.length != draft.pairs.length) {
      throw const EditFailure('COMPARE_ALL_CHANGES');
    }
    final nextId = newGrantSecret();
    grant.edits.commitRepair(id, nextId, draft.result.plan, draft.result.after);
    _draft = null;
    return {'status': 'applied', 'proposalId': nextId, 'reviewRequired': true};
  }
}
