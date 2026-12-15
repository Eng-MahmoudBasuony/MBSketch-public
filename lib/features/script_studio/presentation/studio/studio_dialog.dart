import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/platform/pick_bytes.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_profiles/domain/design_profile.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_feedback.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import '../../../reference_studio/domain/reference_scene_repair.dart';
import '../../../reference_studio/presentation/reference_editor/reference_studio_route.dart';
import '../../../text_editing/presentation/text_editor/text_font_route.dart';
import '../../domain/sessions/studio_cubit.dart';
import '../../domain/studio_document.dart';
import '../../domain/studio_typography.dart';
import 'widgets/studio_approved_library.dart';
import 'widgets/studio_connection_bar.dart';
import 'widgets/studio_design_controls.dart';
import 'widgets/studio_element_name.dart';
import 'widgets/studio_scene_review.dart';

part 'widgets/studio_script_form.dart';
part 'widgets/studio_drawing_dialogs.dart';
part 'widgets/studio_approval_bar.dart';

class StudioDialog extends StatefulWidget {
  const StudioDialog({
    super.key,
    required this.cubit,
    required this.settings,
    required this.artworks,
    this.existingSceneIds = const {},
    this.visualReference,
  });
  final StudioCubit cubit;
  final ProjectSettings settings;
  final ArtworkStore artworks;
  final Set<String> existingSceneIds;
  final String? visualReference;
  @override
  State<StudioDialog> createState() => _StudioDialogState();
}

class _StudioDialogState extends State<StudioDialog> {
  final script = TextEditingController(),
      brief = TextEditingController(),
      revision = TextEditingController(),
      librarySearch = TextEditingController();
  Timer? _saveTimer;
  bool _initialized = false;
  int _page = 0;
  StudioCubit get cubit => widget.cubit;
  @override
  void initState() {
    super.initState();
    if (!cubit.state.loaded) unawaited(cubit.load());
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    script.dispose();
    brief.dispose();
    revision.dispose();
    librarySearch.dispose();
    super.dispose();
  }

