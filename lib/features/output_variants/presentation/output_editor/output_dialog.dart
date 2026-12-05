import '../../../script_studio/data/studio_ai.dart';
import '../../application/output_scene_snapshot.dart';
import '../../application/use_cases/output_version_operation.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../editor/application/editor_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/document/domain/output_variant.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../core/media/audio_playback.dart';
import '../../../../l10n/app_strings.dart';
import '../../../segment_preview/presentation/preview_range/widgets/project_plan_preview.dart';
import '../../domain/output_composition.dart';
import 'output_draft_cubit.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/typography/app_text.dart';

Future<OutputVariant?> showOutputPreparation(
  BuildContext context,
  EditorCubit editor,
  ArtworkStore art, {
  OutputVariant? existing,
  int? initialWidth,
  int? initialHeight,
}) async {
  final source = editor.state.project;
  final currentPlan = editor.state.plan;
  final plan = currentPlan != null && identical(currentPlan.project, source)
      ? currentPlan
      : await ProjectPlan.build(source, art);
  if (!context.mounted) return null;
  final ai = await createStudioAi();
  if (!context.mounted) {
    await ai.close();
    return null;
  }
  final audio = AudioPlayback();
  final draft = OutputDraftCubit(
    source: source,
    ai: ai,
    snapshot: (index) => OutputSceneSnapshot(art).capture(source, index),
    reviewSnapshot: (variant, index) =>
        OutputSceneSnapshot(art).capture(composeOutput(source, variant), index),
  );
  if (existing != null) draft.load(existing);
  try {
    return await showDialog<OutputVariant>(
      context: context,
      barrierDismissible: false,
      builder: (_) => BlocProvider.value(
        value: draft,
        child: _OutputDialog(
          editor: editor,
          art: art,
          audio: audio,
          source: source,
          sourcePlan: plan,
          existing: existing,
          initialWidth: initialWidth,
          initialHeight: initialHeight,
        ),
      ),
    );
  } finally {
    await draft.close();
    await audio.dispose();
    await ai.close();
  }
}

class _OutputDialog extends StatefulWidget {
  const _OutputDialog({
    required this.editor,
    required this.art,
    required this.audio,
    required this.source,
    required this.sourcePlan,
    this.existing,
    this.initialWidth,
    this.initialHeight,
  });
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
  OutputVariant? _previewVariant;
  Future<ProjectPlan>? _preview;
  bool reviewed = false;
  int previewEpoch = 0;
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
  ) => BlocBuilder<OutputDraftCubit, OutputDraftState>(
    builder: (context, state) {
      final cubit = context.read<OutputDraftCubit>();
      if (state.draft != _previewVariant) {
        _previewVariant = state.draft;
        reviewed = false;
        _preview = state.draft == null
            ? null
            : ProjectPlan.build(
                composeOutput(widget.source, state.draft!),
                widget.art,
              );
      }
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
                                    outputName.text = '${size.$1} × ${size.$2}';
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
                  if (_preview != null) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final entry in widget.source.scenes.indexed.where(
                          (e) => e.$2.graphics.isNotEmpty,
                        ))
                          ChoiceChip(
                            label: AppText(entry.$2.name),
                            selected: selectedScene == entry.$1,
                            onSelected: (_) =>
                                setState(() => selectedScene = entry.$1),
                          ),
                      ],
                    ),
                    Center(
                      child: SizedBox(
                        width: math.min(
                          740,
                          320 * state.draft!.width / state.draft!.height,
                        ),
                        height: 380,
                        child: ProjectPlanPreview(
                          key: ValueKey(previewEpoch),
                          plan: _preview!,
                          artworks: widget.art,
                          audio: widget.audio,
                          initialFraction: selectedScene == null
                              ? 1
                              : widget
                                        .sourcePlan
                                        .segments[selectedScene!]
                                        .contentStart /
                                    widget.sourcePlan.duration,
                        ),
                      ),
                    ),
                    AppButton.textIcon(
                      icon: const Icon(Icons.fullscreen),
                      label: AppText(context.l10n.openLargerPreview),
                      onPressed: () async {
                        setState(() => previewEpoch++);
                        await widget.audio.pause();
                        if (!context.mounted) return;
                        final audio = AudioPlayback();
                        try {
                          await showDialog<void>(
                            context: context,
                            builder: (ctx) => AppDialog.fullscreen(
                              child: Column(
                                children: [
                                  Align(
                                    alignment: AlignmentDirectional.centerEnd,
                                    child: AppIconButton(
                                      tooltip: ctx.l10n.close,
                                      icon: const Icon(Icons.close),
                                      onPressed: () => Navigator.pop(ctx),
                                    ),
                                  ),
                                  Expanded(
                                    child: LayoutBuilder(
                                      builder: (ctx, constraints) => Center(
                                        child: SizedBox(
                                          width: math.min(
                                            constraints.maxWidth - 32,
                                            (constraints.maxHeight - 80) *
                                                state.draft!.size.aspectRatio,
                                          ),
                                          child: ProjectPlanPreview(
                                            plan: _preview!,
                                            artworks: widget.art,
                                            audio: audio,
                                            initialFraction:
                                                selectedScene == null
                                                ? 1
                                                : widget
                                                          .sourcePlan
                                                          .segments[selectedScene!]
                                                          .contentStart /
                                                      widget
                                                          .sourcePlan
                                                          .duration,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        } finally {
                          await audio.dispose();
                        }
                      },
                    ),
                    CheckboxListTile(
                      value: reviewed,
                      onChanged: state.busy
                          ? null
                          : (v) => setState(() => reviewed = v ?? false),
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
              onPressed: !state.busy && state.draft != null && reviewed
                  ? () {
                      try {
                        final approved = state.draft!.renamed(
                          outputName.text.trim(),
                        );
                        OutputVersionOperation(widget.editor).approve(approved);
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
  );
}
