import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/drawing_stroke.dart';
import '../../../domain/drawing_tool_catalog.dart';
import 'drawing_preset_tile.dart';

class DrawingPresetGrid extends StatelessWidget {
  const DrawingPresetGrid({
    super.key,
    required this.category,
    required this.showFavorites,
    required this.favorites,
    required this.selected,
    required this.onSelected,
    required this.onToggle,
    required this.onBrowse,
  });
  final DoodleCategory category;
  final bool showFavorites;
  final Set<DrawingTool> favorites;
  final DoodlePreset? selected;
  final ValueChanged<DrawingTool> onSelected, onToggle;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final presets = showFavorites
        ? DrawingToolCatalog.presets
              .where((p) => favorites.contains(p.tool))
              .toList()
        : DrawingToolCatalog.inCategory(category);
    if (presets.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.star_border, size: 32, color: colors.onSurfaceVariant),
              const SizedBox(height: 12),
              AppText(
                context.l10n.starShapeFindItHere,
                textAlign: TextAlign.center,
              ),
              AppButton.text(
                onPressed: onBrowse,
                child: AppText(context.l10n.browseShapes),
              ),
            ],
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => GridView.builder(
        primary: false,
        key: ValueKey(
          'doodle-grid-${showFavorites ? 'favorites' : category.name}',
        ),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: constraints.maxWidth >= 320 ? 3 : 2,
          mainAxisExtent: 105,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
        ),
        itemCount: presets.length,
        itemBuilder: (context, index) {
          final preset = presets[index];

          return DrawingPresetTile(
            preset: preset,
            selected: selected?.tool == preset.tool,
            favorite: favorites.contains(preset.tool),
            onSelected: onSelected,
            onToggle: onToggle,
          );
        },
      ),
    );
  }
}
