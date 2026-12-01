import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../../../export_session/presentation/export/export_dialog.dart'
    show ExportProgressContent;
import '../../application/video_export_cubit.dart';
import '../../domain/video_annotation_document.dart';

Future<void> showVideoExportDialog(
  BuildContext context, {
  required VideoExportCubit owner,
  required VideoAnnotationDocument snapshot,
}) async {
  final work = owner.start(snapshot, '${snapshot.title}.mp4');
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => VideoExportDialog(owner: owner),
  );
  await work;
}

/// Borrows one export owner; state preparation, files and cancellation stay in
/// application/native owners. The existing progress presentation is shared.
class VideoExportDialog extends StatelessWidget {
  const VideoExportDialog({super.key, required this.owner});
  final VideoExportCubit owner;

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<VideoExportCubit, VideoExportState>(
    bloc: owner,
    builder: (context, state) => PopScope<void>(
      canPop: !state.busy,
      child: AlertDialog(
        title: Text(context.l10n.exportMp4),
        content: switch (state.phase) {
          VideoExportPhase.rendering ||
          VideoExportPhase.saving => ExportProgressContent(
            progress: state.phase == VideoExportPhase.saving
                ? 1
                : state.total == 0
                ? 0
                : state.completed / state.total,
          ),
          VideoExportPhase.cancelling => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const LinearProgressIndicator(),
              const SizedBox(height: 12),
              Text(context.l10n.cancellingExport),
            ],
          ),
          _ => SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(switch (state.phase) {
                  VideoExportPhase.succeeded => context.l10n.videoSaved,
                  VideoExportPhase.cancelled => context.l10n.exportCancelled,
                  _ =>
                    (state.path == null
                        ? context.l10n.videoExportCouldNotCompleted
                        : context
                              .l10n
                              .videoSavedButTemporaryResourcesCouldNotReleased),
                }),
                if (state.path != null) ...[
                  const SizedBox(height: 12),
                  SelectableText(state.path!, textDirection: TextDirection.ltr),
                ],
              ],
            ),
          ),
        },
        actions: [
          TextButton(
            onPressed: state.phase == VideoExportPhase.cancelling
                ? null
                : state.busy
                ? owner.cancel
                : () => Navigator.of(context).pop(),
            child: Text(
              (state.busy ? context.l10n.cancel : context.l10n.close),
            ),
          ),
        ],
      ),
    ),
  );
}
