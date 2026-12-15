import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../domain/sessions/drawing_favorites_cubit.dart';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'drawing_preset_grid.dart';
import '../../../domain/drawing_stroke.dart';
import '../../../domain/drawing_tool_catalog.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class DrawingPresetPanel extends StatefulWidget {
  const DrawingPresetPanel({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.favorites,
  });
  final DrawingFavoritesCubit favorites;
  final DoodlePreset? selected;
  final ValueChanged<DrawingTool> onSelected;
  @override
  State<DrawingPresetPanel> createState() => _PresetPanelState();
}

class _PresetPanelState extends State<DrawingPresetPanel> {
  late DoodleCategory category;
  bool showFavorites = false;
  @override
  void initState() {
    super.initState();
    category = widget.selected?.category ?? DoodleCategory.underlines;
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<DrawingFavoritesCubit, DrawingFavoritesState>(
        bloc: widget.favorites,
        builder: (context, favorites) => panel(context, favorites),
      );

  Widget panel(BuildContext context, DrawingFavoritesState favorites) {
    final colors = Theme.of(context).colorScheme;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            MenuController.maybeOf(context)?.close(),
      },
      child: Focus(
        autofocus: true,
        child: FocusTraversalGroup(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.draw_outlined, color: colors.primary, size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: AppText.title(context.l10n.doodleLibrary)),
                    AppIconButton(
                      tooltip: context.l10n.close,
                      icon: const Icon(Icons.close, size: 18),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => MenuController.maybeOf(context)?.close(),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 440;
                      final grid = DrawingPresetGrid(
                        category: category,
                        showFavorites: showFavorites,
                        favorites: favorites.tools,
                        selected: widget.selected,
                        onSelected: widget.onSelected,
                        onToggle: widget.favorites.toggle,
                        onBrowse: () => setState(() => showFavorites = false),
                      );
                      return wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 148,
                                  child: ListView(
                                    primary: false,
                                    children: [
                                      _favoritesButton(
                                        context,
                                        favorites,
                                        wide: true,
                                      ),
                                      for (final value in DoodleCategory.values)
                                        _categoryButton(context, value),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                VerticalDivider(
                                  width: 1,
                                  color: colors.outlineVariant,
                                ),
                                const SizedBox(width: 16),
                                Expanded(child: grid),
                              ],
                            )
                          : Column(
                              children: [
                                SizedBox(
                                  height: 42,
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: [
                                        _favoritesButton(
                                          context,
                                          favorites,
                                          wide: false,
                                        ),
                                        const SizedBox(width: 6),
                                        for (final value
                                            in DoodleCategory.values)
                                          Padding(
                                            padding:
                                                const EdgeInsetsDirectional.only(
                                                  end: 6,
                                                ),
                                            child: ChoiceChip(
                                              label: AppText(
                                                context.localizeMessage(
                                                  value.label,
                                                ),
                                              ),
                                              selected:
                                                  !showFavorites &&
                                                  category == value,
                                              onSelected: (_) =>
                                                  selectCategory(value),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Expanded(child: grid),
                              ],
                            );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.open_with,
                      size: 16,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: AppText(
                        context.l10n.chooseShapeThenDragOnCanvas,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void selectCategory(DoodleCategory value) => setState(() {
    category = value;
    showFavorites = false;
  });

  Widget _favoritesButton(
    BuildContext context,
    DrawingFavoritesState favorites, {
    required bool wide,
  }) {
    final label = '${context.l10n.favorites} (${favorites.tools.length})';
    final icon = favorites.saveFailed ? Icons.error_outline : Icons.star_border;
    void select() => setState(() => showFavorites = true);
    if (!wide) {
      return Tooltip(
        message: favorites.saveFailed
            ? context.l10n.couldNotSaveFavoritesTryAgain
            : context.l10n.favorites,
        child: ChoiceChip(
          key: const ValueKey('doodle-category-favorites'),
          avatar: Icon(icon, size: 18),
          label: AppText(label),
          selected: showFavorites,
          onSelected: (_) => select(),
        ),
      );
    }
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Tooltip(
        message: favorites.saveFailed
            ? context.l10n.couldNotSaveFavoritesTryAgain
            : context.l10n.favorites,
        child: AppButton.text(
          key: const ValueKey('doodle-category-favorites'),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            foregroundColor: showFavorites
                ? colors.onPrimaryContainer
                : colors.onSurfaceVariant,
            backgroundColor: showFavorites
                ? colors.primaryContainer
                : Colors.transparent,
          ),
          onPressed: select,
          child: Row(
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 8),
              Expanded(child: AppText(label)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _categoryButton(BuildContext context, DoodleCategory value) {
    final colors = Theme.of(context).colorScheme;
    final active = !showFavorites && category == value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: AppButton.text(
        key: ValueKey('doodle-category-${value.name}'),
        style: TextButton.styleFrom(
          foregroundColor: active
              ? colors.onPrimaryContainer
              : colors.onSurfaceVariant,
          backgroundColor: active
              ? colors.primaryContainer
              : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onPressed: () => selectCategory(value),
        child: Row(
          children: [
            Icon(_categoryIcon(value), size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: AppText(context.localizeMessage(value.label), maxLines: 2),
            ),
          ],
        ),
      ),
    );
  }
}

IconData _categoryIcon(DoodleCategory category) => switch (category) {
  DoodleCategory.underlines => Icons.format_underlined,
  DoodleCategory.arrows => Icons.north_east,
  DoodleCategory.frames => Icons.crop_free,
  DoodleCategory.accents => Icons.auto_awesome_outlined,
  DoodleCategory.shading => Icons.texture,
};