  void _inputChanged(String _) {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 700), () {
      if (!cubit.state.busy && cubit.state.loaded) {
        unawaited(cubit.saveInput(script.text, brief.text));
      }
    });
  }

  Future<void> _chooseFont(
    StudioTextRole role, {
    StudioTextLanguage? language,
  }) async {
    _saveTimer?.cancel();
    await cubit.saveInput(script.text, brief.text);
    if (!mounted) return;
    try {
      final selected = await pickAppTextFont(
        context,
        importFont: () => pickBytes(['ttf', 'otf']),
      );
      if (selected == null || !mounted) return;
      final font = StudioTextFont(name: selected.$1, data: selected.$2);
      await cubit.setTextFont(role, font, language: language);
    } catch (_) {
      if (mounted) {
        AppFeedback.show(
          context,
          context.l10n.unableOpenFontFile,
          kind: FeedbackKind.error,
        );
      }
    }
  }

  Future<void> _setLanguageMode(StudioTextRole role, bool enabled) async {
    _saveTimer?.cancel();
    await cubit.saveInput(script.text, brief.text);
    if (mounted) await cubit.setTextLanguageMode(role, enabled);
  }

  Future<void> _changeStyle(String value) async {
    _saveTimer?.cancel();
    await cubit.saveInput(script.text, brief.text);
    if (mounted) await cubit.setDrawingStyle(value);
  }

  Future<void> _selectProfile(Future<DesignProfile?> Function() choose) async {
    _saveTimer?.cancel();
    await cubit.saveInput(script.text, brief.text);
    if (!mounted) return;
    final snapshot = cubit.state.document;
    final profile = await choose();
    if (!mounted || profile == null || cubit.state.document != snapshot) {
      return;
    }
    await cubit.setProfile(profile);
  }

  Future<void> _close() async {
    if (cubit.state.busy) return;
    _saveTimer?.cancel();
    if (cubit.state.loaded) await cubit.saveInput(script.text, brief.text);
    if (mounted && cubit.state.message.isEmpty) {
      Navigator.pop(context);
    } else if (mounted && !cubit.state.loaded) {
      Navigator.pop(context);
    }
  }

  Future<void> _plan() async {
    _saveTimer?.cancel();
    final doc = cubit.state.document;
    if (doc.scenes.isNotEmpty &&
        (doc.script != script.text.trim() ||
            doc.brief != brief.text.trim() ||
            doc.design.style != doc.plannedStyle)) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AppDialog.alert(
          title: AppText(context.l10n.replaceDraftPlan),
          content: AppText(
            context
                .l10n
                .newPlanReplacesDraftScenesAfterSuccessfulGenerationApprovedLibraryDrawingsProject,
          ),
          actions: [
            AppButton.text(
              onPressed: () => Navigator.pop(context, false),
              child: AppText(context.l10n.cancel),
            ),
            AppButton.primary(
              onPressed: () => Navigator.pop(context, true),
              child: AppText(context.l10n.createNewPlan),
            ),
          ],
        ),
      );
      if (!mounted || yes != true) return;
    }
    await cubit.plan(script.text, brief.text);
    if (mounted && cubit.state.document.scenes.isNotEmpty) {
      setState(() => _page = 1);
    }
  }

  Future<void> _chooseAsset(int index) async {
    final scene = cubit.state.scene;
    if (scene == null) return;
    final values = cubit.assetChoicesFor(scene.elements[index]);
    final result = await _chooseApprovedDrawing(context, values);
    if (!mounted || result == null || !identical(scene, cubit.state.scene)) {
      return;
    }
    await cubit.useAsset(index, result);
  }

  Future<void> _redraw(int index) async {
    final scene = cubit.state.scene;
    if (scene == null) return;
    final instruction = await _requestDrawingChange(context);
    if (!mounted || !identical(scene, cubit.state.scene)) return;
    if (instruction != null && instruction.trim().isNotEmpty) {
      await cubit.redrawElement(index, instruction);
    }
  }

  Future<void> _openReference(BuildContext context, StudioState state) async {
    try {
      final scenes = await openReferenceStudio(
        context,
        projectId: cubit.projectId,
        planner: cubit.ai,
        model: state.model,
        canvas: widget.settings.size,
        artworks: cubit.artworks,
        initialReference: widget.visualReference,
        initialProfile: state.document.profile,
      );
      if (scenes != null && context.mounted) {
        Navigator.pop(
          context,
          scenes
              .where(
                (scene) =>
                    scene.sourceJson[referenceRepairKey] == true ||
                    !widget.existingSceneIds.contains(scene.id),
              )
              .toList(),
        );
      }
    } catch (_) {
      if (context.mounted) {
        AppFeedback.show(
          context,
          context.l10n.unableOpenVisualReferenceStudioProjectUnchanged,
          kind: FeedbackKind.error,
        );
      }
    }
  }

  Future<void> _addApproved(BuildContext context) async {
    _saveTimer?.cancel();
    await cubit.saveInput(script.text, brief.text);
    if (context.mounted && cubit.state.message.isEmpty) {
      Navigator.pop(
        context,
        cubit
            .approvedScenes()
            .where((scene) => !widget.existingSceneIds.contains(scene.id))
            .toList(),
      );
    }
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<StudioCubit, StudioState>(
    bloc: cubit,
    builder: (context, s) {
      if (s.loaded && !_initialized) {
        script.text = s.document.inputScript;
        brief.text = s.document.inputBrief;
        _initialized = true;
      }
      final scene = s.scene;
      final pending = s.document.approved.difference(widget.existingSceneIds);
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_close());
        },
        child: AppDialog.fullscreen(
          child: Scaffold(
            appBar: AppBar(
              automaticallyImplyLeading: false,
              title: AppText(context.l10n.scriptStudio),
              actions: [
                if (!kIsWeb)
                  AppButton.textIcon(
                    onPressed: s.busy || !s.loaded
                        ? null
                        : () => _openReference(context, s),
                    icon: const Icon(Icons.palette_outlined),
                    label: AppText(context.l10n.visualReferenceStudio),
                  ),
                AppIconButton(
                  tooltip: context.l10n.close,
                  onPressed: s.busy ? null : _close,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            body: Column(
              children: [
                if (s.busy) const AppLinearProgressIndicator(),
                StudioConnectionBar(state: s, cubit: cubit),
                if (s.message.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Semantics(
                      liveRegion: true,
                      child: AppText(context.localizeMessage(s.message)),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final item in [
                        (0, context.l10n.script),
                        (1, context.l10n.scenesPreview),
                        (2, context.l10n.approvedLibrary),
                      ])
                        ChoiceChip(
                          label: AppText(item.$2),
                          selected: _page == item.$1,
                          onSelected: (_) => setState(() => _page = item.$1),
                        ),
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: !s.loaded
                      ? Center(
                          child: s.busy
                              ? const AppProgressIndicator()
                              : AppButton.primary(
                                  onPressed: cubit.load,
                                  child: AppText(
                                    context.l10n.retryLoadingDrafts,
                                  ),
                                ),
                        )
                      : switch (_page) {
                          0 => _StudioScriptForm(
                            state: s,
                            script: script,
                            brief: brief,
                            onChanged: _inputChanged,
                            onPlan: _plan,
                            controls: StudioDesignControls(
                              document: s.document,
                              busy: s.busy,
                              onChooseFont: _chooseFont,
                              onLanguageModeChanged: _setLanguageMode,
                              onStyleChanged: _changeStyle,
                              onSelectProfile: _selectProfile,
                              onClearProfile: () => cubit.setProfile(null),
                            ),
                          ),
                          1 =>
                            scene == null
                                ? Center(
                                    child: AppText(
                                      context.l10n.startScriptPlanScenes,
                                    ),
                                  )
                                : StudioSceneReview(
                                    state: s,
                                    scene: scene,
                                    cubit: cubit,
                                    settings: widget.settings,
                                    artworks: widget.artworks,
                                    revision: revision,
                                    onChoose: _chooseAsset,
                                    onRedraw: _redraw,
                                  ),
                          _ => StudioApprovedLibrary(
                            assets: cubit.availableAssets,
                            style: s.document.drawingStyle,
                            busy: s.busy,
                            libraryEmpty: s.library.isEmpty,
                            onOpenLibrary: cubit.openLibrary,
                            search: librarySearch,
                          ),
                        },
                ),
                const Divider(height: 1),
                _StudioApprovalBar(
                  count: s.document.approved.length,
                  onAdd: s.busy || pending.isEmpty
                      ? null
                      : () => _addApproved(context),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
