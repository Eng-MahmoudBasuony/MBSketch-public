import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../theme/preset_color_tokens.dart';
import 'preset_color_swatch.dart';

/// Shared document ink choices. These are intentional project colors, not UI
/// theme colors. Preserve existing swatch geometry, tooltips and keyboard input.
class ProjectInkPalette extends StatelessWidget {
  const ProjectInkPalette({
    super.key,
    required this.selected,
    required this.onChanged,
    this.includeGraphite = false,
  });
  final int selected;
  final ValueChanged<int> onChanged;
  final bool includeGraphite;
  static const colors = [
    0xff000000,
    0xffffffff,
    0xffe53935,
    0xff1e88e5,
    0xff43a047,
    0xfffb8c00,
    0xff8e24aa,
    0xff6d4c41,
  ];
  static const graphite = 0xff555555;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: PresetColorTokens.gap,
    children: [
      for (final color in [
        colors.first,
        if (includeGraphite) graphite,
        ...colors.skip(1),
      ])
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Tooltip(
            message: color == graphite
                ? context.tr('Graphite pencil')
                : '#${color.toRadixString(16).substring(2).toUpperCase()}',
            child: PresetColorSwatch.project(
              color: color,
              selected: selected == color,
              onTap: () => onChanged(color),
            ),
          ),
        ),
    ],
  );
}
