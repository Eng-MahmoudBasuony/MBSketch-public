import 'widgets/reference_board_canvas.dart';
import 'widgets/reference_encoded_image.dart';
import '../../domain/reference_scene_repair.dart';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'widgets/reference_svg_preview.dart';

import '../../../../core/document/domain/project.dart';
import '../../../project_files/data/project_store.dart';
import '../../../../l10n/app_strings.dart';
import '../../application/reference_cubit.dart';
import '../../../design_profiles/presentation/profiles/widgets/profile_generation_session_panel.dart';
import '../../domain/reference_document.dart';
import '../cutout_editor/reference_cutout_dialog.dart';
import '../../../design_profiles/presentation/profiles/widgets/design_profile_picker.dart';
import '../../../../core/generation/domain/studio_design.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/typography/app_selectable_text.dart';
import '../../../design_system/presentation/typography/app_text.dart';

export '../../reference_studio_feature.dart' show openReferenceStudio;

class ReferenceDialog extends StatefulWidget {
  const ReferenceDialog({
    super.key,
    required this.cubit,
    required this.canvas,
    this.onOpenScriptStudio,
  });
  final Future<List<Scene>?> Function()? onOpenScriptStudio;
  final ReferenceCubit cubit;
  final Size canvas;
  @override
  State<ReferenceDialog> createState() => _ReferenceDialogState();
}

class _ReferenceDialogState extends State<ReferenceDialog> {
  final script = TextEditingController(), revision = TextEditingController();
  bool initialized = false, selecting = false, advanced = false;
  int sceneCount = 0, sceneTransition = 3;
  String? selected, vectorPreview, clearedScript, clearedRevision;
  Offset? start, end;
  ReferenceCubit get cubit => widget.cubit;
  @override
  void initState() {
    super.initState();
    cubit.load();
  }

  @override
  void dispose() {
    script.dispose();
    revision.dispose();
    super.dispose();
  }

