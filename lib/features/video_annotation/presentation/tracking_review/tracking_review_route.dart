part of 'video_tracking_review_dialog.dart';

/// Ownership of review transfers for this dialog. The workspace, player and
/// artwork remain borrowed. Dismissal cancels analysis and waits for preparation.
Future<bool> showVideoTrackingReviewDialog(
  BuildContext context, {
  required VideoWorkspaceSession session,
  required VideoTrackingReview review,
}) async {
  final preview = VideoTrackingPreview(
    review: review,
    artwork: session.artwork,
  );
  try {
    final applied = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _ReviewDialog(session: session, review: review, preview: preview),
    );
    if (applied == true) session.editing.selectTarget(review.target.id);
    return applied == true;
  } finally {
    try {
      await review.close();
    } finally {
      await preview.close();
    }
  }
}
