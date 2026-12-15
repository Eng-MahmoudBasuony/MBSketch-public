import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../domain/sessions/drawing_cubit.dart';

import 'drawing_preset_preview.dart';
import '../../../domain/drawing_tool_catalog.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import 'drawing_preset_panel.dart';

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
          child: DrawingPresetPanel(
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
