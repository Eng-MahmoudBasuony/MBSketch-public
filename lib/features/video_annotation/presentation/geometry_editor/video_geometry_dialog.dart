import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import '../../application/video_document_cubit.dart';
import '../../application/video_geometry_draft_cubit.dart';
import '../../domain/video_annotation_document.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';

Future<void> showVideoGeometryDialog(
  BuildContext context, {
  required VideoDocumentCubit owner,
  required VideoAnnotation annotation,
}) async {
  if (annotation.graphic.locked) return;
  await showDialog<void>(
    context: context,
    builder: (_) => _VideoGeometryDialog(owner: owner, annotation: annotation),
  );
}

class _VideoGeometryDialog extends StatefulWidget {
  const _VideoGeometryDialog({required this.owner, required this.annotation});
  final VideoDocumentCubit owner;
  final VideoAnnotation annotation;
  @override
  State<_VideoGeometryDialog> createState() => _VideoGeometryDialogState();
}

class _VideoGeometryDialogState extends State<_VideoGeometryDialog> {
  late final draft = VideoGeometryDraftCubit(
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

  Widget field(
    String label,
    double value,
    ValueChanged<double> edit, {
    bool positive = false,
  }) => NumericField(
    key: ValueKey(label),
    label: label,
    value: value,
    validator: (text) {
      final number = double.tryParse(text ?? '');
      return number != null && number.isFinite && (!positive || number > 0)
          ? null
          : (positive
                ? context.l10n.enterPositiveSize
                : context.l10n.enterFiniteNumber);
    },
    onValidityChanged: (valid) => setState(() {
      if (valid) {
        invalid.remove(label);
      } else {
        invalid.add(label);
      }
    }),
    onChanged: (value) {
      try {
        edit(value);
      } on StateError {
        setState(() => stale = true);
      }
    },
  );

  void apply() {
    if (stale || invalid.isNotEmpty) return;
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
  ) => BlocBuilder<VideoGeometryDraftCubit, VideoAnnotation>(
    bloc: draft,
    builder: (context, annotation) {
      final graphic = annotation.graphic;
      return AppDialog.alert(
        title: AppText(context.l10n.annotationPositionSize),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppText(graphic.name),
                AppText(
                  (annotation.targetId == null
                      ? context.l10n.positionMeasuredSourceVideoPixels
                      : context
                            .l10n
                            .positionMeasuredTrackingTargetAnchorItFollowsSavedTrackingPath),
                ),
                Row(
                  children: [
                    Expanded(
                      child: field('X', graphic.x, (v) => draft.edit(x: v)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: field('Y', graphic.y, (v) => draft.edit(y: v)),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: field(
                        'Width',
                        graphic.width,
                        (v) => draft.edit(width: v),
                        positive: true,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: field(
                        'Height',
                        graphic.height,
                        (v) => draft.edit(height: v),
                        positive: true,
                      ),
                    ),
                  ],
                ),
                field(
                  'Rotation (°)',
                  graphic.rotation / math.pi * 180,
                  (v) => draft.edit(rotation: v / 180 * math.pi),
                ),
                if (stale)
                  AppText(
                    context.l10n.annotationVideoChangedReopenProperties,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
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
            onPressed: !stale && invalid.isEmpty ? apply : null,
            child: AppText(context.l10n.apply),
          ),
        ],
      );
    },
  );
}
