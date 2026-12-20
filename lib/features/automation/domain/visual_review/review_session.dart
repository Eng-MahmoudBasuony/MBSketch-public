import '../../../../core/rendering/renderer.dart';
import '../../../../core/rendering/timeline.dart';
import '../auto_fix/repair_engine.dart';
import '../editor_edits.dart';
import '../editor_grant.dart';
import 'frame_selection.dart';
import 'visual_findings.dart';
import 'review_images.dart';

part 'review_draft.dart';

/// Scoped to a document grant, including across desktop reconnects.
final class ReviewSession {
  ReviewSession._(this.grant, this.id, this.plan, this.technical, this.round)
    : revision = grant.edits.editor.state.revision;
  final int revision;
  static final _sessions = Expando<ReviewSession>();
  final EditorGrant grant;
  final String id;
  final ProjectPlan plan;
  final Map<String, dynamic> technical;
  final int round;
  late final frames = ReviewFrames(plan, technical['issues']);
  late final renderer = DoodleRenderer(grant.edits.editor.artworks);
  late final images = ReviewImages(renderer, plan);
  final seen = <int>{};
  Set<int> reviewed = {};
  List<Map<String, dynamic>> visual = [];
  Map<String, Object>? verification;
  String status = 'pending';
  _Draft? _draft;
  bool _busy = false;

  static ReviewSession open(EditorGrant grant, String id) {
    if (!grant.active || !grant.visual || grant.access != EditAccess.full) {
      throw const EditFailure('FULL_ACCESS_REQUIRED');
    }
    final info = grant.edits.status(id);
    final state = grant.edits.editor.state;
    if (info['status'] != 'applied' ||
        info['operation'] != 'create_video' ||
        info['revision'] != state.revision) {
      throw const EditFailure('STALE_CONTEXT');
    }
    final plan = state.plan;
    if (state.busy || plan == null || !identical(state.project, plan.project)) {
      throw ReadFailure.busy;
    }
    final prior = _sessions[grant];
    if (prior != null &&
        prior.id == id &&
        identical(prior.plan.project, plan.project)) {
      return prior;
    }
    return _sessions[grant] = ReviewSession._(
      grant,
      id,
      plan,
      info['qualityReview'],
      info['repairRound'] ?? 0,
    );
  }

  bool get current =>
      grant.active &&
      identical(_sessions[grant], this) &&
      identical(grant.edits.editor.state.project, plan.project) &&
      grant.edits.editor.state.revision == revision &&
      grant.edits.proposalId == id;

  Future<T> run<T>(Future<T> Function() task) async {
    if (_busy) throw const EditFailure('REVIEW_BUSY');
    _busy = true;
    try {
      return await task();
    } finally {
      _busy = false;
    }
  }

  Future<({Map<String, dynamic> info, List<String> png})> page(
    bool all,
    int cursor,
    bool Function() valid,
  ) async {
    final keys = frames.sorted(all);
    if (cursor < 0 || cursor >= keys.length) {
      throw const EditFailure('INVALID_CURSOR');
    }
    final batch = keys.skip(cursor).take(4).toList();
    final png = <String>[];
    for (final frame in batch) {
      png.add(await images.png(frame, valid));
    }
    seen.addAll(batch);
    return (
      info: {
        'proposalId': id,
        'frames': batch.map(frames.describe).toList(),
        'total': keys.length,
        if (cursor + batch.length < keys.length)
          'nextCursor': cursor + batch.length,
      },
      png: png,
    );
  }

  void submit(Object? numbers, Object? issues) {
    final checked = validateFindings(frames, seen, numbers, issues);
    final batch = (numbers as List).cast<int>().toSet();
    // A retry supersedes only the evidence in this batch.
    final merged = [
      ...visual.where((finding) => !batch.contains(finding['frame'])),
      ...checked,
    ];
    if (merged.length > 48) throw const EditFailure('TOO_MANY_FINDINGS');
    reviewed.addAll(batch);
    visual = merged;
    status = 'reviewed';
    _draft = null;
  }

  Map<String, dynamic> report({bool showPair = false}) {
    _expire();
    if (showPair) _draft?.served.add(0);
    return {
      'proposalId': id,
      'technical': technical,
      'visual': visual,
      'reviewedFrames': reviewed.length,
      'status': status,
      'round': round,
      'overviewRemaining': frames.overview.difference(reviewed).length,
      'verification': ?verification,
      ...?_draft?.summary(),
    };
  }
}
