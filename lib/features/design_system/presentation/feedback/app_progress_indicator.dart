import 'package:flutter/material.dart';

/// Theme-aware progress presentation. Operation state belongs to the caller.
class AppProgressIndicator extends StatelessWidget {
  const AppProgressIndicator({
    super.key,
    this.value,
    this.color,
    this.backgroundColor,
    this.valueColor,
    this.strokeWidth,
    this.semanticsLabel,
    this.semanticsValue,
  });
  final double? value, strokeWidth;
  final Color? color, backgroundColor;
  final Animation<Color?>? valueColor;
  final String? semanticsLabel, semanticsValue;
  @override
  Widget build(BuildContext context) => CircularProgressIndicator(
    value: value,
    color: color,
    backgroundColor: backgroundColor,
    valueColor: valueColor,
    strokeWidth: strokeWidth,
    semanticsLabel: semanticsLabel,
    semanticsValue: semanticsValue,
  );
}

class AppLinearProgressIndicator extends StatelessWidget {
  const AppLinearProgressIndicator({
    super.key,
    this.value,
    this.minHeight,
    this.color,
    this.backgroundColor,
    this.valueColor,
    this.semanticsLabel,
    this.semanticsValue,
  });
  final double? value, minHeight;
  final Color? color, backgroundColor;
  final Animation<Color?>? valueColor;
  final String? semanticsLabel, semanticsValue;
  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: value,
    minHeight: minHeight,
    color: color,
    backgroundColor: backgroundColor,
    valueColor: valueColor,
    semanticsLabel: semanticsLabel,
    semanticsValue: semanticsValue,
  );
}
