import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/drawing_stroke.dart';
import '../../../domain/drawing_tool_catalog.dart';
import 'drawing_preset_preview.dart';

class DrawingPresetTile extends StatelessWidget {
  const DrawingPresetTile({
    super.key,
    required this.preset,
    required this.selected,
    required this.favorite,
    required this.onSelected,
    required this.onToggle,
  });
  final DoodlePreset preset;
  final bool selected, favorite;
  final ValueChanged<DrawingTool> onSelected, onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final label = context.localizeMessage(preset.label);
    return Stack(
      children: [
        Positioned.fill(
          child: Semantics(
            selected: selected,
            child: Tooltip(
              message: label,
              child: AppButton.secondary(
                key: ValueKey('doodle-preset-${preset.tool.name}'),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.standard,
                  padding: const EdgeInsets.all(8),
                  backgroundColor: selected
                      ? colors.primaryContainer
                      : colors.surfaceContainerLow,
                  foregroundColor: selected
                      ? colors.onPrimaryContainer
                      : colors.onSurface,
                  side: BorderSide(
                    color: selected ? colors.primary : colors.outlineVariant,
                    width: selected ? 1.5 : 1,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  MenuController.maybeOf(context)?.close();
                  onSelected(preset.tool);
                },
                child: Column(
                  children: [
                    Expanded(
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: DrawingPresetPreview(
                                tool: preset.tool,
                                color: selected
                                    ? colors.onPrimaryContainer
                                    : colors.onSurface,
                              ),
                            ),
                          ),
                          if (selected)
                            Align(
                              alignment: AlignmentDirectional.topStart,
                              child: Icon(
                                Icons.check_circle,
                                color: colors.primary,
                                size: 14,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    AppText(
                      label,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        letterSpacing: 0,
                        fontSize: 11,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        PositionedDirectional(
          top: 2,
          end: 2,
          child: AppIconButton(
            key: ValueKey('doodle-favorite-${preset.tool.name}'),
            isSelected: favorite,
            tooltip: (favorite
                ? context.l10n.removeFavorites
                : context.l10n.addFavorites),
            icon: Icon(favorite ? Icons.star : Icons.star_border, size: 18),
            color: favorite ? colors.primary : colors.onSurfaceVariant,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 32, height: 32),
            onPressed: () => onToggle(preset.tool),
          ),
        ),
      ],
    );
  }
}