  Future<String?> ask(String title) async {
    var text = '';
    return showDialog<String>(
      context: context,
      builder: (ctx) => AppDialog.alert(
        title: AppText(context.localizeMessage(title)),
        content: AppTextField(
          onChanged: (value) => text = value,
          autofocus: true,
          maxLines: 3,
          maxLength: 1000,
        ),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.pop(ctx),
            child: AppText(context.l10n.cancel),
          ),
          AppButton.primary(
            onPressed: () => Navigator.pop(ctx, text.trim()),
            child: AppText(context.l10n.continueLabel),
          ),
        ],
      ),
    );
  }

  Future<void> addRegion(ReferenceBoard board) async {
    if (start == null || end == null) return;
    final r = Rect.fromPoints(start!, end!);
    if (r.width < .01 || r.height < .01) return;
    final name = await ask('Name this image region');
    if (name != null && name.isNotEmpty) {
      await cubit.addRegion(board.id, name, r);
    }
    if (mounted) {
      setState(() {
        selecting = false;
        start = null;
        end = null;
      });
    }
  }

  Widget preview(ReferenceBoard board) {
    final data = board.candidate ?? board.image;
    if (data == null) return const SizedBox.shrink();
    return Column(
      children: [
        if (board.candidate != null)
          AppText(context.l10n.candidatePreviewApprovedArtworkUnchanged),
        if (board.independentCandidate || board.independentAnimation)
          AppText(
            context
                .l10n
                .connectionsAddedAsSeparateEditableElementsWhenPreparingScene,
          ),
        ReferenceBoardCanvas(
          board: board,
          selecting: selecting,
          advanced: advanced,
          start: start,
          end: end,
          onSelectionStart: (point) => setState(() {
            start = point;
            end = point;
          }),
          onSelectionUpdate: (point) => setState(() => end = point),
          onSelectionEnd: () => addRegion(board),
        ),
        if (board.candidate != null)
          AppButton.primaryIcon(
            onPressed: cubit.state.busy ? null : () => cubit.approve(board.id),
            icon: const Icon(Icons.check),
            label: AppText(
              (board.editableCandidate != null
                  ? context.l10n.approveTechnicalScene
                  : context.l10n.approveImage),
            ),
          ),
        if (board.editableCandidate != null || board.editableScene != null)
          AppText(context.l10n.technicalSceneCodeElementsRemainEditable),
        if (advanced &&
            board.approved &&
            board.candidate == null &&
            board.editableScene == null) ...[
          AppText(
            context
                .l10n
                .approvedImagesConvertAutomaticallySvgWhenAddedReadyPenDrawingRegionsEach,
          ),
          if (board.parts.any((p) => p.svg != null))
            AppButton.secondaryIcon(
              onPressed: cubit.state.busy
                  ? null
                  : () => cubit.exportSvgElements(board.id),
              icon: const Icon(Icons.folder_zip_outlined),
              label: AppText(context.l10n.exportApprovedSvgElements),
            ),
          Wrap(
            spacing: 12,
            children: [
              if (board.parts.isEmpty)
                AppButton.secondaryIcon(
                  onPressed: cubit.state.busy
                      ? null
                      : () => cubit.suggestRegions(board.id),
                  icon: const Icon(Icons.auto_awesome_mosaic),
                  label: AppText(context.l10n.suggestDetailedElementRegions),
                ),
              if (board.parts.isNotEmpty)
                AppButton.secondaryIcon(
                  onPressed: cubit.state.busy
                      ? null
                      : () => cubit.traceRegions(board.id),
                  icon: const Icon(Icons.polyline),
                  label: AppText(context.l10n.convertRegionsDetailedSvgLocally),
                ),
            ],
          ),
          AppText(
            context
                .l10n
                .addingConvertsApprovedImagesSvgLocallyNewConversionsRemoveNearWhiteExterior,
          ),
          AppButton.secondaryIcon(
            onPressed: cubit.state.busy
                ? null
                : () => setState(() => selecting = !selecting),
            icon: const Icon(Icons.crop),
            label: AppText(
              (selecting
                  ? context.l10n.dragOverRegionImage
                  : context.l10n.selectAnimationRegions),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ReferenceCubit, ReferenceState>(
    bloc: cubit,
    builder: (context, s) {
      if (s.loaded && !initialized) {
        script.text = s.document.script;
        sceneCount = s.document.requestedSceneCount;
        sceneTransition = s.document.boards.isEmpty
            ? 3
            : s.document.sceneTransition;
        initialized = true;
      }
      final doc = s.document;
      final board =
          doc.boards.where((b) => b.id == selected).firstOrNull ??
          doc.boards.firstOrNull;
      return PopScope(
        canPop: !s.busy,
        child: AppDialog.fullscreen(
          child: Scaffold(
            appBar: AppBar(
              title: AppText(context.l10n.visualReferenceStudio),
              automaticallyImplyLeading: false,
              actions: [
                if (widget.onOpenScriptStudio != null)
                  AppButton.textIcon(
                    onPressed: s.busy
                        ? null
                        : () async {
                            final scenes = await widget.onOpenScriptStudio!();
                            if (scenes != null && context.mounted) {
                              Navigator.pop(context, scenes);
                            }
                          },
                    icon: const Icon(Icons.article_outlined),
                    label: AppText(context.l10n.scriptStudio),
                  ),
                AppIconButton(
                  onPressed: s.busy ? null : () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            body: Column(
              children: [
                if (s.busy) const AppLinearProgressIndicator(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1100),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AppText(
                              context
                                  .l10n
                                  .useChatGptConnectionChooseVisualReferenceOnceThenReviewEachGenerated,
                            ),
                            Wrap(
                              spacing: 16,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (doc.reference != null)
                                  SizedBox(
                                    width: 220,
                                    height: 130,
                                    child: ReferenceEncodedImage(
                                      data: doc.reference!,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                AppButton.secondaryIcon(
                                  onPressed: s.busy
                                      ? null
                                      : () async {
                                          final file = await pickBytes([
                                            'png',
                                            'jpg',
                                            'jpeg',
                                            'webp',
                                          ]);
                                          if (file != null) {
                                            await cubit.setReference(
                                              file.$1,
                                              file.$2,
                                            );
                                          }
                                        },
                                  icon: const Icon(
                                    Icons.add_photo_alternate_outlined,
                                  ),
                                  label: AppText(
                                    context.l10n.chooseVisualReference,
                                  ),
                                ),
                                DesignProfilePicker(
                                  profile: doc.profile,
                                  design:
                                      doc.profile?.design ??
                                      const StudioDesign(),
                                  enabled: !s.busy,
                                  onSelect: (choose) async {
                                    final snapshot = cubit.state.document;
                                    final profile = await choose();
                                    if (!context.mounted ||
                                        profile == null ||
                                        cubit.state.document != snapshot) {
                                      return;
                                    }
                                    await cubit.setProfile(profile);
                                  },
                                ),
                                if (doc.profile == null)
                                  AppText(doc.referenceName),
                              ],
                            ),
                            const SizedBox(height: 12),
                            AppTextField(
                              controller: script,
                              minLines: 3,
                              maxLines: 7,
                              maxLength: 24000,
                              enabled: !s.busy,
                              decoration: InputDecoration(
                                labelText: context.l10n.videoScript,
                                border: const OutlineInputBorder(),
                              ),
                            ),
                            if (cubit.technical != null)
                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                value: doc.technicalStyle,
                                onChanged: s.busy || doc.profile != null
                                    ? null
                                    : (enabled) => cubit.setTechnicalStyle(
                                        enabled == true,
                                      ),
                                title: AppText(
                                  context
                                      .l10n
                                      .useTechnicalTeachingStylesNewScenes,
                                ),
                                subtitle: AppText(
                                  (doc.profile != null
                                      ? context
                                            .l10n
                                            .aiReferenceProfilesUseImageArtworkChooseSingleReferenceEnableTechnicalTeaching
                                      : context
                                            .l10n
                                            .configurationFilesDartCodeDeviceScreensDiagnosticsUseEditableTextExistingApproved),
                                ),
                              ),
                            Wrap(
                              spacing: 8,
                              children: [
                                AppButton.textIcon(
                                  onPressed: !s.loaded
                                      ? null
                                      : () async {
                                          final previousScript = script.text;
                                          final previousRevision =
                                              revision.text;
                                          if (await cubit.clearDraft() &&
                                              mounted) {
                                            clearedScript = previousScript;
                                            clearedRevision = previousRevision;
                                            setState(() {
                                              script.clear();
                                              revision.clear();
                                              selected = null;
                                              vectorPreview = null;
                                              selecting = false;
                                              start = null;
                                              end = null;
                                            });
                                          }
                                        },
                                  icon: const Icon(Icons.clear_all),
                                  label: AppText(context.l10n.clearPrompt),
                                ),
                                if (cubit.canUndoClear)
                                  AppButton.textIcon(
                                    onPressed: () async {
                                      final restored = await cubit.undoClear();
                                      if (restored && mounted) {
                                        setState(() {
                                          script.text =
                                              clearedScript ??
                                              cubit.state.document.script;
                                          revision.text = clearedRevision ?? '';
                                          selected = null;
                                        });
                                      }
                                    },
                                    icon: const Icon(Icons.undo),
                                    label: AppText(context.l10n.undoClear),
                                  ),
                              ],
                            ),
                            AppText(
                              context
                                  .l10n
                                  .clearsPromptUnapprovedScenesKeepsReferenceApprovedArtwork,
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 16,
                              runSpacing: 12,
                              children: [
                                SizedBox(
                                  width: 230,
                                  child: DropdownButtonFormField<int>(
                                    isExpanded: true,
                                    key: ValueKey(
                                      'reference-scene-count-$sceneCount',
                                    ),
                                    initialValue: sceneCount,
                                    decoration: InputDecoration(
                                      labelText: context.l10n.numberScenes,
                                    ),
                                    items: [
                                      DropdownMenuItem(
                                        value: 0,
                                        child: AppText(context.l10n.fromScript),
                                      ),
                                      for (var i = 1; i <= 6; i++)
                                        DropdownMenuItem(
                                          value: i,
                                          child: AppText('$i'),
                                        ),
                                    ],
                                    onChanged: s.busy
                                        ? null
                                        : (value) => setState(
                                            () => sceneCount = value!,
                                          ),
                                  ),
                                ),
                                SizedBox(
                                  width: 290,
                                  child: DropdownButtonFormField<int>(
                                    isExpanded: true,
                                    key: ValueKey(
                                      'reference-scene-transition-$sceneTransition',
                                    ),
                                    initialValue: sceneTransition,
                                    decoration: InputDecoration(
                                      labelText: context.l10n.betweenScenes,
                                    ),
                                    items: [
                                      for (final item in {
                                        0: context.l10n.projectTransition,
                                        1: context.l10n.cutEmptyBoard,
                                        2: context.l10n.fadeEmptyBoard,
                                        3: context.l10n.wipeEmptyBoard,
                                      }.entries)
                                        DropdownMenuItem(
                                          value: item.key,
                                          child: AppText(
                                            context.localizeMessage(item.value),
                                          ),
                                        ),
                                    ],
                                    onChanged: s.busy
                                        ? null
                                        : (value) async {
                                            setState(
                                              () => sceneTransition = value!,
                                            );
                                            await cubit.setSceneTransition(
                                              value!,
                                            );
                                            if (mounted) {
                                              setState(
                                                () => sceneTransition = cubit
                                                    .state
                                                    .document
                                                    .sceneTransition,
                                              );
                                            }
                                          },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            AppText(
                              context
                                  .l10n
                                  .eachSceneComposedApprovedIndependentlyThenAddedOrder,
                            ),
                            if (doc.boards.any((b) => b.approved))
                              AppText(
                                context
                                    .l10n
                                    .planningAgainKeepsApprovedScenesAddsNewPlanUseAddSceneContinue,
                              ),
                            const SizedBox(height: 8),
                            AppButton.primary(
                              onPressed:
                                  s.busy || doc.reference == null || !s.loaded
                                  ? null
                                  : () async {
                                      await cubit.plan(
                                        script.text,
                                        sceneCount: sceneCount,
                                        transition: sceneTransition,
                                      );
                                      if (mounted) {
                                        setState(() {
                                          selected = cubit.state.document.boards
                                              .where((b) => !b.approved)
                                              .firstOrNull
                                              ?.id;
                                        });
                                      }
                                    },
                              child: AppText(context.l10n.planReferenceScenes),
                            ),
                            if (s.message.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: AppText(
                                  context.localizeMessage(s.message),
                                ),
                              ),
                            if (s.busy)
                              AppButton.text(
                                onPressed: cubit.cancelGeneration,
                                child: AppText(
                                  context.l10n.stopImageGeneration,
                                ),
                              ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final b in doc.boards)
                                  ChoiceChip(
                                    avatar: Icon(
                                      b.approved
                                          ? Icons.check_circle
                                          : b.candidate != null
                                          ? Icons.preview
                                          : Icons.image_outlined,
                                      size: 18,
                                    ),
                                    label: AppText(
                                      '${doc.boards.indexOf(b) + 1}. ${b.title}',
                                    ),
                                    selected: board?.id == b.id,
                                    onSelected: s.busy
                                        ? null
                                        : (_) => setState(() {
                                            selected = b.id;
                                            selecting = false;
                                            start = null;
                                            end = null;
                                            revision.clear();
                                          }),
                                  ),
                              ],
                            ),
                            AppButton.secondaryIcon(
                              onPressed:
                                  s.busy || !s.loaded || doc.reference == null
                                  ? null
                                  : () async {
                                      final brief = await ask(
                                        'Describe the next scene',
                                      );
                                      if (brief == null ||
                                          brief.isEmpty ||
                                          !mounted) {
                                        return;
                                      }
                                      final countBefore =
                                          cubit.state.document.boards.length;
                                      await cubit.addScene(
                                        brief,
                                        transition: sceneTransition,
                                      );
                                      if (mounted &&
                                          cubit.state.document.boards.length >
                                              countBefore) {
                                        setState(() {
                                          selected = cubit
                                              .state
                                              .document
                                              .boards
                                              .last
                                              .id;
                                          revision.clear();
                                          selecting = false;
                                          start = null;
                                          end = null;
                                        });
                                      }
                                    },
                              icon: const Icon(Icons.add),
                              label: AppText(context.l10n.addScene),
                            ),
                            if (doc.boards.isNotEmpty)
                              AppText(
                                '${context.l10n.approvedScenes}: ${doc.boards.where((b) => b.approved).length} / ${doc.boards.length}. ${context.l10n.onlyApprovedScenesAdded}',
                              ),
                            if (board != null) ...[
                              const SizedBox(height: 14),
                              AppText(board.prompt),
                              const SizedBox(height: 12),
                              preview(board),
                              if (board.parts.isEmpty) ...[
                                AppTextField(
                                  controller: revision,
                                  enabled: !s.busy,
                                  maxLength: 1000,
                                  decoration: InputDecoration(
                                    labelText:
                                        (doc.technicalStyle &&
                                            (board.editableScene != null ||
                                                board.image == null)
                                        ? context.l10n.describeSceneRevision
                                        : context.l10n.describeImageRevision),
                                  ),
                                ),
                                if (cubit.hasPendingBoardGeneration(board.id))
                                  ProfileGenerationSessionPanel(
                                    session: cubit.boardGeneration(board.id)!,
                                    onResume:
                                        s.busy ||
                                            !cubit.canResumeBoardGeneration(
                                              board.id,
                                            )
                                        ? null
                                        : () =>
                                              cubit.resumeGeneration(board.id),
                                    onRestart: s.busy
                                        ? null
                                        : () => cubit.restartGeneration(
                                            board.id,
                                            revision.text,
                                          ),
                                  )
                                else
                                  AppButton.primaryIcon(
                                    onPressed: s.busy
                                        ? null
                                        : () => cubit.generate(
                                            board.id,
                                            revision.text,
                                          ),
                                    icon: const Icon(Icons.auto_awesome),
                                    label: AppText(
                                      (doc.technicalStyle &&
                                              (board.editableScene != null ||
                                                  board.image == null)
                                          ? ((board.image == null
                                                ? context
                                                      .l10n
                                                      .generateSceneReference
                                                : context
                                                      .l10n
                                                      .proposeSceneRevision))
                                          : ((board.image == null
                                                ? context
                                                      .l10n
                                                      .generateImageReference
                                                : context
                                                      .l10n
                                                      .proposeImageRevision))),
                                    ),
                                  ),
                              ],
                              for (final part
                                  in advanced ? board.parts : <ReferencePart>[])
                                Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Column(
                                      children: [
                                        ListTile(
                                          title: AppText(part.name),
                                          trailing: Wrap(
                                            children: [
                                              AppIconButton(
                                                tooltip:
                                                    context.l10n.isolateElement,
                                                icon: const Icon(
                                                  Icons.content_cut,
                                                ),
                                                onPressed:
                                                    s.busy ||
                                                        part.candidate != null
                                                    ? null
                                                    : () async {
                                                        final source =
                                                            await cubit
                                                                .cutoutSource(
                                                                  board.id,
                                                                  part.id,
                                                                );
                                                        if (!context.mounted) {
                                                          return;
                                                        }
                                                        final contours =
                                                            await showDialog<
                                                              List<List<Offset>>
                                                            >(
                                                              context: context,
                                                              builder: (_) =>
                                                                  ReferenceCutoutDialog(
                                                                    source:
                                                                        source,
                                                                    initial: part
                                                                        .contours,
                                                                    name: part
                                                                        .name,
                                                                  ),
                                                            );
                                                        if (contours != null &&
                                                            mounted) {
                                                          await cubit.setCutout(
                                                            board.id,
                                                            part.id,
                                                            contours,
                                                          );
                                                        }
                                                      },
                                              ),
                                              AppIconButton(
                                                tooltip: context
                                                    .l10n
                                                    .reviseSelectedElement,
                                                onPressed: s.busy
                                                    ? null
                                                    : () async {
                                                        final value = await ask(
                                                          doc.technicalStyle &&
                                                                  (board.editableScene !=
                                                                          null ||
                                                                      board.image ==
                                                                          null)
                                                              ? 'Describe a scene revision'
                                                              : 'Describe an image revision',
                                                        );
                                                        if (value != null) {
                                                          await cubit
                                                              .revisePart(
                                                                board.id,
                                                                part.id,
                                                                value,
                                                              );
                                                        }
                                                      },
                                                icon: const Icon(
                                                  Icons.edit_outlined,
                                                ),
                                              ),
                                              AppIconButton(
                                                tooltip:
                                                    context.l10n.removeRegion,
                                                onPressed: s.busy
                                                    ? null
                                                    : () => cubit.removeRegion(
                                                        board.id,
                                                        part.id,
                                                      ),
                                                icon: const Icon(Icons.close),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (part.svg == null)
                                          AppText(
                                            context
                                                .l10n
                                                .convertsAutomaticallySvgWhenAdded,
                                          ),
                                        if (part.svgCandidate != null ||
                                            part.svg != null) ...[
                                          AppButton.textIcon(
                                            onPressed: () => setState(
                                              () => vectorPreview =
                                                  vectorPreview == part.id
                                                  ? null
                                                  : part.id,
                                            ),
                                            icon: const Icon(Icons.preview),
                                            label: AppText(
                                              context.l10n.reviewSvgDetail,
                                            ),
                                          ),
                                          if (vectorPreview == part.id)
                                            SizedBox(
                                              height: 240,
                                              child: ReferenceSvgPreview(
                                                svg:
                                                    (part.svgCandidate ??
                                                    part.svg)!,
                                              ),
                                            ),
                                          AppText(
                                            (part.svgCandidate != null
                                                ? context
                                                      .l10n
                                                      .vectorPreviewNotYetApproved
                                                : context
                                                      .l10n
                                                      .approvedSvgElement),
                                          ),
                                          if (part.svgCandidate != null)
                                            AppButton.primary(
                                              onPressed: s.busy
                                                  ? null
                                                  : () => cubit.acceptSvg(
                                                      board.id,
                                                      part.id,
                                                    ),
                                              child: AppText(
                                                context.l10n.approveSvgElement,
                                              ),
                                            ),
                                        ],
                                        if (cubit.hasPendingPartGeneration(
                                          board.id,
                                          part.id,
                                        ))
                                          ProfileGenerationSessionPanel(
                                            session: cubit.partGeneration(
                                              board.id,
                                              part.id,
                                            )!,
                                            onResume:
                                                s.busy ||
                                                    !cubit
                                                        .canResumePartGeneration(
                                                          board.id,
                                                          part.id,
                                                        )
                                                ? null
                                                : () => cubit
                                                      .resumePartGeneration(
                                                        board.id,
                                                        part.id,
                                                      ),
                                            onRestart: s.busy
                                                ? null
                                                : () async {
                                                    final instruction = await ask(
                                                      context
                                                          .l10n
                                                          .describeImageRevision,
                                                    );
                                                    if (instruction != null &&
                                                        instruction
                                                            .trim()
                                                            .isNotEmpty) {
                                                      await cubit
                                                          .restartPartGeneration(
                                                            board.id,
                                                            part.id,
                                                            instruction,
                                                          );
                                                    }
                                                  },
                                          ),
                                        if (part.candidate != null) ...[
                                          SizedBox(
                                            height: 180,
                                            child: ReferenceEncodedImage(
                                              data: part.candidate!,
                                            ),
                                          ),
                                          AppButton.primary(
                                            onPressed: s.busy
                                                ? null
                                                : () => cubit.acceptPart(
                                                    board.id,
                                                    part.id,
                                                  ),
                                            child: AppText(
                                              context
                                                  .l10n
                                                  .approveElementRevision,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (s.message.isNotEmpty)
                  Padding(
                    key: const ValueKey('reference-action-message'),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 130),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppText(
                              context.localizeMessage(s.message),
                              textAlign: TextAlign.center,
                            ),
                            if (s.generationFailure != null) ...[
                              AppText(
                                context.l10n.generationStageValue(
                                  context.localizeMessage(
                                    s.generationFailure!.stageLabel,
                                  ),
                                ),
                              ),
                              AppSelectableText(
                                context.l10n.diagnosticCode(
                                  s.generationFailure!.code,
                                ),
                              ),
                            ],
                            if (s.details?.isNotEmpty ?? false)
                              AppText(s.details!, textAlign: TextAlign.center),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (doc.boards.any((b) => b.approved))
                  AppButton.textIcon(
                    onPressed: s.busy
                        ? null
                        : () => setState(() {
                            advanced = !advanced;
                            selecting = false;
                          }),
                    icon: Icon(advanced ? Icons.expand_less : Icons.tune),
                    label: AppText(context.l10n.advancedAdjustments),
                  ),
                if (advanced &&
                    doc.boards.any(
                      (b) => b.approved && b.editableScene == null,
                    ))
                  AppButton.textIcon(
                    onPressed: s.busy
                        ? null
                        : () async {
                            await cubit.repairApprovedArtwork();
                            if (!context.mounted ||
                                cubit.state.message.isNotEmpty) {
                              return;
                            }
                            final scenes = await cubit.prepareScenes(
                              widget.canvas,
                            );
                            if (scenes != null && context.mounted) {
                              Navigator.pop(context, [
                                for (final scene in scenes)
                                  Scene.fromJson({
                                    ...scene.toJson(),
                                    referenceRepairKey: true,
                                  }),
                              ]);
                            }
                          },
                    icon: const Icon(Icons.auto_fix_high),
                    label: AppText(context.l10n.repairUpdateApprovedArtwork),
                  ),
                if (s.preparation case final progress?) ...[
                  AppText(
                    '${context.l10n.scene} ${progress.scene} / ${progress.total} — '
                    '${(progress.stage == ReferencePreparationStage.separating ? context.l10n.separatingElements : context.l10n.convertingElementsSvg)}'
                    '${progress.elements > 0 ? ' (${progress.element}/${progress.elements})' : ''}',
                  ),
                  AppButton.text(
                    onPressed: cubit.cancelPreparation,
                    child: AppText(context.l10n.stopPreparation),
                  ),
                ] else
                  AppText(
                    context
                        .l10n
                        .technicalScenesAlreadyContainEditableElementsImageBoardsSeparatedConvertedAsNeeded,
                  ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: AppButton.primaryIcon(
                      onPressed: s.busy || !doc.boards.any((b) => b.approved)
                          ? null
                          : () async {
                              final scenes = await cubit.prepareScenes(
                                widget.canvas,
                                separateElements: true,
                              );
                              if (scenes != null && context.mounted) {
                                Navigator.pop(context, scenes);
                              }
                            },
                      icon: s.busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: AppProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.playlist_add_check),
                      label: AppText(
                        (s.busy
                            ? context.l10n.processing
                            : context.l10n.prepareAddApprovedScenes),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
