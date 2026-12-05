import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../domain/project_settings_draft.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class ProjectSettingsNavigation extends StatelessWidget {
  const ProjectSettingsNavigation({
    super.key,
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
