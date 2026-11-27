import 'package:flutter/material.dart';

/// Shared ink swatch for history and saved palettes, including white ink.
class DrawingColorSwatch extends StatelessWidget {
  const DrawingColorSwatch({
    super.key,
    required this.color,
    required this.selected,
    required this.onPressed,
  });
  final int color;
  final bool selected;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip:
        '#${(color & 0xffffff).toRadixString(16).padLeft(6, '0').toUpperCase()}',
    isSelected: selected,
    onPressed: onPressed,
    icon: Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: Color(color),
        shape: BoxShape.circle,
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: selected
          ? Icon(
              Icons.check,
              size: 16,
              color:
                  ThemeData.estimateBrightnessForColor(Color(color)) ==
                      Brightness.dark
                  ? Colors.white
                  : Colors.black,
            )
          : null,
    ),
  );
}
