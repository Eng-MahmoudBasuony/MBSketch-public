import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/output_variant.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/media/audio_playback.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import '../../domain/output_composition.dart';
import '../../domain/use_cases/output_version_operation.dart';
import 'output_draft_cubit.dart';
import 'output_preview_cubit.dart';
import 'widgets/output_preview_panel.dart';

/// Presentation borrows one prepared session; its feature entry owns cleanup.
Future<OutputVariant?> showOutputPreparationDialog(
  BuildContext context, {
  required OutputPreviewCubit preview,
  required OutputDraftCubit draft,
  required EditorCubit editor,
  required ArtworkStore art,
  required AudioPlayback audio,
  required DoodleProject source,
  required ProjectPlan sourcePlan,
  OutputVariant? existing,
  int? initialWidth,
  int? initialHeight,
}) => showDialog<OutputVariant>(
  context: context,
  barrierDismissible: false,
  builder: (_) => BlocProvider.value(
    value: draft,
    child: _OutputDialog(
      preview: preview,
      editor: editor,
      art: art,
      audio: audio,
      source: source,
      sourcePlan: sourcePlan,
      existing: existing,
      initialWidth: initialWidth,
      initialHeight: initialHeight,
    ),
  ),
);

class _OutputDialog extends StatefulWidget {
  const _OutputDialog({
    required this.preview,
    required this.editor,
    required this.art,
    required this.audio,
    required this.source,
    required this.sourcePlan,
    this.existing,
    this.initialWidth,
    this.initialHeight,
  });
  final OutputPreviewCubit preview;
  final EditorCubit editor;
  final ArtworkStore art;
  final AudioPlayback audio;
  final DoodleProject source;
  final ProjectPlan sourcePlan;
  final OutputVariant? existing;
  final int? initialWidth, initialHeight;
  @override
  State<_OutputDialog> createState() => _OutputDialogState();
}

class _OutputDialogState extends State<_OutputDialog> {
  late int width = widget.existing?.width ?? widget.initialWidth ?? 1080,
      height = widget.existing?.height ?? widget.initialHeight ?? 1920;
  int? selectedScene;
  final feedback = TextEditingController();
  late final outputName = TextEditingController(
    text: widget.existing?.name ?? '$width × $height',
  );
  @override
  void dispose() {
    feedback.dispose();
    outputName.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<OutputPreviewCubit, OutputPreviewState>(
    bloc: widget.preview,
    builder: (context, previewState) => BlocBuilder<OutputDraftCubit, OutputDraftState>(
      builder: (context, state) {
        final cubit = context.read<OutputDraftCubit>();
        return PopScope(
          canPop: !state.busy,
          child: AppDialog.alert(
            title: AppText(context.l10n.prepareOutputVersion),
            content: SizedBox(
              width: 820,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppText(
                      context
                          .l10n
                          .artworkAudioSharedVersionOnlyChangesCompositionReviewEverySceneBeforeApproval,
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final size in [
                          (1080, 1920),
                          (1080, 1080),
                          (1080, 1350),
                          (1920, 1080),
                        ])
                          ChoiceChip(
                            label: AppText(
                              '${size.$1} × ${size.$2}',
                              textDirection: TextDirection.ltr,
                            ),
                            selected: width == size.$1 && height == size.$2,
                            onSelected: state.busy
                                ? null
                                : (_) => setState(() {
                                    cubit.reset();
                                    if (outputName.text == '$width × $height') {
                                      outputName.text =
                                          '${size.$1} × ${size.$2}';
                                    }
                                    width = size.$1;
                                    height = size.$2;
                                  }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: outputName,
                      enabled: !state.busy,
                      maxLength: outputNameLimit,
                      decoration: InputDecoration(
                        labelText: context.l10n.outputName,
                      ),
                    ),
                    AppTextField(
                      controller: feedback,
                      enabled: !state.busy,
                      maxLength: 1000,
                      minLines: 1,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: context.l10n.compositionGuidanceOptional,
                        hintText:
                            context.l10n.exampleKeepTitleTogetherCenterDiagram,
                      ),
                    ),
                    if (state.busy) ...[
                      const AppLinearProgressIndicator(),
                      AppText(
                        context.l10n.preparingScene('${state.completed + 1}'),
                      ),
                    ] else
                      Wrap(
                        spacing: 8,
                        children: [
                          AppButton.primaryIcon(
                            onPressed: () => cubit.prepare(
                              width,
                              height,
                              feedback: feedback.text.trim(),
                              name: outputName.text.trim(),
                              id: outputDraftId(widget.existing, width, height),
                            ),
                            icon: const Icon(Icons.auto_awesome),
                            label: AppText(context.l10n.smartPreparation),
                          ),
                          AppButton.text(
                            onPressed: () => cubit.fit(
                              width,
                              height,
                              id: outputDraftId(widget.existing, width, height),
                              name: outputName.text.trim(),
                            ),
                            child: AppText(context.l10n.fitIntactArtwork),
                          ),
                        ],
                      ),
                    if (state.error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: AppText(
                          context.localizeMessage(state.error!),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    if (previewState.plan != null) ...[
                      const SizedBox(height: 12),
                      OutputPreviewPanel(
                        scenes: widget.source.scenes,
                        selectedScene: selectedScene,
                        onSelect: (index) =>
                            setState(() => selectedScene = index),
                        sourcePlan: widget.sourcePlan,
                        variant: previewState.variant!,
                        plan: previewState.plan!,
                        art: widget.art,
                        audio: widget.audio,
                      ),
                      CheckboxListTile(
                        value: previewState.reviewed,
                        onChanged: state.busy
                            ? null
                            : (v) => widget.preview.review(v ?? false),
                        title: AppText(
                          context
                              .l10n
                              .iReviewedCompositionLetteringRelationshipsEveryScene,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              AppButton.text(
                onPressed: () async {
                  await cubit.cancel();
                  if (context.mounted) Navigator.pop(context);
                },
                child: AppText(context.l10n.cancel),
              ),
              AppButton.primary(
                onPressed:
                    !state.busy && state.draft != null && previewState.reviewed
                    ? () {
                        try {
                          final approved = state.draft!.renamed(
                            outputName.text.trim(),
                          );
                          OutputVersionOperation(widget.editor)
                              .approve(approved);
                          Navigator.pop(context, approved);
                        } on OutputValidationFailure catch (e) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: AppText(
                                context.localizeMessage(e.message),
                              ),
                            ),
                          );
                        }
                      }
                    : null,
                child: AppText(context.l10n.approveOutputVersion),
              ),
            ],
          ),
        );
      },
    ),
  );
}
