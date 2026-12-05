import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/fields/numeric_field.dart';
import '../director_cubit.dart';
import '../../../domain/director_spend.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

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
        builder: (context, refresh) => AppDialog.alert(
          title: AppText(context.l10n.operationRequestLimits),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText(
                  context
                      .l10n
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
                if (error != null) AppText(context.localizeMessage(error!)),
              ],
            ),
          ),
          actions: [
            AppButton.text(
              onPressed: () => Navigator.pop(context),
              child: AppText(context.l10n.cancel),
            ),
            AppButton.primary(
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
              child: AppText(context.l10n.apply),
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
            AppText(
              context.l10n.operationRequestsTextImages(
                record?.used(DirectorSpendKind.text) ?? 0,
                limits.text,
                record?.used(DirectorSpendKind.image) ?? 0,
                limits.images,
              ),
            ),
            AppButton.text(
              key: const ValueKey('director-spend-limits'),
              onPressed: state.busy ? null : () => _limits(context),
              child: AppText(context.l10n.operationRequestLimits),
            ),
            AppButton.text(
              key: const ValueKey('director-new-operation'),
              onPressed: state.busy ? null : director.startNewSpendOperation,
              child: AppText(context.l10n.startNewOperation),
            ),
          ],
        ),
        if (state.spending.newOperationRequested)
          AppText(
            context
                .l10n
                .newOperationStartsOnNextRequestPreviousReservationsRemainHistory,
          ),
        if (estimate == null)
          AppText(
            context
                .l10n
                .planningUsesRequestsTooSceneStructureRequestMinimumUnknownUntilPlanningFinishes,
          ),
        if (estimate != null)
          AppText(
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
