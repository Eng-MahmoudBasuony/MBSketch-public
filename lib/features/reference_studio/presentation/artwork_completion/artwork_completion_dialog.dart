import '../../application/artwork_completion_preview.dart';
import '../../../segment_preview/presentation/preview_range/widgets/project_plan_preview.dart';
import '../../application/processing/artwork_completion_pixels.dart';

import 'package:flutter/services.dart' show MaxLengthEnforcement;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../editor/application/editor_cubit.dart';
import '../../../../l10n/app_strings.dart';
import '../../../script_studio/data/studio_ai.dart';
import '../../../script_studio/data/studio_preferences.dart';
import '../../application/artwork_completion_cubit.dart';
import '../../data/reference_services.dart';
import '../reference_editor/widgets/reference_svg_preview.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_text.dart';

Future<void> openArtworkCompletion(
  BuildContext context,
  EditorCubit editor,
) async {
  final source = editor.state.project;
  final epoch = editor.documentEpoch, revision = editor.state.revision;
  final scene = editor.state.scene;
  final selected = scene.graphics
      .where((g) => editor.state.selection.contains(g.id))
      .toList();
  if (selected.isEmpty) return;
  final planner = await createStudioAi();
  String model;
  try {
    final connection = await planner.connect();
    final preferred = (await PreferencesStudioStore().read())['model'];
    model = connection.models.contains(preferred)
        ? preferred!
        : connection.model;
  } finally {
    await planner.close();
  }
  final (_, images) = await createReferenceServices();
  final cubit = ArtworkCompletionCubit(
    images: images,
    vectorizer: createReferenceVectorizer(preserveBackground: true),
    model: model,
  );
  try {
    await cubit.load(selected);
    if (!context.mounted) return;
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
                child: ProjectPlanPreview(
                  plan: plan,
                  artworks: editor.artworks,
                ),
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
  } finally {
    try {
      await cubit.cancel();
    } finally {
      await cubit.close();
      await images.close();
    }
  }
}

class ArtworkCompletionDialog extends StatefulWidget {
  const ArtworkCompletionDialog({
    super.key,
    required this.cubit,
    this.onReviewScene,
  });
  final Future<void> Function()? onReviewScene;
  final ArtworkCompletionCubit cubit;
  @override
  State<ArtworkCompletionDialog> createState() =>
      _ArtworkCompletionDialogState();
}

