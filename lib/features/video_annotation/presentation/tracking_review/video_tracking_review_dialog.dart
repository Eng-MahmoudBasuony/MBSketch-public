import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../widgets/video_seconds_field.dart';
import '../../domain/tracking/tracking_session_cubit.dart';
import 'video_tracking_preview.dart';
import '../../domain/tracking/video_tracking_review.dart';
import '../workspace/video_workspace_session.dart';
import '../../domain/sessions/video_playback_cubit.dart';
import '../../domain/tracking_path.dart';
import '../../domain/tracking_region.dart';
import '../widgets/video_ink_viewport.dart';
import '../widgets/video_transport.dart';
import '../widgets/video_tracking_outline.dart';
import 'widgets/video_tracking_correction_surface.dart';
import '../widgets/video_dialog_viewport.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/typography/app_text.dart';

part 'widgets/tracking_viewport.dart';
part 'tracking_review_operations.dart';

part 'tracking_review_route.dart';
part 'widgets/tracking_status.dart';

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({
    required this.session,
    required this.review,
    required this.preview,
  });
  final VideoWorkspaceSession session;
  final VideoTrackingReview review;
  final VideoTrackingPreview preview;
  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog>
    with _TrackingReviewOperations {
  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<TrackingSessionCubit, TrackingSessionState>(
    bloc: widget.review.analysis,
    builder: (context, state) {
      final path = state.path;
      return AppDialog.alert(
        title: AppText(context.l10n.reviewTracking),
        content: SizedBox(
          width: 800,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _TrackingViewport(
                  session: widget.session,
                  review: widget.review,
                  preview: widget.preview,
                  path: path,
                  correctionFrame: correctionFrame,
                  correctionScope: correctionScope,
                  enabled: !busy && !stale,
                  correctRegion: correctRegion,
                ),
                VideoTransport(playback: widget.session.media.playback),
                BlocSelector<VideoPlaybackCubit, VideoPlaybackState, bool>(
                  bloc: widget.session.media.playback,
                  selector: (media) => media.phase == VideoPlaybackPhase.paused,
                  builder: (_, paused) => AppButton.secondaryIcon(
                    onPressed: paused && path != null && !busy && !stale
                        ? beginCorrection
                        : null,
                    icon: const Icon(Icons.edit_location_alt_outlined),
                    label: AppText(context.l10n.correctTargetOnFrame),
                  ),
                ),
                if (correctionFrame != null)
                  AppText(
                    context
                        .l10n
                        .drawBoxAroundSameTargetOnPausedFrameOnlyFrameCorrectedReanalyse,
                  ),
                Row(
                  children: [
                    Expanded(
                      child: VideoSecondsField(
                        label: 'Start (s)',
                        value: start,
                        enabled: !busy && !stale,
                        onValidityChanged: (valid) => validate('start', valid),
                        changed: setStart,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: VideoSecondsField(
                        label: 'End (s)',
                        value: end,
                        enabled: !busy && !stale,
                        onValidityChanged: (valid) => validate('end', valid),
                        changed: (duration) => setState(() => end = duration),
                      ),
                    ),
                  ],
                ),
                _TrackingStatus(
                  path: path,
                  busy: busy,
                  failed: failed,
                  stale: stale,
                ),
              ],
            ),
          ),
        ),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.of(context).pop(false),
            child: AppText(context.l10n.cancel),
          ),
          if (busy)
            AppButton.text(
              onPressed: widget.review.cancelAnalysis,
              child: AppText(context.l10n.cancelAnalysis),
            ),
          if (!busy)
            AppButton.secondary(
              onPressed: invalid.isEmpty && !stale ? analyze : null,
              child: AppText(context.l10n.analyseInterval),
            ),
          AppButton.primary(
            onPressed: canApply(path) ? apply : null,
            child: AppText(context.l10n.apply),
          ),
        ],
      );
    },
  );
}
