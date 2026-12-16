import 'package:flutter/material.dart';

/// Opt narrow control groups out of the desktop theme's compact hit areas.
class TouchTargetScope extends StatelessWidget {
  const TouchTargetScope({super.key, required this.child});
  final Widget child;

  static bool applies(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 600;

  @override
  Widget build(BuildContext context) {
    if (!applies(context)) return child;
    return Theme(
      data: Theme.of(context).copyWith(
        visualDensity: VisualDensity.standard,
        materialTapTargetSize: MaterialTapTargetSize.padded,
      ),
      child: child,
    );
  }
}
