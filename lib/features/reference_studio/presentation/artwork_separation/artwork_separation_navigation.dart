import 'package:flutter/material.dart';

import '../../../../core/document/domain/project.dart';
import '../../../editor/application/editor_cubit.dart';
import '../../../../l10n/app_strings.dart';
import '../../application/artwork_separation_cubit.dart';
import '../../../segment_preview/presentation/preview_range/widgets/project_plan_preview.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import 'artwork_separation_dialog.dart';
import '../../../../core/rendering/timeline.dart';
import '../../domain/animation/artwork_separation_policy.dart';

void showArtworkSeparationSelectionRequired(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: AppText(
        context.l10n.selectOneReferenceArtworkSeparateConnectors,
      ),
    ),
  );
}

Future<void> showArtworkSeparationWorkflow(
  BuildContext context, {
  required EditorCubit editor,
  required DoodleProject source,
  required Scene scene,
  required int epoch,
  required int revision,
  required ArtworkSeparationCubit cubit,
}) async {
  final graphic = cubit.original;
  bool current() =>
      !editor.isClosed &&
      identical(source, editor.state.project) &&
      editor.documentEpoch == epoch &&
      editor.state.revision == revision &&
      editor.state.scene.id == scene.id;
  if (!context.mounted) return;
  final apply = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => ArtworkSeparationDialog(
      cubit: cubit,
      onReview: () async {
        final request = cubit.state;
        bool active() =>
            current() && !cubit.isClosed && identical(request, cubit.state);
        if (!active() || request.busy || request.parts.isEmpty) {
          throw const PlanBuildCancelled();
        }
        final separated = replaceSeparatedArtwork(
          scene,
          graphic.id,
          separateArtwork(graphic, request.parts),
        );
        final plan = ProjectPlan.build(
          source.copyWith(scenes: [separated]),
          editor.artworks,
          isCurrent: active,
        );
        await showDialog<void>(
          context: context,
          builder: (reviewContext) => AppDialog.alert(
            title: AppText(reviewContext.l10n.reviewIndependentElementTiming),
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
        return active();
      },
    ),
  );
  if (apply == true &&
      context.mounted &&
      !editor.applyArtworkSeparation(
        source: source,
        documentEpoch: epoch,
        revision: revision,
        sceneId: scene.id,
        graphicId: graphic.id,
        parts: cubit.state.parts,
      )) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppText(context.l10n.projectChangedReopenArtworkSeparation),
      ),
    );
  }
}
