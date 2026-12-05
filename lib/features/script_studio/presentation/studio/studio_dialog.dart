import '../../data/studio_ai.dart';
import '../../../design_system/presentation/feedback/app_feedback.dart';
import '../../../reference_studio/domain/reference_scene_repair.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../../reference_studio/presentation/reference_editor/reference_dialog.dart';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../project_files/data/project_store.dart';
import '../../../text_editing/presentation/text_editor/text_editor_dialog.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../l10n/app_strings.dart';
import '../../application/studio_cubit.dart';
import '../../domain/studio_document.dart';
import '../../data/studio_repository.dart';
import '../../data/studio_preferences.dart';
import 'widgets/studio_preview.dart';
import '../../../design_profiles/presentation/profiles/widgets/design_profile_picker.dart';
import '../../../design_profiles/domain/project_design_profiles.dart';
import '../../../design_profiles/domain/design_profile.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_text.dart';

Future<List<Scene>?> openScriptStudio(
  BuildContext context,
  DoodleProject project,
  ArtworkStore artworks, {
  bool startWithReference = false,
}) async {
  final initialProfile = project.scenes
      .map((s) => sceneDesignProfile(project, s))
      .whereType<DesignProfile>()
      .firstOrNull;
  final repository = await createStudioRepository();
  final ai = await createStudioAi();
  final cubit = StudioCubit(
    preferences: PreferencesStudioStore(),
    repository: repository,
    ai: ai,
    initialProfile: initialProfile,
    projectId: project.id,
    size: project.settings.size,
    artworks: artworks,
  );
  if (!context.mounted) {
    await cubit.close();
    return null;
  }
  Future<List<Scene>?> showScript() => showDialog<List<Scene>>(
    context: context,
    barrierDismissible: false,
    builder: (_) => StudioDialog(
      cubit: cubit,
      settings: project.settings,
      artworks: artworks,
      existingSceneIds: project.scenes.map((s) => s.id).toSet(),
      visualReference: project.scenes
          .map((s) => s.sourceJson['FlutterVisualReference'])
          .whereType<String>()
          .firstOrNull,
    ),
  );
  try {
    if (!startWithReference) return await showScript();
    await cubit.load();
    if (!context.mounted) return null;
    return await openReferenceStudio(
      context,
      projectId: project.id,
      planner: ai,
      model: cubit.state.model,
      modelProvider: () => cubit.state.model,
      canvas: project.settings.size,
      artworks: artworks,
      initialProfile: initialProfile,
      initialReference: project.scenes
          .map((s) => s.sourceJson['FlutterVisualReference'])
          .whereType<String>()
          .firstOrNull,
      onOpenScriptStudio: showScript,
    );
  } finally {
    await cubit.close();
  }
}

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

  Future<void> _chooseFont(bool title, {bool? arabic}) async {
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
      final design = cubit.state.document.design;
      if (arabic == null) {
        await cubit.setDesign(
          title
              ? design.copyWith(titleFont: font)
              : design.copyWith(bodyFont: font),
        );
      } else {
        final pair = title ? design.titleLanguages : design.bodyLanguages;
        final updated = pair.copyWith(
          arabic: arabic ? font : null,
          english: arabic ? null : font,
        );
        await cubit.setDesign(
          title
              ? design.copyWith(titleLanguages: updated)
              : design.copyWith(bodyLanguages: updated),
        );
      }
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

  Widget _fontControls(StudioState s, bool title) {
    final design = s.document.design;
    final pair = title ? design.titleLanguages : design.bodyLanguages;
    final common = title ? design.titleFont : design.bodyFont;
    final id = title ? 'title' : 'body';
    String name(StudioTextFont font) =>
        font.automatic ? context.l10n.automaticByTextLanguage : font.name;
    Widget choose(
      StudioTextFont font, {
      bool? arabic,
    }) => AppButton.secondaryIcon(
      key: ValueKey(
        'studio-$id-${arabic == null
            ? 'font'
            : arabic
            ? 'arabic-font'
            : 'english-font'}',
      ),
      onPressed: s.busy ? null : () => _chooseFont(title, arabic: arabic),
      icon: Icon(
        arabic == null ? Icons.font_download_outlined : Icons.translate,
      ),
      label: AppText(
        '${(arabic == null ? ((title ? context.l10n.titleFont : context.l10n.bodyFont)) : (arabic ? context.l10n.arabicFont : context.l10n.englishFont))}: ${name(font)}',
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AppText(
              (title ? context.l10n.titleFont : context.l10n.bodyFont),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            DropdownButton<bool>(
              key: ValueKey('studio-$id-language-mode'),
              value: pair.enabled,
              items: [
                DropdownMenuItem(
                  value: false,
                  child: AppText(context.l10n.oneFontBothLanguages),
                ),
                DropdownMenuItem(
                  value: true,
                  child: AppText(context.l10n.separateArabicEnglishFonts),
                ),
              ],
              onChanged: s.busy
                  ? null
                  : (value) async {
                      if (value == null) return;
                      _saveTimer?.cancel();
                      await cubit.saveInput(script.text, brief.text);
                      final current = cubit.state.document.design;
                      final updated =
                          (title
                                  ? current.titleLanguages
                                  : current.bodyLanguages)
                              .copyWith(enabled: value);
                      await cubit.setDesign(
                        title
                            ? current.copyWith(titleLanguages: updated)
                            : current.copyWith(bodyLanguages: updated),
                      );
                    },
            ),
          ],
        ),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            if (!pair.enabled) choose(common),
            if (pair.enabled) ...[
              choose(pair.arabic, arabic: true),
              choose(pair.english, arabic: false),
            ],
          ],
        ),
        if (pair.enabled)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: AppText(
              context.l10n.mixedTextUsesEachLanguageFontWithinSameEditableText,
            ),
          ),
      ],
    );
  }

  Widget _designControls(StudioState s) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText.title(context.l10n.textDrawingStyle),
            const SizedBox(height: 8),
            _fontControls(s, true),
            const Divider(),
            _fontControls(s, false),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<String>(
                  key: const ValueKey('studio-style'),
                  value: s.document.design.style,
                  items: [
                    DropdownMenuItem(
                      value: classicStudioStyle,
                      child: AppText(context.l10n.classicLineArt),
                    ),
                    DropdownMenuItem(
                      value: sketchStudioStyle,
                      child: AppText(context.l10n.coloredSketchnote),
                    ),
                  ],
                  onChanged: s.busy
                      ? null
                      : (value) async {
                          if (value == null) return;
                          _saveTimer?.cancel();
                          await cubit.saveInput(script.text, brief.text);
                          await cubit.setDesign(
                            cubit.state.document.design.copyWith(style: value),
                          );
                        },
                ),
              ],
            ),
            const SizedBox(height: 8),
            AppText(
              context
                  .l10n
                  .fontsAffectEditableTextOnlyDrawingsKeepTheirOwnShapesColors,
            ),
            if (s.document.design.style == sketchStudioStyle)
              AppText(
                context
                    .l10n
                    .cleanBoardConnectedVisualIdeasDarkInkRestrainedPastelFillsReviewEvery,
              ),
            const SizedBox(height: 8),
            DesignProfilePicker(
              profile: s.document.profile,
              design: s.document.design,
              enabled: !s.busy,
              onClear: () => cubit.setProfile(null),
              onSelect: (choose) async {
                _saveTimer?.cancel();
                await cubit.saveInput(script.text, brief.text);
                if (!mounted) return;
                final snapshot = cubit.state.document;
                final profile = await choose();
                if (!mounted ||
                    profile == null ||
                    cubit.state.document != snapshot) {
                  return;
                }
                await cubit.setProfile(profile);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _compositionReview(StudioState state, StudioScene scene) {
    final issues = studioCompositionWarnings(scene);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(
              context.l10n.compositionReview,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            DropdownButton<String>(
              key: const ValueKey('studio-scene-layout'),
              isExpanded: true,
              value: scene.layout,
              items: [
                for (final layout in studioLayouts)
                  DropdownMenuItem(
                    value: layout,
                    child: AppText(switch (layout) {
                      'hub' => context.l10n.centralIdeaBranches,
                      'process' => context.l10n.sequentialSteps,
                      'comparison' => context.l10n.twoColumnComparison,
                      _ => context.l10n.customLayout,
                    }),
                  ),
              ],
              onChanged:
                  state.busy ||
                      scene.elements.where((e) => !e.isText).length > 7
                  ? null
                  : (value) {
                      if (value != null) cubit.setSceneLayout(value);
                    },
            ),
            AppText(
              context
                  .l10n
                  .checkFocalIdeaReadableCaptionsMeaningfulConnectionsBeforeApproval,
            ),
            for (final issue in issues)
              AppText('• ${context.localizeMessage(issue)}'),
            AppButton.textIcon(
              key: const ValueKey('studio-improve-composition'),
              onPressed: state.busy
                  ? null
                  : () => cubit.reviseScene(
                      'Improve this complete board composition while preserving narration, language and meaning. '
                      'Use a coherent hub, process or comparison layout if appropriate. Preserve useful existing assets. '
                      'Define links between related drawings and attach captions using parent. '
                      'Fix these review findings: ${issues.join(' ')}. Do not invent facts or additional claims.',
                    ),
              icon: const Icon(Icons.auto_fix_high),
              label: AppText(context.l10n.improveComposition),
            ),
          ],
        ),
      ),
    );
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
      if (yes != true) return;
    }
    await cubit.plan(script.text, brief.text);
    if (mounted && cubit.state.document.scenes.isNotEmpty) {
      setState(() => _page = 1);
    }
  }

  Future<void> _chooseAsset(int index) async {
    final e = cubit.state.scene!.elements[index];
    final all = cubit.availableAssets
        .where((a) => a.style == cubit.state.document.drawingStyle)
        .toList();
    final ranked = searchAssets(
      all,
      e.query,
      limit: 12,
      style: cubit.state.document.drawingStyle,
    );
    final values = [...ranked, ...all.where((a) => !ranked.contains(a))];
    final result = await showDialog<StudioAsset>(
      context: context,
      builder: (context) => AppDialog.alert(
        title: AppText(context.l10n.chooseApprovedDrawing),
        content: SizedBox(
          width: 520,
          height: 420,
          child: values.isEmpty
              ? AppText(context.l10n.noApprovedDrawingsYet)
              : ListView.builder(
                  itemCount: values.length,
                  itemBuilder: (context, i) {
                    final a = values[i];
                    return ListTile(
                      leading: SizedBox(
                        width: 48,
                        height: 48,
                        child: AppImage.svgString(a.svg),
                      ),
                      title: AppText(
                        Localizations.localeOf(context).languageCode == 'ar'
                            ? a.element.nameAr
                            : a.element.name,
                      ),
                      subtitle: AppText(
                        context.localizeMessage(a.element.category),
                      ),
                      onTap: () => Navigator.pop(context, a),
                    );
                  },
                ),
        ),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.pop(context),
            child: AppText(context.l10n.close),
          ),
        ],
      ),
    );
    if (result != null) await cubit.useAsset(index, result);
  }

  Future<void> _redraw(int index) async {
    final input = TextEditingController();
    final instruction = await showDialog<String>(
      context: context,
      builder: (context) => AppDialog.alert(
        title: AppText(context.l10n.redrawElement),
        content: AppTextField(
          controller: input,
          maxLength: 1000,
          minLines: 2,
          maxLines: 5,
          decoration: InputDecoration(
            labelText: context.l10n.describeDrawingChange,
          ),
        ),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.pop(context),
            child: AppText(context.l10n.cancel),
          ),
          AppButton.primary(
            onPressed: () => Navigator.pop(context, input.text),
            child: AppText(context.l10n.generateRevisedDrawing),
          ),
        ],
      ),
    );
    input.dispose();
    if (instruction != null && instruction.trim().isNotEmpty) {
      await cubit.redrawElement(index, instruction);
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
                        : () async {
                            try {
                              final scenes = await openReferenceStudio(
                                context,
                                projectId: cubit.projectId,
                                planner: cubit.ai,
                                model: s.model,
                                canvas: widget.settings.size,
                                artworks: cubit.artworks,
                                initialReference: widget.visualReference,
                                initialProfile: s.document.profile,
                              );
                              if (scenes != null && context.mounted) {
                                Navigator.pop(
                                  context,
                                  scenes
                                      .where(
                                        (scene) =>
                                            scene.sourceJson[referenceRepairKey] ==
                                                true ||
                                            !widget.existingSceneIds.contains(
                                              scene.id,
                                            ),
                                      )
                                      .toList(),
                                );
                              }
                            } catch (_) {
                              if (context.mounted) {
                                AppFeedback.show(
                                  context,
                                  context
                                      .l10n
                                      .unableOpenVisualReferenceStudioProjectUnchanged,
                                  kind: FeedbackKind.error,
                                );
                              }
                            }
                          },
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
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .3,
                  ),
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          AppButton.secondaryIcon(
                            onPressed: s.busy || s.connecting
                                ? null
                                : cubit.connect,
                            icon: Icon(
                              s.connection.signedIn
                                  ? Icons.check_circle_outline
                                  : Icons.link,
                            ),
                            label: AppText(
                              (s.connection.signedIn
                                  ? context.l10n.refreshConnection
                                  : context.l10n.connectCodex),
                            ),
                          ),
                          if (!s.connection.signedIn)
                            AppButton.text(
                              onPressed:
                                  s.busy || s.loginPending || s.connecting
                                  ? null
                                  : cubit.login,
                              child: AppText(context.l10n.signChatGpt),
                            ),
                          if (s.connection.signedIn) ...[
                            AppText(
                              context.l10n.signedAs(
                                s.connection.email.isEmpty
                                    ? 'ChatGPT'
                                    : s.connection.email,
                              ),
                            ),
                            if (s.connection.plan.isNotEmpty)
                              AppText(context.l10n.plan(s.connection.plan)),
                            AppButton.text(
                              onPressed: s.busy ? null : cubit.logout,
                              child: AppText(context.l10n.signOut),
                            ),
                          ],
                          if (s.connection.models.isNotEmpty)
                            AppText(context.l10n.model),
                          if (s.connection.models.isNotEmpty)
                            DropdownButton<String>(
                              key: const ValueKey('studio-model'),
                              value: s.model,
                              items: [
                                for (final m in s.connection.models)
                                  DropdownMenuItem(value: m, child: AppText(m)),
                              ],
                              onChanged: s.busy
                                  ? null
                                  : (v) {
                                      if (v != null) cubit.selectModel(v);
                                    },
                            ),
                          if ((s.connection.efforts[s.model] ?? []).isNotEmpty)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppText(context.l10n.reasoningEffort),
                                const SizedBox(width: 8),
                                DropdownButton<String>(
                                  key: const ValueKey('studio-effort'),
                                  value: s.effort,
                                  items: [
                                    for (final effort
                                        in s.connection.efforts[s.model]!)
                                      DropdownMenuItem(
                                        value: effort,
                                        child: AppText(switch (effort) {
                                          'none' => context.l10n.effortNone,
                                          'minimal' =>
                                            context.l10n.effortMinimal,
                                          'low' => context.l10n.effortLow,
                                          'medium' => context.l10n.effortMedium,
                                          'high' => context.l10n.effortHigh,
                                          'xhigh' => context.l10n.effortXhigh,
                                          'max' => context.l10n.effortMax,
                                          'ultra' => context.l10n.effortUltra,
                                          _ => effort,
                                        }),
                                      ),
                                  ],
                                  onChanged: s.busy
                                      ? null
                                      : (value) {
                                          if (value != null) {
                                            cubit.selectEffort(value);
                                          }
                                        },
                                ),
                              ],
                            ),
                          AppText(
                            context.l10n.tokensSessionOut(
                              s.inputTokens,
                              s.outputTokens,
                            ),
                          ),
                          if (s.busy)
                            AppButton.textIcon(
                              onPressed: cubit.cancel,
                              icon: const Icon(Icons.stop),
                              label: AppText(context.l10n.stop),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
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
                        (0, 'Script'),
                        (1, 'Scenes and preview'),
                        (2, 'Approved library'),
                      ])
                        ChoiceChip(
                          label: AppText(context.localizeMessage(item.$2)),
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
                          0 => ListView(
                            padding: const EdgeInsets.all(24),
                            children: [
                              _designControls(s),
                              const SizedBox(height: 16),
                              AppText(
                                context
                                    .l10n
                                    .planFirstReuseApprovedDrawingsThenGenerateOnlyWhatMissing,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 12),
                              AppText(
                                context
                                    .l10n
                                    .codexReceivesScriptBriefMatchingLibraryDescriptionsWhenYouGenerateUsesChat,
                              ),
                              const SizedBox(height: 16),
                              AppTextField(
                                controller: script,
                                enabled: !s.busy,
                                minLines: 6,
                                maxLines: 14,
                                maxLength: 24000,
                                onChanged: _inputChanged,
                                decoration: InputDecoration(
                                  labelText: context.l10n.videoScript,
                                  alignLabelWithHint: true,
                                  border: const OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 12),
                              AppTextField(
                                controller: brief,
                                enabled: !s.busy,
                                minLines: 2,
                                maxLines: 4,
                                maxLength: 2000,
                                onChanged: _inputChanged,
                                decoration: InputDecoration(
                                  labelText: context
                                      .l10n
                                      .audienceStyleRecurringCharacters,
                                  border: const OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 12),
                              AppText(
                                (s.document.design.style == sketchStudioStyle
                                    ? context
                                          .l10n
                                          .coloredSketchnoteEditableTextSvgColorsAppearOnCompletion
                                    : context
                                          .l10n
                                          .whiteboardClassicEditableSvgDrawingsOriginalColorsAppearOnCompletion),
                              ),
                              const SizedBox(height: 16),
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: AppButton.primaryIcon(
                                  onPressed: s.busy ? null : _plan,
                                  icon: const Icon(Icons.auto_awesome_outlined),
                                  label: AppText(context.l10n.planScenes),
                                ),
                              ),
                            ],
                          ),
                          1 =>
                            scene == null
                                ? Center(
                                    child: AppText(
                                      context.l10n.startScriptPlanScenes,
                                    ),
                                  )
                                : LayoutBuilder(
                                    builder: (context, constraints) {
                                      final selector = SizedBox(
                                        width: constraints.maxWidth > 850
                                            ? 230
                                            : null,
                                        height: constraints.maxWidth > 850
                                            ? null
                                            : (constraints.maxHeight * .25)
                                                  .clamp(48.0, 130.0),
                                        child: ListView(
                                          children: [
                                            for (final entry
                                                in s.document.scenes.indexed)
                                              ListTile(
                                                selected:
                                                    s.selected == entry.$1,
                                                leading: Icon(
                                                  s.document.approved.contains(
                                                        entry.$2.id,
                                                      )
                                                      ? Icons.check_circle
                                                      : Icons.movie_outlined,
                                                ),
                                                title: AppText(
                                                  '${entry.$1 + 1}. ${entry.$2.title}',
                                                ),
                                                onTap: s.busy
                                                    ? null
                                                    : () => cubit.select(
                                                        entry.$1,
                                                      ),
                                              ),
                                          ],
                                        ),
                                      );
                                      final details = Expanded(
                                        child: ListView(
                                          padding: const EdgeInsets.all(20),
                                          children: [
                                            AppText(
                                              scene.title,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .headlineSmall,
                                            ),
                                            const SizedBox(height: 8),
                                            AppText(scene.narration),
                                            const SizedBox(height: 8),
                                            AppText.caption(scene.visual),
                                            const SizedBox(height: 16),
                                            _compositionReview(s, scene),
                                            if (s.document.ready(scene))
                                              StudioPreview(
                                                document: s.document,
                                                scene: scene,
                                                settings: widget.settings,
                                                artworks: widget.artworks,
                                              )
                                            else
                                              Card(
                                                child: Padding(
                                                  padding: const EdgeInsets.all(
                                                    24,
                                                  ),
                                                  child: AppText(
                                                    context
                                                        .l10n
                                                        .sceneHasMissingDrawingsGenerateThemChooseApprovedLibraryAssets,
                                                  ),
                                                ),
                                              ),
                                            Wrap(
                                              spacing: 8,
                                              runSpacing: 8,
                                              children: [
                                                AppButton.primaryIcon(
                                                  onPressed:
                                                      s.busy ||
                                                          s.document.ready(
                                                            scene,
                                                          )
                                                      ? null
                                                      : cubit.generateScene,
                                                  icon: const Icon(
                                                    Icons.draw_outlined,
                                                  ),
                                                  label: AppText(
                                                    context
                                                        .l10n
                                                        .generateMissingDrawings,
                                                  ),
                                                ),
                                                AppButton.secondaryIcon(
                                                  onPressed:
                                                      s.busy ||
                                                          !s.document.ready(
                                                            scene,
                                                          ) ||
                                                          s.document.approved
                                                              .contains(
                                                                scene.id,
                                                              )
                                                      ? null
                                                      : cubit.approveScene,
                                                  icon: const Icon(Icons.check),
                                                  label: AppText(
                                                    (s.document.approved
                                                            .contains(scene.id)
                                                        ? context.l10n.approved
                                                        : context
                                                              .l10n
                                                              .approveSceneSaveDrawings),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 12),
                                            for (final entry
                                                in scene.elements.indexed)
                                              ListTile(
                                                contentPadding: EdgeInsets.zero,
                                                leading: SizedBox(
                                                  width: 48,
                                                  height: 48,
                                                  child: entry.$2.isText
                                                      ? const Icon(
                                                          Icons.text_fields,
                                                        )
                                                      : s.document.assetFor(
                                                              entry.$2,
                                                            ) !=
                                                            null
                                                      ? AppImage.svgString(
                                                          s.document
                                                              .assetFor(
                                                                entry.$2,
                                                              )!
                                                              .svg,
                                                        )
                                                      : const Icon(
                                                          Icons.draw_outlined,
                                                        ),
                                                ),
                                                title: AppText(
                                                  Localizations.localeOf(
                                                            context,
                                                          ).languageCode ==
                                                          'ar'
                                                      ? entry.$2.nameAr
                                                      : entry.$2.name,
                                                ),
                                                subtitle: AppText(
                                                  (entry.$2.isText
                                                      ? context
                                                            .l10n
                                                            .editableText
                                                      : (s.library.any(
                                                              (a) =>
                                                                  a.id ==
                                                                  entry
                                                                      .$2
                                                                      .assetId,
                                                            )
                                                            ? context
                                                                  .l10n
                                                                  .reusedLibrary
                                                            : (s.document.assetFor(
                                                                        entry
                                                                            .$2,
                                                                      ) !=
                                                                      null
                                                                  ? context
                                                                        .l10n
                                                                        .draftDrawing
                                                                  : context
                                                                        .l10n
                                                                        .newDrawingNeeded))),
                                                ),
                                                trailing: entry.$2.isText
                                                    ? null
                                                    : Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          AppIconButton(
                                                            tooltip: context
                                                                .l10n
                                                                .chooseApprovedDrawing,
                                                            onPressed: s.busy
                                                                ? null
                                                                : () =>
                                                                      _chooseAsset(
                                                                        entry
                                                                            .$1,
                                                                      ),
                                                            icon: const Icon(
                                                              Icons
                                                                  .collections_bookmark_outlined,
                                                            ),
                                                          ),
                                                          AppIconButton(
                                                            tooltip: context
                                                                .l10n
                                                                .redrawElement,
                                                            onPressed: s.busy
                                                                ? null
                                                                : () => _redraw(
                                                                    entry.$1,
                                                                  ),
                                                            icon: const Icon(
                                                              Icons
                                                                  .edit_outlined,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                              ),
                                            const Divider(),
                                            AppTextField(
                                              controller: revision,
                                              enabled: !s.busy,
                                              maxLength: 1000,
                                              decoration: InputDecoration(
                                                labelText: context
                                                    .l10n
                                                    .describeChangeScene,
                                              ),
                                            ),
                                            Align(
                                              alignment: AlignmentDirectional
                                                  .centerStart,
                                              child: AppButton.textIcon(
                                                onPressed: s.busy
                                                    ? null
                                                    : () async {
                                                        await cubit.reviseScene(
                                                          revision.text,
                                                        );
                                                      },
                                                icon: const Icon(
                                                  Icons.edit_outlined,
                                                ),
                                                label: AppText(
                                                  context.l10n.reviseSceneOnly,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                      return constraints.maxWidth > 850
                                          ? Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                selector,
                                                const VerticalDivider(),
                                                details,
                                              ],
                                            )
                                          : Column(
                                              children: [
                                                selector,
                                                const Divider(),
                                                details,
                                              ],
                                            );
                                    },
                                  ),
                          _ => ListView(
                            padding: const EdgeInsets.all(24),
                            children: [
                              AppTextField(
                                controller: librarySearch,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText:
                                      context.l10n.searchNamesCategoriesTags,
                                  prefixIcon: const Icon(Icons.search),
                                ),
                              ),
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: AppButton.textIcon(
                                  onPressed: s.busy ? null : cubit.openLibrary,
                                  icon: const Icon(Icons.folder_open),
                                  label: AppText(
                                    context.l10n.openLibraryFolder,
                                  ),
                                ),
                              ),
                              if (s.library.isEmpty)
                                AppText(context.l10n.noApprovedDrawingsYet),
                              for (final a in searchAssets(
                                cubit.availableAssets,
                                librarySearch.text,
                                limit: 500,
                                style: s.document.drawingStyle,
                              ))
                                Card(
                                  child: ListTile(
                                    leading: SizedBox(
                                      width: 64,
                                      height: 64,
                                      child: AppImage.svgString(a.svg),
                                    ),
                                    title: AppText(
                                      Localizations.localeOf(context)
                                                  .languageCode ==
                                              'ar'
                                          ? a.element.nameAr
                                          : a.element.name,
                                    ),
                                    subtitle: AppText(
                                      '${a.model == 'built-in' ? context.l10n.builtIllustration : context.localizeMessage(a.element.category)} · ${a.element.tags.join('، ')}',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        },
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      AppText(
                        context.l10n.approvedSceneCount(
                          s.document.approved.length,
                        ),
                      ),
                      AppButton.primaryIcon(
                        onPressed: s.busy || pending.isEmpty
                            ? null
                            : () async {
                                _saveTimer?.cancel();
                                await cubit.saveInput(script.text, brief.text);
                                if (context.mounted &&
                                    cubit.state.message.isEmpty) {
                                  Navigator.pop(
                                    context,
                                    cubit
                                        .approvedScenes()
                                        .where(
                                          (scene) => !widget.existingSceneIds
                                              .contains(scene.id),
                                        )
                                        .toList(),
                                  );
                                }
                              },
                        icon: const Icon(Icons.add_to_photos_outlined),
                        label: AppText(context.l10n.addApprovedScenesProject),
                      ),
                    ],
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
