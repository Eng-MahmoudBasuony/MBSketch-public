import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../domain/sessions/drawing_cubit.dart';
import '../../../domain/drawing_stroke.dart';
import '../../../domain/drawing_tool_catalog.dart';
import 'drawing_preset_picker.dart';
import '../../drawing_palette/widgets/drawing_color_picker.dart';
import '../../../../design_system/presentation/layout/touch_target_scope.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

export '../../../domain/drawing_tool_catalog.dart' show drawingToolLabel;

class DrawingToolbar extends StatelessWidget {
  const DrawingToolbar({
    super.key,
    required this.cubit,
    this.onEditShape,
    this.onDeleteSelection,
    this.onColorChanged,
    this.onFocusElement,
    this.onPreviewSelection,
  });
  final DrawingCubit cubit;
  final VoidCallback? onEditShape;
  final VoidCallback? onDeleteSelection;
  final ValueChanged<int>? onColorChanged;
  final VoidCallback? onFocusElement, onPreviewSelection;

  void _chooseColor(int color) {
    if (cubit.isClosed) return;
    cubit.configure(DrawingStyle(color: color, width: cubit.state.style.width));
    onColorChanged?.call(color);
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<DrawingCubit, DrawingState>(
    bloc: cubit,
    buildWhen: (a, b) =>
        a.tool != b.tool || a.style != b.style || a.moveOnly != b.moveOnly,
    builder: (context, state) {
      final compact = MediaQuery.sizeOf(context).width < 480;
      final presets = DrawingPresetPicker(
        cubit: cubit,
        state: state,
        compact: compact,
      );
      return TouchTargetScope(
        child: Material(
          elevation: 2,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (compact) presets,
                  for (final tool in DrawingToolCatalog.basicTools)
                    AppIconButton(
                      tooltip: context.localizeMessage(drawingToolLabel(tool)),
                      isSelected: state.tool == tool && !state.moveOnly,
                      style: _toolButtonStyle(context),
                      onPressed: () => cubit.choose(tool),
                      icon: Icon(switch (tool) {
                        DrawingTool.select => Icons.near_me_outlined,
                        DrawingTool.freehand => Icons.gesture,
                        DrawingTool.line => Icons.horizontal_rule,
                        DrawingTool.arrow => Icons.north_east,
                        DrawingTool.rectangle => Icons.crop_square,
                        DrawingTool.ellipse => Icons.circle_outlined,
                        _ => Icons.gesture,
                      }),
                    ),
                  if (!compact) ...[const _ToolbarDivider(), presets],
                  if (onDeleteSelection != null) ...[
                    const _ToolbarDivider(),
                    Tooltip(
                      message: context.l10n.dragSelectedElementsWithoutResizing,
                      child: AppButton.textIcon(
                        key: const ValueKey('move-selection-only'),
                        style: TextButton.styleFrom(
                          backgroundColor: state.moveOnly
                              ? Theme.of(context).colorScheme.primaryContainer
                              : null,
                          foregroundColor: state.moveOnly
                              ? Theme.of(context).colorScheme.onPrimaryContainer
                              : null,
                        ),
                        onPressed: () => cubit.choose(
                          DrawingTool.select,
                          moveOnly: !cubit.state.moveOnly,
                        ),
                        icon: const Icon(Icons.open_with, size: 20),
                        label: AppText(context.l10n.moveOnly),
                      ),
                    ),
                    AppIconButton(
                      key: const ValueKey('delete-drawing-selection'),
                      tooltip: context.l10n.deleteSelectedElements,
                      onPressed: onDeleteSelection,
                      icon: const Icon(Icons.delete_outline, size: 20),
                    ),
                  ],
                  if (onFocusElement != null || onPreviewSelection != null)
                    const _ToolbarDivider(),
                  if (onFocusElement != null)
                    AppIconButton(
                      key: const ValueKey('focus-element-action'),
                      tooltip:
                          '${context.l10n.focusOnSelection} · ${context.l10n.savedCameraEffect}',
                      style: _toolButtonStyle(context),
                      onPressed: onFocusElement,
                      icon: const Icon(Icons.center_focus_strong),
                    ),
                  if (onPreviewSelection != null)
                    AppIconButton(
                      key: const ValueKey('preview-selection-action'),
                      tooltip:
                          '${context.l10n.previewSelectedSegment} · ${context.l10n.temporaryPlaybackAudio}',
                      style: _toolButtonStyle(context),
                      onPressed: onPreviewSelection,
                      icon: const Icon(Icons.play_circle_outline),
                    ),
                  if (onEditShape != null) ...[
                    const _ToolbarDivider(),
                    AppButton.textIcon(
                      onPressed: onEditShape,
                      icon: const Icon(Icons.tune),
                      label: AppText(context.l10n.editShape),
                    ),
                  ],
                  ...[
                    const _ToolbarDivider(),
                    for (final color in [
                      0xff202020,
                      0xff1565c0,
                      0xffd32f2f,
                      0xff2e7d32,
                      0xffef6c00,
                    ])
                      AppIconButton(
                        tooltip:
                            '${context.l10n.drawingColor} #${(color & 0xffffff).toRadixString(16)}',
                        isSelected: state.style.color == color,
                        style: const ButtonStyle(
                          minimumSize: WidgetStatePropertyAll(Size(32, 40)),
                          padding: WidgetStatePropertyAll(EdgeInsets.zero),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => _chooseColor(color),
                        icon: Icon(
                          state.style.color == color
                              ? Icons.check_circle
                              : Icons.circle,
                          color: Color(color),
                          size: 20,
                        ),
                      ),
                    AppIconButton(
                      tooltip: context.l10n.customColor,
                      style: _toolButtonStyle(context),
                      icon: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Icon(Icons.palette_outlined, size: 20),
                          Positioned(
                            right: -3,
                            bottom: -3,
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: Color(state.style.color),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      onPressed: () async {
                        final color = await showDialog<int>(
                          context: context,
                          builder: (_) => DrawingColorPicker(
                            color: cubit.state.style.color,
                            recentColors: cubit.recentColors,
                            palettes: cubit.palettes,
                          ),
                        );
                        if (color != null && !cubit.isClosed) {
                          cubit.recentColors.record(color);
                          _chooseColor(color);
                        }
                      },
                    ),
                  ],
                  if (state.enabled) ...[
                    const SizedBox(width: 6),
                    Tooltip(
                      message: context.l10n.drawingThickness,
                      child: DropdownButton<double>(
                        value: state.style.width,
                        items: [
                          for (final width in [2.0, 4.0, 8.0, 12.0])
                            DropdownMenuItem(
                              value: width,
                              child: AppText('${width.toInt()}'),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            cubit.configure(
                              DrawingStyle(color: state.style.color, width: v),
                            );
                          }
                        },
                      ),
                    ),
                    AppIconButton(
                      tooltip: context.l10n.finishDrawing,
                      style: _toolButtonStyle(context),
                      icon: const Icon(Icons.check),
                      onPressed: () => cubit.choose(DrawingTool.select),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

ButtonStyle _toolButtonStyle(BuildContext context) => ButtonStyle(
  minimumSize: WidgetStatePropertyAll(
    MediaQuery.sizeOf(context).width < 480
        ? const Size.square(kMinInteractiveDimension)
        : const Size.square(40),
  ),
  padding: const WidgetStatePropertyAll(EdgeInsets.zero),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
  ),
  backgroundColor: WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.selected)
        ? Theme.of(context).colorScheme.primaryContainer
        : null,
  ),
  foregroundColor: WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.selected)
        ? Theme.of(context).colorScheme.onPrimaryContainer
        : null,
  ),
);

class _ToolbarDivider extends StatelessWidget {
  const _ToolbarDivider();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: SizedBox(
      width: 1,
      height: 24,
      child: ColoredBox(color: Theme.of(context).colorScheme.outlineVariant),
    ),
  );
}
