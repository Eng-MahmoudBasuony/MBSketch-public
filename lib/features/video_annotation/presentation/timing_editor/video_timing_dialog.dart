import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../../domain/sessions/video_document_cubit.dart';
import 'video_timing_draft_cubit.dart';
import '../widgets/video_seconds_field.dart';
import '../../domain/video_annotation_document.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import '../widgets/video_properties_dialog.dart';

/// The dialog owns only its draft and numeric editing buffers. The document
/// controller is borrowed; cancelling never changes playback or Undo history.
Future<void> showVideoTimingDialog(
  BuildContext context, {
  required VideoDocumentCubit owner,
  required VideoAnnotation annotation,
}) async {
  if (annotation.graphic.locked) return;
  await showDialog<void>(
    context: context,
    builder: (_) => _VideoTimingDialog(owner: owner, annotation: annotation),
  );
}

enum _TimingInput { start, draw, hold, exit }

class _VideoTimingDialog extends StatefulWidget {
  const _VideoTimingDialog({required this.owner, required this.annotation});
  final VideoDocumentCubit owner;
  final VideoAnnotation annotation;
  @override
  State<_VideoTimingDialog> createState() => _VideoTimingDialogState();
}

class _VideoTimingDialogState extends State<_VideoTimingDialog> {
  late final draft = VideoTimingDraftCubit(
    owner: widget.owner,
    annotation: widget.annotation,
  );
  final invalid = <_TimingInput>{};
  bool stale = false;

  @override
  void dispose() {
    draft.close();
    super.dispose();
  }

  void edit(VoidCallback intent) {
    try {
      intent();
    } on StateError {
      setState(() => stale = true);
    }
  }

  void _validity(_TimingInput field, bool valid) => setState(() {
    if (valid) {
      invalid.remove(field);
    } else {
      invalid.add(field);
    }
  });
  void apply() {
    if (invalid.isNotEmpty || stale) return;
    try {
      draft.apply();
      Navigator.of(context).pop();
    } on StateError {
      setState(() => stale = true);
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<VideoTimingDraftCubit, VideoTimingDraftState>(
    bloc: draft,
    builder: (context, state) {
      final timing = state.timing;
      return VideoPropertiesDialog(
        title: context.l10n.annotationTiming,
        stale: stale,
        onApply: invalid.isEmpty ? apply : null,
        footer: AppText(
          context.l10n.timingChangesAppliedTogetherCancelKeepsDocumentUnchanged,
        ),
        children: [
          AppText(widget.annotation.graphic.name),
          VideoSecondsField(
            label: context.l10n.startS,
            onValidityChanged: (valid) => _validity(_TimingInput.start, valid),
            value: timing.start,
            changed: (value) => edit(() => draft.edit(start: value)),
          ),
          VideoSecondsField(
            label: context.l10n.drawingDurationS,
            onValidityChanged: (valid) => _validity(_TimingInput.draw, valid),
            value: timing.drawDuration,
            positive: true,
            changed: (value) => edit(() => draft.edit(drawDuration: value)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: AppText(context.l10n.disappearAfterDrawing),
            value: timing.hold != null,
            onChanged: (enabled) {
              // Newly shown optional fields start at zero, with no hidden
              // exit duration retained when the user chooses Keep visible.
              invalid.remove(_TimingInput.hold);
              invalid.remove(_TimingInput.exit);
              edit(() => draft.edit(disappear: enabled));
            },
          ),
          if (timing.hold != null) ...[
            VideoSecondsField(
              label: context.l10n.keepVisibleAfterDrawingS,
              onValidityChanged: (valid) => _validity(_TimingInput.hold, valid),
              value: timing.hold!,
              changed: (value) => edit(() => draft.edit(hold: value)),
            ),
            VideoSecondsField(
              label: context.l10n.exitDurationS,
              onValidityChanged: (valid) => _validity(_TimingInput.exit, valid),
              value: timing.exitDuration,
              changed: (value) => edit(() => draft.edit(exitDuration: value)),
            ),
          ],
          if (state.conflicts.isNotEmpty)
            AppText(
              context.l10n.reviewAnnotationTimingConflictsBeforeExporting,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      );
    },
  );
}
