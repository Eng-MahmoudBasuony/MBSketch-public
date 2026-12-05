import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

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
        title: AppText(context.l10n.showMyLogoSnapshots),
        subtitle: AppText(
          context.l10n.appliesSavedSnapshotsOnlyVideosDoNotIncludePersonalLogo,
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
                child: AppText(context.localizeMessage(entry.value)),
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
