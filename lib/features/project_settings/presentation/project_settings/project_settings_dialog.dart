import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/rendering/renderer.dart';
import '../../../../core/rendering/parchment_background.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../../l10n/app_strings.dart';
import 'widgets/background_picker.dart';
import '../../../hand_settings/presentation/hand_picker/hand_gallery.dart';
import '../../../design_system/presentation/settings/settings_widgets.dart';
import '../../../design_system/presentation/layout/settings_workspace.dart';
import '../../../design_system/presentation/widgets/project_ink_palette.dart';
import 'project_settings_cubit.dart';
import '../../domain/project_settings_draft.dart';
import 'widgets/project_settings_preview.dart';
import 'widgets/project_video_form.dart';
import 'widgets/project_detail_forms.dart';
import 'project_music_draft.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import 'widgets/project_settings_navigation.dart';

export '../../project_settings_feature.dart' show showProjectSettingsDialog;

class ProjectSettingsDialog extends StatefulWidget {
  const ProjectSettingsDialog({
    super.key,
    required this.cubit,
    required this.picker,
    required this.selectCustomHand,
  });
  final ProjectSettingsCubit cubit;
  final FilePickerMemory picker;
  final Future<Uint8List?> Function() selectCustomHand;
  @override
  State<ProjectSettingsDialog> createState() => _ProjectSettingsDialogState();
}

class _ProjectSettingsDialogState extends State<ProjectSettingsDialog> {
  late final title = TextEditingController(text: widget.cubit.state.title);
  late final width = TextEditingController(text: widget.cubit.state.width);
  late final height = TextEditingController(text: widget.cubit.state.height);
  late final timecode = TextEditingController(
    text: widget.cubit.state.timecode,
  );
  late final plan = widget.cubit.editor.state.plan;
  late final sceneId = widget.cubit.editor.state.scene.id;
  late final renderer = DoodleRenderer(widget.cubit.editor.artworks);
  final scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    // The shared background provider is loaded once, never per
    // field edit. The editor owns artwork and its plan; this session borrows them.
    Future.wait([ParchmentBackground.ensureLoaded()]).then((_) {
      if (mounted) setState(() {});
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    title.dispose();
    width.dispose();
    height.dispose();
    timecode.dispose();
    scroll.dispose();
    super.dispose();
  }

  void sync(TextEditingController controller, String text) {
    if (controller.text != text) {
      controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  Future<void> backgrounds() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => BlocBuilder<ProjectSettingsCubit, ProjectSettingsDraft>(
        bloc: widget.cubit,
        builder: (ctx, draft) => SettingsDialog(
          title: AppText(ctx.l10n.drawingBackground),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 460,
              child: BackgroundPicker(
                settings: draft.settings,
                onChanged: (v) => widget.cubit.settings(
                  draft.settings.copyWith(boardBackground: v),
                ),
              ),
            ),
          ),
          actions: [
            AppButton.text(
              onPressed: () => Navigator.pop(ctx),
              child: AppText(ctx.l10n.done),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> pickHand() async {
    final value = await showDialog<int>(
      context: context,
      builder: (_) => HandGallery(
        selected: widget.cubit.state.settings.hand,
        customHand: widget.cubit.state.settings.customHand,
      ),
    );
    if (mounted && value != null) {
      widget.cubit.settings(widget.cubit.state.settings.copyWith(hand: value));
    }
  }

  Future<void> customHand() =>
      widget.cubit.importCustomHand(widget.selectCustomHand);

  Future<void> music() async {
    final value = await editProjectMusic(
      context,
      picker: widget.picker,
      original: widget.cubit.state.music,
    );
    if (mounted && value != null) widget.cubit.music(value.clip);
  }

  Widget inkColors(
    int selected,
    ValueChanged<int> change, {
    bool graphite = false,
  }) => ProjectInkPalette(
    selected: selected,
    onChanged: change,
    includeGraphite: graphite,
  );

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ProjectSettingsCubit, ProjectSettingsDraft>(
    bloc: widget.cubit,
    builder: (context, draft) {
      sync(title, draft.title);
      sync(width, draft.width);
      sync(height, draft.height);
      sync(timecode, draft.timecode);
      final colors = Theme.of(context).colorScheme;
      final form = switch (draft.section) {
        ProjectSettingsSection.video => ProjectVideoForm(
          cubit: widget.cubit,
          draft: draft,
          title: title,
          width: width,
          height: height,
          showBackgrounds: backgrounds,
          colorControls: inkColors(
            draft.settings.backgroundColor,
            (v) => widget.cubit.settings(
              draft.settings.copyWith(backgroundColor: v),
            ),
          ),
        ),
        ProjectSettingsSection.drawing => ProjectDrawingForm(
          cubit: widget.cubit,
          onPickHand: pickHand,
          onPickCustomHand: customHand,
          inkColors: inkColors(
            draft.settings.strokeColor,
            (v) =>
                widget.cubit.settings(draft.settings.copyWith(strokeColor: v)),
            graphite: true,
          ),
        ),
        ProjectSettingsSection.audio => ProjectEditingForm(
          cubit: widget.cubit,
          timecode: timecode,
          onMusic: music,
        ),
        ProjectSettingsSection.brand => ProjectBrandForm(cubit: widget.cubit),
      };
      final preview = ProjectSettingsPreview(
        project: widget.cubit.source,
        settings: draft.settings,
        plan: plan,
        renderer: renderer,
        sceneId: sceneId,
      );
      Widget content({bool includePreview = false}) => SingleChildScrollView(
        controller: scroll,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            form,
            if (includePreview) ...[const SizedBox(height: 24), preview],
          ],
        ),
      );
      return SettingsWorkspace(
        title: context.l10n.projectSettings,
        error: draft.error,
        subtitle: context.l10n.setUpVideoBoardAppearanceBeforeExport,
        onClose: () => Navigator.pop(context),
        onReset: widget.cubit.restoreDefaults,
        onSave: () {
          if (widget.cubit.apply()) Navigator.pop(context);
        },
        body: LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth < SettingsWorkspaceTokens.wideBreakpoint) {
              return Column(
                children: [
                  ProjectSettingsNavigation(
                    selected: draft.section,
                    onSelect: widget.cubit.select,
                    horizontal: true,
                  ),
                  const Divider(height: 1),
                  Expanded(child: content(includePreview: true)),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: box.maxWidth * .22,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 16,
                    ),
                    child: ProjectSettingsNavigation(
                      selected: draft.section,
                      onSelect: widget.cubit.select,
                    ),
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  color: colors.outlineVariant.withValues(alpha: .6),
                ),
                Expanded(child: content()),
                VerticalDivider(
                  width: 1,
                  color: colors.outlineVariant.withValues(alpha: .6),
                ),
                SizedBox(
                  width: box.maxWidth * .322,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: box.maxHeight - 36,
                      ),
                      child: preview,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
    },
  );
}
