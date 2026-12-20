import 'package:flutter/material.dart';

import '../../../../../core/document/domain/custom_hand_placement.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/fields/numeric_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import 'hand_calibration_preview.dart';

/// Manual adjustments are local to the draft until the user applies them.
/// This widget owns presentation resources only; the caller owns settings.
class CustomHandAlignment extends StatefulWidget {
  const CustomHandAlignment({
    super.key,
    required this.encodedImage,
    required this.value,
    required this.onChanged,
    this.onValidityChanged,
  });
  final String encodedImage;
  final CustomHandPlacement value;
  final ValueChanged<CustomHandPlacement> onChanged;
  final ValueChanged<bool>? onValidityChanged;

  @override
  State<CustomHandAlignment> createState() => _CustomHandAlignmentState();
}

class _CustomHandAlignmentState extends State<CustomHandAlignment> {
  final invalidFields = <int>{};
  @override
  Widget build(BuildContext context) {
    final value = widget.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(context.l10n.clickPenTipImageAlignItDrawing),
        const SizedBox(height: 8),
        HandCalibrationPreview(
          encodedImage: widget.encodedImage,
          value: value,
          onChanged: widget.onChanged,
        ),
        Row(
          children: [
            Expanded(
              child: coordinateField(
                context,
                'Pen tip X (%)',
                value.tipX * 100,
                0,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: coordinateField(
                context,
                'Pen tip Y (%)',
                value.tipY * 100,
                1,
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(child: AppText(context.l10n.importedHandSize)),
            AppText('${(value.scale * 100).round()}%'),
          ],
        ),
        Slider(
          value: value.scale,
          min: CustomHandPlacement.minScale,
          max: CustomHandPlacement.maxScale,
          label: '${(value.scale * 100).round()}%',
          onChanged: (scale) => widget.onChanged(
            CustomHandPlacement(
              tipX: value.tipX,
              tipY: value.tipY,
              scale: scale,
              fit: value.fit,
              landmarks: value.landmarks,
            ),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: AppButton.text(
            onPressed: resetAlignment,
            child: AppText(context.l10n.resetHandAlignment),
          ),
        ),
      ],
    );
  }

  int _resetVersion = 0;

  void resetAlignment() {
    // Reset even when a rejected draft left the numeric model unchanged.
    setState(() {
      _resetVersion++;
      invalidFields.clear();
    });
    widget.onValidityChanged?.call(true);
    widget.onChanged(CustomHandPlacement.legacy);
  }

  Widget coordinateField(
    BuildContext context,
    String label,
    double number,
    int axis,
  ) => NumericField(
    key: ValueKey((axis, _resetVersion)),
    label: label,
    value: number,
    validator: (text) {
      final parsed = double.tryParse(text ?? '');
      if (parsed == null || !parsed.isFinite || parsed < 0 || parsed > 100) {
        return context.l10n.enterPercentage0100;
      }
      return null;
    },
    onValidityChanged: (valid) {
      valid ? invalidFields.remove(axis) : invalidFields.add(axis);
      widget.onValidityChanged?.call(invalidFields.isEmpty);
    },
    onChanged: (percent) => widget.onChanged(
      CustomHandPlacement(
        tipX: axis == 0 ? percent / 100 : widget.value.tipX,
        tipY: axis == 1 ? percent / 100 : widget.value.tipY,
        scale: widget.value.scale,
        fit: widget.value.fit,
        landmarks: widget.value.landmarks,
      ),
    ),
  );
}
