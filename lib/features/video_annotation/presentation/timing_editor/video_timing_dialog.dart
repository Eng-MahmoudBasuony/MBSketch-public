import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import '../../application/video_document_cubit.dart';
import 'video_timing_draft_cubit.dart';
import '../../domain/annotation_timing.dart';
import '../../domain/video_annotation_document.dart';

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
        : context.tr(
            positive
                ? 'Enter a positive drawing duration.'
                : 'Enter a non-negative duration.',
          ),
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
      return AlertDialog(
        title: Text(context.tr('Annotation timing')),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.annotation.graphic.name),
                secondsField(
                  label: 'Start (s)',
                  value: timing.start,
                  changed: (value) => edit(() => draft.edit(start: value)),
                ),
                secondsField(
                  label: 'Drawing duration (s)',
                  value: timing.drawDuration,
                  positive: true,
                  changed: (value) =>
                      edit(() => draft.edit(drawDuration: value)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('Disappear after drawing')),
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
                    label: 'Keep visible after drawing (s)',
                    value: timing.hold!,
                    changed: (value) => edit(() => draft.edit(hold: value)),
                  ),
                  secondsField(
                    label: 'Exit duration (s)',
                    value: timing.exitDuration,
                    changed: (value) =>
                        edit(() => draft.edit(exitDuration: value)),
                  ),
                ],
                if (state.conflicts.isNotEmpty)
                  Text(
                    context.tr(
                      'Review annotation timing conflicts before exporting.',
                    ),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (stale)
                  Text(
                    context.tr(
                      'The annotation or video changed. Reopen its properties.',
                    ),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                Text(
                  context.tr(
                    'Timing changes are applied together. Cancel keeps the document unchanged.',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: invalid.isEmpty && !stale ? apply : null,
            child: Text(context.tr('Apply')),
          ),
        ],
      );
    },
  );
}
