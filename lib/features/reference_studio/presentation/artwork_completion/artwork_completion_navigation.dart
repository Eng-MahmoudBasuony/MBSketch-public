import 'package:flutter/material.dart';

import '../../../../core/document/domain/project.dart';
import '../../../editor/application/editor_cubit.dart';
import '../../../../l10n/app_strings.dart';
import '../../application/artwork_completion_cubit.dart';
import '../../../segment_preview/presentation/preview_range/widgets/project_plan_preview.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import 'artwork_completion_dialog.dart';
import '../../application/artwork_completion_preview.dart';

Future<void> showArtworkCompletionWorkflow(
  BuildContext context, {
  required EditorCubit editor,
  required DoodleProject source,
  required Scene scene,
  required int epoch,
  required int revision,
  required ArtworkCompletionCubit cubit,
}) async {
  final apply = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => ArtworkCompletionDialog(
      cubit: cubit,
      onReviewScene: () async {
        final plan = buildArtworkCompletionPreview(
          editor,
          cubit,
          source: source,
          documentEpoch: epoch,
          revision: revision,
          sceneId: scene.id,
        );
        await showDialog<void>(
          context: context,
          builder: (reviewContext) => AppDialog.alert(
            title: AppText(reviewContext.l10n.reviewRepairedScene),
            scrollable: true,
            content: SizedBox(
              width: 960,
              child: ProjectPlanPreview(plan: plan, artworks: editor.artworks),
            ),
            actions: [
              AppButton.text(
                onPressed: () => Navigator.pop(reviewContext),
                child: AppText(reviewContext.l10n.close),
              ),
            ],
          ),
        );
      },
    ),
  );
  if (apply == true &&
      context.mounted &&
      !editor.applyArtworkCompletion(
        source: source,
        documentEpoch: epoch,
        revision: revision,
        sceneId: scene.id,
        replacements: cubit.approvedArtwork(),
      )) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppText(context.l10n.projectChangedReopenArtworkCompletion),
      ),
    );
  }
}
