import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import 'widgets/drawing_color_swatch.dart';
import '../../application/drawing_palettes_cubit.dart';

class DrawingPalettesPanel extends StatefulWidget {
  const DrawingPalettesPanel({
    super.key,
    required this.cubit,
    required this.color,
    required this.recentColors,
    required this.onColor,
    required this.resolveColor,
  });
  final DrawingPalettesCubit cubit;
  final int color;
  final List<int> recentColors;
  final ValueChanged<int> onColor;
  final int? Function() resolveColor;
  @override
  State<DrawingPalettesPanel> createState() => _DrawingPalettesPanelState();
}

class _DrawingPalettesPanelState extends State<DrawingPalettesPanel> {
  String? selected;

  Future<void> savePalette() async {
    final color = widget.resolveColor();
    if (color == null) return;
    final colors = DrawingPalette.validated('draft', [
      color,
      ...widget.recentColors,
    ])!.colors;
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _PaletteNameDialog(cubit: widget.cubit),
    );
    if (!mounted || name == null) return;
    final result = widget.cubit.save(name, colors);
    if (result == PaletteSaveResult.saved) {
      setState(() => selected = name.trim());
    }
  }

  Future<void> deletePalette(DrawingPalette palette) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('Delete palette?')),
        content: Text(palette.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.tr('Cancel')),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.tr('Delete')),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    widget.cubit.remove(palette.name);
    if (selected == palette.name) setState(() => selected = null);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<DrawingPalettesCubit, DrawingPalettesState>(
    bloc: widget.cubit,
    builder: (context, state) {
      final palette =
          state.palettes.where((p) => p.name == selected).firstOrNull ??
          state.palettes.firstOrNull;
      return ExpansionTile(
        key: const ValueKey('saved-palettes-panel'),
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        title: Text(
          context.tr('Saved palettes'),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        children: [
          if (state.loading)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Semantics(
                label: context.tr('Loading palettes'),
                child: const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (state.loadFailed || state.saveFailed)
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr(
                      state.loadFailed
                          ? 'Could not load palettes'
                          : 'Could not save palettes',
                    ),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: widget.cubit.retry,
                  child: Text(context.tr('Retry')),
                ),
              ],
            ),
          if (!state.loading && !state.loadFailed) ...[
            if (palette != null) ...[
              Row(
                children: [
                  Expanded(
                    child: DropdownButton<String>(
                      key: const ValueKey('saved-palette-selector'),
                      isExpanded: true,
                      value: palette.name,
                      items: [
                        for (final p in state.palettes)
                          DropdownMenuItem(
                            value: p.name,
                            child: Tooltip(
                              message: p.name,
                              child: Text(
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                      ],
                      onChanged: (value) => setState(() => selected = value),
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('Delete palette'),
                    onPressed: () => deletePalette(palette),
                    icon: const Icon(Icons.delete_outline, size: 20),
                  ),
                ],
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Wrap(
                  spacing: 2,
                  runSpacing: 2,
                  children: [
                    for (final color in palette.colors)
                      DrawingColorSwatch(
                        key: ValueKey('palette-color-$color'),
                        color: color,
                        selected: widget.color == color,
                        onPressed: () => widget.onColor(color),
                      ),
                  ],
                ),
              ),
            ] else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  context.tr(
                    'Save your current and recent colors as a named palette.',
                  ),
                ),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const ValueKey('save-drawing-palette'),
                onPressed: state.palettes.length < DrawingPalettesCubit.limit
                    ? savePalette
                    : null,
                icon: const Icon(Icons.add, size: 18),
                label: Text(context.tr('Save palette')),
              ),
            ),
            Text(
              context.tr(
                state.palettes.length >= DrawingPalettesCubit.limit
                    ? 'Up to 12 palettes. Delete one to save another.'
                    : 'Includes current and recent colors. Saved separately from the drawing.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      );
    },
  );
}

class _PaletteNameDialog extends StatefulWidget {
  const _PaletteNameDialog({required this.cubit});
  final DrawingPalettesCubit cubit;
  @override
  State<_PaletteNameDialog> createState() => _PaletteNameDialogState();
}

class _PaletteNameDialogState extends State<_PaletteNameDialog> {
  final name = TextEditingController();
  String? error;
  void submit() {
    final value = name.text.trim();
    final message =
        value.isEmpty || value.runes.length > DrawingPalette.nameLimit
        ? 'Enter a palette name (up to 40 characters)'
        : widget.cubit.state.palettes.any(
            (p) => p.name.toLowerCase() == value.toLowerCase(),
          )
        ? 'A palette with this name already exists'
        : null;
    if (message != null) {
      setState(() => error = message);
      return;
    }
    if (!widget.cubit.editable ||
        widget.cubit.state.palettes.length >= DrawingPalettesCubit.limit) {
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('Save palette')),
    content: SizedBox(
      width: 280,
      child: TextField(
        key: const ValueKey('palette-name'),
        controller: name,
        autofocus: true,
        maxLength: DrawingPalette.nameLimit,
        decoration: InputDecoration(
          labelText: context.tr('Palette name'),
          errorText: error == null ? null : context.tr(error!),
        ),
        onSubmitted: (_) => submit(),
        onChanged: (_) {
          if (error != null) setState(() => error = null);
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.tr('Cancel')),
      ),
      FilledButton(onPressed: submit, child: Text(context.tr('Save'))),
    ],
  );
}
