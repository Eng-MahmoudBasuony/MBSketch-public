import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import '../../application/video_document_cubit.dart';
import '../../application/video_geometry_draft_cubit.dart';
import '../../domain/video_annotation_document.dart';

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
          : context.tr(
              positive ? 'Enter a positive size.' : 'Enter a finite number.',
            );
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
      return AlertDialog(
        title: Text(context.tr('Annotation position and size')),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(graphic.name),
                Text(
                  context.tr(
                    annotation.targetId == null
                        ? 'Position is measured in source video pixels.'
                        : 'Position is measured in the tracking target anchor. It follows the saved tracking path.',
                  ),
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
                  Text(
                    context.tr(
                      'The annotation or video changed. Reopen its properties.',
                    ),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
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
            onPressed: !stale && invalid.isEmpty ? apply : null,
            child: Text(context.tr('Apply')),
          ),
        ],
      );
    },
  );
}
