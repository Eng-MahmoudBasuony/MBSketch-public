import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import 'widgets/drawing_color_swatch.dart';
import '../../application/drawing_palettes_cubit.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/typography/app_text.dart';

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
      builder: (context) => AppDialog.alert(
        title: AppText(context.l10n.deletePaletteConfirmation),
        content: AppText(palette.name),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.pop(context, false),
            child: AppText(context.l10n.cancel),
          ),
          AppButton.text(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: AppText(context.l10n.delete),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    widget.cubit.remove(palette.name);
    if (selected == palette.name) setState(() => selected = null);
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<DrawingPalettesCubit, DrawingPalettesState>(
        bloc: widget.cubit,
        builder: (context, state) {
          final palette =
              state.palettes.where((p) => p.name == selected).firstOrNull ??
              state.palettes.firstOrNull;
          return ExpansionTile(
            key: const ValueKey('saved-palettes-panel'),
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 8),
            title: AppText(
              context.l10n.savedPalettes,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            children: [
              if (state.loading)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Semantics(
                    label: context.l10n.loadingPalettes,
                    child: const SizedBox(
                      width: 20,
                      height: 20,
                      child: AppProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else if (state.loadFailed || state.saveFailed)
                Row(
                  children: [
                    Expanded(
                      child: AppText(
                        (state.loadFailed
                            ? context.l10n.couldNotLoadPalettes
                            : context.l10n.couldNotSavePalettes),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                    AppButton.text(
                      onPressed: widget.cubit.retry,
                      child: AppText(context.l10n.retry),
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
                                  child: AppText(
                                    p.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => selected = value),
                        ),
                      ),
                      AppIconButton(
                        tooltip: context.l10n.deletePalette,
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
                    child: AppText(
                      context.l10n.saveCurrentRecentColorsAsNamedPalette,
                    ),
                  ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppButton.textIcon(
                    key: const ValueKey('save-drawing-palette'),
                    onPressed:
                        state.palettes.length < DrawingPalettesCubit.limit
                        ? savePalette
                        : null,
                    icon: const Icon(Icons.add, size: 18),
                    label: AppText(context.l10n.savePalette),
                  ),
                ),
                AppText.caption(
                  (state.palettes.length >= DrawingPalettesCubit.limit
                      ? context.l10n.up12PalettesDeleteOneSaveAnother
                      : context
                            .l10n
                            .includesCurrentRecentColorsSavedSeparatelyDrawing),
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
  Widget build(BuildContext context) => AppDialog.alert(
    title: AppText(context.l10n.savePalette),
    content: SizedBox(
      width: 280,
      child: AppTextField(
        key: const ValueKey('palette-name'),
        controller: name,
        autofocus: true,
        maxLength: DrawingPalette.nameLimit,
        decoration: InputDecoration(
          labelText: context.l10n.paletteName,
          errorText: error == null ? null : context.localizeMessage(error!),
        ),
        onSubmitted: (_) => submit(),
        onChanged: (_) {
          if (error != null) setState(() => error = null);
        },
      ),
    ),
    actions: [
      AppButton.text(
        onPressed: () => Navigator.pop(context),
        child: AppText(context.l10n.cancel),
      ),
      AppButton.primary(onPressed: submit, child: AppText(context.l10n.save)),
    ],
  );
}
