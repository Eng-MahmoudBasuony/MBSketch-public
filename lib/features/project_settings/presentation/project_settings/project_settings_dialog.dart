import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../editor/application/editor_cubit.dart';
import '../../../../core/rendering/renderer.dart';
import '../../../../core/rendering/parchment_background.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../project_files/data/project_store.dart';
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

Future<void> showProjectSettingsDialog(
  BuildContext context, {
  required EditorCubit editor,
  required FilePickerMemory picker,
}) async {
  final cubit = ProjectSettingsCubit(editor);
  final route = DialogRoute<void>(
    context: context,
    builder: (_) => ProjectSettingsDialog(cubit: cubit, picker: picker),
  );
  try {
    await Navigator.of(context).push(route);
    await route.completed;
  } finally {
    await cubit.close();
  }
}

class ProjectSettingsDialog extends StatefulWidget {
  const ProjectSettingsDialog({
    super.key,
    required this.cubit,
    required this.picker,
  });
  final ProjectSettingsCubit cubit;
  final FilePickerMemory picker;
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

  Future<void> customHand() async {
    final file = await pickBytes(
      ['png'],
      memory: widget.picker,
      location: PickerLocation.image,
    );
    if (!mounted || file == null) return;
    widget.cubit.settings(
      widget.cubit.state.settings.copyWith(customHand: base64Encode(file.$2)),
    );
  }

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
                  _SectionNavigation(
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
                    child: _SectionNavigation(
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

class _SectionNavigation extends StatelessWidget {
  const _SectionNavigation({
    required this.selected,
    required this.onSelect,
    this.horizontal = false,
  });
  final ProjectSettingsSection selected;
  final ValueChanged<ProjectSettingsSection> onSelect;
  final bool horizontal;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final items = [
      (
        ProjectSettingsSection.video,
        'Video and board',
        Icons.videocam_outlined,
      ),
      (ProjectSettingsSection.drawing, 'Drawing and pen', Icons.edit_outlined),
      (
        ProjectSettingsSection.audio,
        'Editing & audio',
        Icons.music_note_outlined,
      ),
      (ProjectSettingsSection.brand, 'Watermark', Icons.water_drop_outlined),
    ];
    final widgets = [
      for (final (section, label, icon) in items)
        Padding(
          padding: EdgeInsets.only(bottom: horizontal ? 0 : 8),
          child: Semantics(
            selected: selected == section,
            child: AppButton.textIcon(
              onPressed: () => onSelect(section),
              icon: Icon(icon, size: 24),
              label: AppText(context.localizeMessage(label)),
              style: TextButton.styleFrom(
                alignment: AlignmentDirectional.centerStart,
                foregroundColor: selected == section
                    ? colors.primary
                    : colors.onSurface,
                backgroundColor: selected == section
                    ? colors.primary.withValues(alpha: .17)
                    : null,
                minimumSize: Size(horizontal ? 0 : double.infinity, 66),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
          ),
        ),
    ];
    return horizontal
        ? SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(8),
            child: Row(children: widgets),
          )
        : Column(children: widgets);
  }
}
