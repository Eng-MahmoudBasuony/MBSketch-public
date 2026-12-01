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
          title: const LText(AppString.operationRequestLimits),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LText(
                  AppString
                      .limitsCountGenerationRequestsNotMoneyTokensFailuresCancellationsUncertainResultsRemain,
                ),
                NumericField(
                  label: context.l10n.textVisionRequests,
                  value: text,
                  onChanged: (value) => text = value,
                ),
                NumericField(
                  label: context.l10n.imageRequests,
                  value: images,
                  onChanged: (value) => images = value,
                ),
                if (error != null) LText.message(error!),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const LText(AppString.cancel),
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
              child: const LText(AppString.apply),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              context.l10n.operationRequestsTextImages(
                record?.used(DirectorSpendKind.text) ?? 0,
                limits.text,
                record?.used(DirectorSpendKind.image) ?? 0,
                limits.images,
              ),
            ),
            TextButton(
              key: const ValueKey('director-spend-limits'),
              onPressed: state.busy ? null : () => _limits(context),
              child: const LText(AppString.operationRequestLimits),
            ),
            TextButton(
              key: const ValueKey('director-new-operation'),
              onPressed: state.busy ? null : director.startNewSpendOperation,
              child: const LText(AppString.startNewOperation),
            ),
          ],
        ),
        if (state.spending.newOperationRequested)
          const LText(
            AppString
                .newOperationStartsOnNextRequestPreviousReservationsRemainHistory,
          ),
        if (estimate == null)
          const LText(
            AppString
                .planningUsesRequestsTooSceneStructureRequestMinimumUnknownUntilPlanningFinishes,
          ),
        if (estimate != null)
          Text(
            context.l10n
                .minimumRemainingTextRequestsIfUnknownBoardsNeedIllustrationsKnownImagesRetries(
                  estimate.textRemaining,
                  estimate.illustrationTextRemaining,
                  estimate.imagesRemaining,
                ),
          ),
      ],
    );
  }
}
