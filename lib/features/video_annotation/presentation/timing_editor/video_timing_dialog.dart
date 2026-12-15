import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import '../../domain/sessions/video_document_cubit.dart';
import 'video_timing_draft_cubit.dart';
import '../../domain/annotation_timing.dart';
import '../../domain/video_annotation_document.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';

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
  final invalid = <String>{};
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

  Widget secondsField({
    required String label,
    required Duration value,
    required ValueChanged<Duration> changed,
    bool positive = false,
  }) => NumericField(
    label: label,
    value: value.inMicroseconds / Duration.microsecondsPerSecond,
    validator: (text) =>
        AnnotationTiming.durationFromSeconds(
              double.tryParse(text ?? ''),
              positive: positive,
            ) !=
            null
        ? null
        : (positive
              ? context.l10n.enterPositiveDrawingDuration
              : context.l10n.enterNonNegativeDuration),
    onValidityChanged: (valid) => setState(() {
      if (valid) {
        invalid.remove(label);
      } else {
        invalid.add(label);
      }
    }),
    onChanged: (seconds) {
      final duration = AnnotationTiming.durationFromSeconds(
        seconds,
        positive: positive,
      );
      if (duration != null) changed(duration);
    },
  );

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
      return AppDialog.alert(
        title: AppText(context.l10n.annotationTiming),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppText(widget.annotation.graphic.name),
                secondsField(
                  label: context.l10n.startS,
                  value: timing.start,
                  changed: (value) => edit(() => draft.edit(start: value)),
                ),
                secondsField(
                  label: context.l10n.drawingDurationS,
                  value: timing.drawDuration,
                  positive: true,
                  changed: (value) =>
                      edit(() => draft.edit(drawDuration: value)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: AppText(context.l10n.disappearAfterDrawing),
                  value: timing.hold != null,
                  onChanged: (enabled) {
                    // Newly shown optional fields start at zero, with no hidden
                    // exit duration retained when the user chooses Keep visible.
                    invalid.remove('Keep visible after drawing (s)');
                    invalid.remove('Exit duration (s)');
                    edit(() => draft.edit(disappear: enabled));
                  },
                ),
                if (timing.hold != null) ...[
                  secondsField(
                    label: context.l10n.keepVisibleAfterDrawingS,
                    value: timing.hold!,
                    changed: (value) => edit(() => draft.edit(hold: value)),
                  ),
                  secondsField(
                    label: context.l10n.exitDurationS,
                    value: timing.exitDuration,
                    changed: (value) =>
                        edit(() => draft.edit(exitDuration: value)),
                  ),
                ],
                if (state.conflicts.isNotEmpty)
                  AppText(
                    context.l10n.reviewAnnotationTimingConflictsBeforeExporting,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (stale)
                  AppText(
                    context.l10n.annotationVideoChangedReopenProperties,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                AppText(
                  context
                      .l10n
                      .timingChangesAppliedTogetherCancelKeepsDocumentUnchanged,
                ),
              ],
            ),
          ),
        ),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.of(context).pop(),
            child: AppText(context.l10n.cancel),
          ),
          AppButton.primary(
            onPressed: invalid.isEmpty && !stale ? apply : null,
            child: AppText(context.l10n.apply),
          ),
        ],
      );
    },
  );
}
