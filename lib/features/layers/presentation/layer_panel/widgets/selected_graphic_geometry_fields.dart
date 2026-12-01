import 'package:flutter/material.dart';

import '../../../../design_system/presentation/fields/numeric_field.dart';

/// Geometry inputs; the consumer owns transformations and immutable edits.
class SelectedGraphicGeometryFields extends StatelessWidget {
  const SelectedGraphicGeometryFields({
    super.key,
    required this.width,
    required this.height,
    required this.rotationDegrees,
    required this.x,
    required this.y,
    required this.onWidthChanged,
    required this.onHeightChanged,
    required this.onRotationChanged,
    required this.onXChanged,
    required this.onYChanged,
  });

  final double width;
  final double height;
  final double rotationDegrees;
  final double x;
  final double y;
  final ValueChanged<double> onWidthChanged;
  final ValueChanged<double> onHeightChanged;
  final ValueChanged<double> onRotationChanged;
  final ValueChanged<double> onXChanged;
  final ValueChanged<double> onYChanged;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        children: [
          Expanded(child: _field('Width', width, onWidthChanged)),
          const SizedBox(width: 8),
          Expanded(child: _field('Height', height, onHeightChanged)),
        ],
      ),
      Row(
        children: [
          Expanded(
            child: _field('Rotation (°)', rotationDegrees, onRotationChanged),
          ),
        ],
      ),
      Row(
        children: [
          Expanded(child: _field('X', x, onXChanged)),
          const SizedBox(width: 8),
          Expanded(child: _field('Y', y, onYChanged)),
        ],
      ),
    ],
  );

  Widget _field(String label, double value, ValueChanged<double> onChanged) =>
      NumericField(
        key: ValueKey(label),
        label: label,
        value: value,
        onChanged: onChanged,
      );
}
