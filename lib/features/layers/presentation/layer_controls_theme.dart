import 'package:flutter/material.dart';

/// Consistent compact controls for the layer list, inspector and move draft.
/// Colors and typography remain owned by the active application theme.
class LayerControlsTheme extends StatelessWidget {
  const LayerControlsTheme({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(6),
    );
    final style = ButtonStyle(
      shape: WidgetStatePropertyAll(shape),
      minimumSize: const WidgetStatePropertyAll(Size(0, 32)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 10),
      ),
      visualDensity: VisualDensity.compact,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    return Theme(
      data: theme.copyWith(
        outlinedButtonTheme: OutlinedButtonThemeData(style: style),
        filledButtonTheme: FilledButtonThemeData(style: style),
        textButtonTheme: TextButtonThemeData(style: style),
        segmentedButtonTheme: SegmentedButtonThemeData(style: style),
      ),
      child: child,
    );
  }
}
