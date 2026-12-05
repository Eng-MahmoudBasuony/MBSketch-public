export '../../artwork_separation_feature.dart' show openArtworkSeparation;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../../application/artwork_separation_cubit.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/typography/app_text.dart';

class ArtworkSeparationDialog extends StatefulWidget {
  const ArtworkSeparationDialog({
    super.key,
    required this.cubit,
    required this.onReview,
  });
  final ArtworkSeparationCubit cubit;
  final Future<bool> Function() onReview;
  @override
  State<ArtworkSeparationDialog> createState() =>
      _ArtworkSeparationDialogState();
}

class _ArtworkSeparationDialogState extends State<ArtworkSeparationDialog> {
  bool reviewed = false, reviewing = false;
  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<ArtworkSeparationCubit, ArtworkSeparationState>(
    bloc: widget.cubit,
    listener: (_, state) {
      if (state.busy) setState(() => reviewed = false);
    },
    builder: (context, state) => AppDialog.alert(
      title: AppText(context.l10n.separateElementsIndependentTiming),
      scrollable: true,
      content: SizedBox(
        width: 620,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(
              context
                  .l10n
                  .extractEachArrowIntoOwnElementUsingOriginalPixelsReviewBeforeApplying,
            ),
            if (state.busy) const AppLinearProgressIndicator(),
            if (state.error.isNotEmpty)
              AppText(context.localizeMessage(state.error)),
            for (final issue in state.details) AppText(issue),
            if (state.parts.isNotEmpty) ...[
              for (final part in state.parts) AppText(part.graphic.name),
              AppButton.text(
                onPressed: reviewing
                    ? null
                    : () async {
                        setState(() => reviewing = true);
                        try {
                          final accepted = await widget.onReview();
                          if (mounted) setState(() => reviewed = accepted);
                        } catch (_) {
                          if (mounted) setState(() => reviewed = false);
                        } finally {
                          if (mounted) setState(() => reviewing = false);
                        }
                      },
                child: AppText(context.l10n.reviewIndependentElementTiming),
              ),
            ],
          ],
        ),
      ),
      actions: [
        AppButton.text(
          onPressed: reviewing
              ? null
              : () async {
                  await widget.cubit.cancel();
                  if (context.mounted) Navigator.pop(context, false);
                },
          child: AppText(context.l10n.cancel),
        ),
        AppButton.secondary(
          onPressed: state.busy || reviewing ? null : widget.cubit.prepare,
          child: AppText(context.l10n.analyzeElementSeparation),
        ),
        AppButton.primary(
          onPressed:
              !state.busy && !reviewing && reviewed && state.parts.isNotEmpty
              ? () => Navigator.pop(context, true)
              : null,
          child: AppText(context.l10n.applySeparation),
        ),
      ],
    ),
  );
}
