import '../../../core/document/domain/connection_clearance.dart'
    show connectionRoutingFailureMessage;
import 'director_preparation.dart' show directorPreparationChanged;
import 'director_protocol.dart';
import 'director_review_budget.dart';
import 'director_spend.dart' show directorSpendMessages;

enum DirectorIntent { discuss, produce }

/// One policy per user request. Explicit follow-ups get a fresh review budget
/// and may reconsider camera motion after an automatic timeline rebuild.
class DirectorTurnPolicy {
  DirectorTurnPolicy(this.intent);

  final DirectorIntent intent;
  final _review = DirectorReviewBudget();
  bool _automaticAttentionComplete = false;

  Map<String, int> get reviewContext => _review.context;

  /// Returns a refusal for the tool transcript, or null to execute. Review
  /// exhaustion throws before recording a tool request as in the host protocol.
  String? authorize(DirectorCommand command) {
    if (intent == DirectorIntent.discuss &&
        command.action != 'inspect_frame' &&
        command.action != 'inspect_scene_timing' &&
        command.action != 'finish') {
      return 'discussion_mode_is_read_only_select_create_and_edit_to_produce';
    }

    _review.accept(command);
    if (_automaticAttentionComplete &&
        (command.action == 'focus_scene' ||
            (command.action == 'edit_scene' &&
                command.arguments['camera'] != null))) {
      return 'Automatic attention review is complete. Send a specific follow-up to reconsider camera motion.';
    }
    return null;
  }

  /// Automatic production is atomic. Stop on failure before another inference
  /// obscures the cause or starts a second production request.
  String? recordResult(DirectorCommand command, Map<String, dynamic> data) {
    if (command.action != 'direct_video') return null;
    if (data['ok'] == true) {
      if (data['timelineRebuilt'] == true) _automaticAttentionComplete = true;
      return null;
    }

    final reason = data['reason'];
    if (reason == connectionRoutingFailureMessage) {
      return directorConnectionRoutingRejected;
    }
    const knownFailures = {
      ...directorSpendMessages,
      directorPreparationChanged,
      directorSeparationRejected,
      directorArtworkReviewUnavailable,
    };
    if (reason is String && knownFailures.contains(reason)) return reason;
    return directorAutomaticFailedMessage;
  }
}
