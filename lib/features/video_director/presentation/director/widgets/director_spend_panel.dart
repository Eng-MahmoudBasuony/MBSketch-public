import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/fields/numeric_field.dart';
import '../director_cubit.dart';
import '../../../domain/director_spend.dart';

/// Displays the Cubit's immutable operation state. Local variables below are
/// only the dialog's temporary number-editing buffers; domain parsing validates
/// them and the Cubit owns every persistent limit/new-operation intent.
class DirectorSpendPanel extends StatelessWidget {
  const DirectorSpendPanel({
    super.key,
    required this.director,
    required this.state,
  });
  final DirectorCubit director;
  final DirectorState state;
  Future<void> _limits(BuildContext context) async {
    final record = state.spending.record;
    final limits = record?.limits ?? director.spending!.requestedLimits;
    var text = limits.text.toDouble(), images = limits.images.toDouble();
    String? error;
    final changed = await showDialog<DirectorSpendLimits>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const LText('Operation request limits'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LText(
                  'Limits count generation requests, not money or tokens. Failures, cancellations and uncertain results remain counted. Raising a limit authorizes more requests for this operation.',
                ),
                NumericField(
                  label: 'Text and vision requests',
                  value: text,
                  onChanged: (value) => text = value,
                ),
                NumericField(
                  label: 'Image requests',
                  value: images,
                  onChanged: (value) => images = value,
                ),
                if (error != null) LText(error!),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const LText('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                try {
                  Navigator.pop(
                    context,
                    DirectorSpendLimits.fromNumbers(text, images),
                  );
                } on FormatException catch (e) {
                  refresh(() => error = e.message);
                }
              },
              child: const LText('Apply'),
            ),
          ],
        ),
      ),
    );
    if (changed != null && context.mounted) {
      await director.changeSpendLimits(changed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final record = state.spending.record, estimate = state.spending.estimate;
    final limits = record?.limits ?? director.spending!.requestedLimits;
    String replace(String key, Map<String, Object> values) {
      var result = context.tr(key);
      for (final entry in values.entries) {
        result = result.replaceAll('{${entry.key}}', '${entry.value}');
      }
      return result;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              replace(
                'Operation requests: text {text}/{textLimit}, images {images}/{imageLimit}',
                {
                  'text': record?.used(DirectorSpendKind.text) ?? 0,
                  'textLimit': limits.text,
                  'images': record?.used(DirectorSpendKind.image) ?? 0,
                  'imageLimit': limits.images,
                },
              ),
            ),
            TextButton(
              key: const ValueKey('director-spend-limits'),
              onPressed: state.busy ? null : () => _limits(context),
              child: const LText('Operation request limits'),
            ),
            TextButton(
              key: const ValueKey('director-new-operation'),
              onPressed: state.busy ? null : director.startNewSpendOperation,
              child: const LText('Start new operation'),
            ),
          ],
        ),
        if (state.spending.newOperationRequested)
          const LText(
            'A new operation starts on the next request. Previous reservations remain in history.',
          ),
        if (estimate == null)
          const LText(
            'Planning uses requests too. The scene structure and request minimum are unknown until planning finishes; retries and repairs may need more.',
          ),
        if (estimate != null)
          Text(
            replace(
              'Minimum remaining: {minimum} text requests; {illustrated} if unknown boards need illustrations. Known images: {images}. Retries and repairs are additional.',
              {
                'minimum': estimate.textRemaining,
                'illustrated': estimate.illustrationTextRemaining,
                'images': estimate.imagesRemaining,
              },
            ),
          ),
      ],
    );
  }
}
