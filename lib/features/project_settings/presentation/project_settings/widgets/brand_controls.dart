import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';

class BrandControls extends StatelessWidget {
  const BrandControls({
    super.key,
    required this.settings,
    required this.onChanged,
  });
  final ProjectSettings settings;
  final ValueChanged<ProjectSettings> onChanged;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: const LText(AppString.showMyLogoSnapshots),
        subtitle: const LText(
          AppString.appliesSavedSnapshotsOnlyVideosDoNotIncludePersonalLogo,
        ),
        value: settings.showBrand,
        onChanged: (value) => onChanged(settings.copyWith(showBrand: value)),
      ),
      if (settings.showBrand) ...[
        DropdownButton<String>(
          value: settings.brandCorner,
          items: [
            for (final entry in const {
              'bottomRight': 'Bottom right',
              'bottomLeft': 'Bottom left',
              'topRight': 'Top right',
              'topLeft': 'Top left',
            }.entries)
              DropdownMenuItem(
                value: entry.key,
                child: LText.message(entry.value),
              ),
          ],
          onChanged: (value) {
            if (value != null) onChanged(settings.copyWith(brandCorner: value));
          },
        ),
      ],
    ],
  );
}
