import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import 'drawing_color_picker.dart';
import 'drawing_color_swatch.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// A local draft control shared by template and freehand editors.
class DrawingColorControl extends StatelessWidget {
  const DrawingColorControl({
    super.key,
    required this.color,
    required this.onChanged,
  });
  static const _presets = [
    0xff202020,
    0xff1565c0,
    0xffd32f2f,
    0xff2e7d32,
    0xffef6c00,
  ];
  final int color;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(context.l10n.drawingColor),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in _presets)
              DrawingColorSwatch(
                color: value,
                selected: color == value,
                onPressed: () => onChanged(value),
              ),
            if (!_presets.contains(color))
              DrawingColorSwatch(
                color: color,
                selected: true,
                onPressed: () => _pickColor(context),
              ),
            AppButton.secondaryIcon(
              onPressed: () => _pickColor(context),
              icon: const Icon(Icons.palette_outlined),
              label: AppText(context.l10n.customColor),
            ),
          ],
        ),
      ],
    ),
  );
  Future<void> _pickColor(BuildContext context) async {
    final value = await showDialog<int>(
      context: context,
      builder: (_) => DrawingColorPicker(color: color),
    );
    if (value != null && context.mounted) onChanged(value);
  }
}
