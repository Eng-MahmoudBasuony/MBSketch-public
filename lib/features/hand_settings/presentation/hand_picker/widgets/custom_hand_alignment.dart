import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show compute;

import '../../../../../core/document/domain/custom_hand_placement.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/fields/numeric_field.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/images/app_image.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Keeps the image bytes stable while calibration controls update the draft.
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
  Uint8List? bytes;
  double? aspect;
  @override
  void initState() {
    super.initState();
    decode();
  }

  @override
  void didUpdateWidget(CustomHandAlignment oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.encodedImage != widget.encodedImage) decode();
  }

  int generation = 0;
  final invalidFields = <int>{};
  Future<void> decode() async {
    final request = ++generation;
    bytes = null;
    aspect = null;
    final result = await compute(_decodeCalibrationImage, widget.encodedImage);
    if (!mounted || generation != request) return;
    setState(() {
      bytes = result?.$1;
      aspect = result?.$2;
    });
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(context.l10n.clickPenTipImageAlignItDrawing),
        const SizedBox(height: 8),
        if (bytes != null && aspect != null)
          SizedBox(
            height: 180,
            child: Center(
              child: AspectRatio(
                aspectRatio: aspect!,
                child: LayoutBuilder(
                  builder: (context, bounds) => Semantics(
                    label: context.l10n.penTipAlignment,
                    child: GestureDetector(
                      onTapUp: (details) => widget.onChanged(
                        CustomHandPlacement(
                          tipX: (details.localPosition.dx / bounds.maxWidth)
                              .clamp(0, 1),
                          tipY: (details.localPosition.dy / bounds.maxHeight)
                              .clamp(0, 1),
                          scale: value.scale,
                        ),
                      ),
                      child: ColoredBox(
                        color: colors.surfaceContainerHighest,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: AppImage.memory(
                                bytes!,
                                fit: BoxFit.fill,
                                errorBuilder: (_, _, _) =>
                                    const Icon(Icons.broken_image_outlined),
                              ),
                            ),
                            Positioned(
                              left: bounds.maxWidth * value.tipX - 12,
                              top: bounds.maxHeight * value.tipY - 12,
                              child: IgnorePointer(
                                child: Icon(
                                  Icons.my_location,
                                  size: 24,
                                  color: colors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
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
      ),
    ),
  );
}

(Uint8List, double)? _decodeCalibrationImage(String encoded) {
  try {
    final bytes = base64Decode(encoded);
    // PNG IHDR dimensions avoid creating a second native image for layout.
    if (bytes.length < 24) return null;
    final data = ByteData.sublistView(bytes);
    final width = data.getUint32(16), height = data.getUint32(20);
    if (width == 0 || height == 0) return null;
    return (bytes, width / height);
  } on FormatException {
    return null;
  }
}