class _ArtworkCompletionDialogState extends State<ArtworkCompletionDialog> {
  final guidance = TextEditingController();
  int index = 0;
  Offset? start;
  @override
  void dispose() {
    guidance.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ArtworkCompletionCubit, CompletionState>(
    bloc: widget.cubit,
    builder: (context, state) {
      final item = state.items.isEmpty ? null : state.items[index];
      return PopScope(
        canPop: !state.busy,
        child: AppDialog.alert(
          title: AppText(context.l10n.completeSelectedArtworkAi),
          content: SizedBox(
            width: 960,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppText(
                    context
                        .l10n
                        .markTransparentMissingAreasDescribeMissingPartExistingPixelsProtectedByDefault,
                  ),
                  if (item?.error != null || state.error != null)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: AppText(
                        context.localizeMessage(item?.error ?? state.error!),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  if (item != null) ...[
                    DropdownButton<int>(
                      value: index,
                      isExpanded: true,
                      onChanged: state.busy
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() {
                                  index = value;
                                  start = null;
                                  guidance.text = state.items[value].guidance;
                                });
                              }
                            },
                      items: [
                        for (var i = 0; i < state.items.length; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Row(
                              children: [
                                Expanded(
                                  child: AppText(state.items[i].graphic.name),
                                ),
                                if (state.items[i].error != null)
                                  const Icon(Icons.error_outline),
                                if (state.items[i].approved)
                                  const Icon(Icons.check_circle_outline),
                              ],
                            ),
                          ),
                      ],
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              AppText(context.l10n.originalDragMarkRepairArea),
                              AspectRatio(
                                aspectRatio: item.size.aspectRatio,
                                child: LayoutBuilder(
                                  builder: (context, box) {
                                    Offset normalize(Offset p) => Offset(
                                      (p.dx / box.maxWidth).clamp(0, 1),
                                      (p.dy / box.maxHeight).clamp(0, 1),
                                    );
                                    return GestureDetector(
                                      onPanStart: state.busy
                                          ? null
                                          : (details) {
                                              start = normalize(
                                                details.localPosition,
                                              );
                                            },
                                      onPanUpdate: state.busy
                                          ? null
                                          : (details) {
                                              if (start != null) {
                                                widget.cubit.setRegion(
                                                  index,
                                                  Rect.fromPoints(
                                                    start!,
                                                    normalize(
                                                      details.localPosition,
                                                    ),
                                                  ),
                                                );
                                              }
                                            },
                                      onPanEnd: (_) => start = null,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          AppImage.memory(
                                            item.original,
                                            fit: BoxFit.contain,
                                          ),
                                          if (item.region case final region?)
                                            Positioned(
                                              left: region.left * box.maxWidth,
                                              top: region.top * box.maxHeight,
                                              width:
                                                  region.width * box.maxWidth,
                                              height:
                                                  region.height * box.maxHeight,
                                              child: IgnorePointer(
                                                child: DecoratedBox(
                                                  decoration: BoxDecoration(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .primary
                                                        .withValues(alpha: .2),
                                                    border: Border.all(
                                                      color: Theme.of(context)
                                                          .colorScheme
                                                          .primary,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            children: [
                              AppText(
                                context
                                    .l10n
                                    .proposedDrawingInspectBeforeApproval,
                              ),
                              AspectRatio(
                                aspectRatio: item.size.aspectRatio,
                                child: item.svg == null
                                    ? const Center(
                                        child: Icon(Icons.image_outlined),
                                      )
                                    : ReferenceSvgPreview(svg: item.svg!),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    AppButton.text(
                      onPressed: state.busy
                          ? null
                          : () => widget.cubit.setRegion(
                              index,
                              completionWholeRegion,
                            ),
                      child: AppText(context.l10n.markEntireElement),
                    ),
                    AppTextField(
                      controller: guidance,
                      enabled: !state.busy,
                      maxLines: 2,
                      maxLength: completionGuidanceLimit,
                      maxLengthEnforcement: MaxLengthEnforcement.none,
                      decoration: InputDecoration(
                        labelText: context.l10n.describeMissingPart,
                      ),
                      onChanged: (text) =>
                          widget.cubit.setGuidance(index, text),
                    ),
                    CheckboxListTile(
                      value: item.replaceMarkedPixels,
                      onChanged: state.busy || item.region == null
                          ? null
                          : (value) => widget.cubit.setReplaceMarkedPixels(
                              index,
                              value ?? false,
                            ),
                      title: AppText(
                        context.l10n.allowReplacingExistingPixelsInsideArea,
                      ),
                      subtitle: AppText(
                        context
                            .l10n
                            .useDamagedCutEdgesPixelsOutsideMarkedAreaRemainProtectedReviewAgain,
                      ),
                    ),
                    CheckboxListTile(
                      value: item.approved,
                      onChanged: state.busy || item.result == null
                          ? null
                          : (value) =>
                                widget.cubit.approve(index, value ?? false),
                      title: AppText(context.l10n.iReviewedApproveElement),
                    ),
                    if (state.busy) const AppLinearProgressIndicator(),
                    AppButton.primaryIcon(
                      onPressed:
                          state.busy ||
                              item.region == null ||
                              !validCompletionGuidance(guidance.text)
                          ? null
                          : () => widget.cubit.generate(index, guidance.text),
                      icon: const Icon(Icons.auto_fix_high),
                      label: AppText(context.l10n.generateRepairProposal),
                    ),
                    if (state.items.length > 1)
                      AppText(
                        context
                            .l10n
                            .describeEachMarkedElementBeforeBatchGeneration,
                      ),
                    if (state.items.length > 1)
                      AppButton.textIcon(
                        onPressed: state.busy || !widget.cubit.canGenerateMarked
                            ? null
                            : () => widget.cubit.generateMarked(),
                        icon: const Icon(Icons.auto_fix_high),
                        label: AppText(context.l10n.generateAllMarkedProposals),
                      ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            if (widget.onReviewScene != null)
              AppButton.textIcon(
                onPressed:
                    state.busy || !state.items.any((i) => i.result != null)
                    ? null
                    : widget.onReviewScene,
                icon: const Icon(Icons.play_arrow),
                label: AppText(context.l10n.reviewRepairedScene),
              ),
            AppButton.text(
              onPressed: () async {
                await widget.cubit.cancel();
                if (context.mounted) Navigator.pop(context, false);
              },
              child: AppText(context.l10n.cancel),
            ),
            AppButton.primary(
              onPressed: state.busy || !state.items.any((i) => i.approved)
                  ? null
                  : () => Navigator.pop(context, true),
              child: AppText(context.l10n.applyApprovedRepairs),
            ),
          ],
        ),
      );
    },
  );
}
