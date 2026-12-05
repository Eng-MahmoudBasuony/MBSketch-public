import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../application/drawing_cubit.dart';
import '../../../application/drawing_favorites_cubit.dart';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'drawing_preset_preview.dart';
import '../../../domain/drawing_stroke.dart';
import '../../../domain/drawing_tool_catalog.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

IconData _categoryIcon(DoodleCategory category) => switch (category) {
  DoodleCategory.underlines => Icons.format_underlined,
  DoodleCategory.arrows => Icons.north_east,
  DoodleCategory.frames => Icons.crop_free,
  DoodleCategory.accents => Icons.auto_awesome_outlined,
  DoodleCategory.shading => Icons.texture,
};

/// Native anchored dismissal/edge handling keeps the picker beside its tool.
class DrawingPresetPicker extends StatefulWidget {
  const DrawingPresetPicker({
    super.key,
    required this.cubit,
    required this.state,
  });
  final DrawingCubit cubit;
  final DrawingState state;
  @override
  State<DrawingPresetPicker> createState() => _DrawingPresetPickerState();
}

class _DrawingPresetPickerState extends State<DrawingPresetPicker> {
  @override
  void dispose() {
    final cubit = widget.cubit;
    if (cubit.state.pickerOpen) {
      scheduleMicrotask(() => cubit.setPickerOpen(false));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = widget.cubit;
    final state = widget.state;
    final colors = Theme.of(context).colorScheme;
    final selected = DrawingToolCatalog.preset(state.tool);
    final screen = MediaQuery.sizeOf(context);
    final width = math.min(580.0, math.max(240.0, screen.width - 32));
    final height = math.min(390.0, math.max(180.0, screen.height - 100));
    return MenuAnchor(
      consumeOutsideTap: true,
      alignmentOffset: Offset(-(width - 112) / 2, 8),
      onOpen: () => cubit.setPickerOpen(true),
      onClose: () => cubit.setPickerOpen(false),
      style: MenuStyle(
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: colors.outlineVariant),
          ),
        ),
        elevation: const WidgetStatePropertyAll(8),
      ),
      menuChildren: [
        SizedBox(
          width: width,
          height: height,
          child: _PresetPanel(
            key: ValueKey(state.tool),
            selected: selected,
            favorites: cubit.favorites,
            onSelected: (tool) {
              // Selection may replace the closing menu before its animation ends.
              cubit.setPickerOpen(false);
              cubit.choose(tool);
            },
          ),
        ),
      ],
      builder: (context, controller, _) => Tooltip(
        message: context.l10n.doodlePresets,
        child: AppButton.text(
          key: const ValueKey('drawing-presets-button'),
          style: TextButton.styleFrom(
            backgroundColor: selected == null
                ? colors.surfaceContainerHigh
                : colors.primaryContainer,
            foregroundColor: selected == null
                ? colors.onSurface
                : colors.onPrimaryContainer,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            minimumSize: const Size(112, 40),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
          ),
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected == null)
                const Icon(Icons.draw_outlined, size: 20)
              else
                SizedBox(
                  width: 26,
                  height: 24,
                  child: DrawingPresetPreview(
                    tool: state.tool,
                    color: colors.onPrimaryContainer,
                  ),
                ),
              const SizedBox(width: 6),
              AppText(context.l10n.shapes),
              const SizedBox(width: 4),
              const Icon(Icons.expand_more, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _PresetPanel extends StatefulWidget {
  const _PresetPanel({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.favorites,
  });
  final DrawingFavoritesCubit favorites;
  final DoodlePreset? selected;
  final ValueChanged<DrawingTool> onSelected;
  @override
  State<_PresetPanel> createState() => _PresetPanelState();
}

class _PresetPanelState extends State<_PresetPanel> {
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
                      final grid = _grid(context, favorites);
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
                                              onSelected: (_) => setState(() {
                                                category = value;
                                                showFavorites = false;
                                              }),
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
        onPressed: () => setState(() {
          category = value;
          showFavorites = false;
        }),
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

  Widget _grid(BuildContext context, DrawingFavoritesState favorites) {
    final colors = Theme.of(context).colorScheme;
    final presets = showFavorites
        ? DrawingToolCatalog.presets
              .where((p) => favorites.tools.contains(p.tool))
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
                onPressed: () => setState(() => showFavorites = false),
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
          final selected = widget.selected?.tool == preset.tool;
          return Stack(
            children: [
              Positioned.fill(
                child: Semantics(
                  selected: selected,
                  child: Tooltip(
                    message: context.localizeMessage(preset.label),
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
                          color: selected
                              ? colors.primary
                              : colors.outlineVariant,
                          width: selected ? 1.5 : 1,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        MenuController.maybeOf(context)?.close();
                        widget.onSelected(preset.tool);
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
                            context.localizeMessage(preset.label),
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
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
                  isSelected: favorites.tools.contains(preset.tool),
                  tooltip: (favorites.tools.contains(preset.tool)
                      ? context.l10n.removeFavorites
                      : context.l10n.addFavorites),
                  icon: Icon(
                    favorites.tools.contains(preset.tool)
                        ? Icons.star
                        : Icons.star_border,
                    size: 18,
                  ),
                  color: favorites.tools.contains(preset.tool)
                      ? colors.primary
                      : colors.onSurfaceVariant,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  onPressed: () => widget.favorites.toggle(preset.tool),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
