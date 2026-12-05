import 'package:flutter/material.dart';

enum _IconVariant { standard, outlined, filled, filledTonal }

/// Icon-only actions share native toggle, tooltip and keyboard semantics.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.style,
    this.color,
    this.disabledColor,
    this.iconSize,
    this.splashRadius,
    this.padding,
    this.constraints,
    this.visualDensity,
    this.isSelected,
    this.selectedIcon,
    this.focusNode,
    this.autofocus = false,
    this.enableFeedback,
  }) : _variant = _IconVariant.standard;
  const AppIconButton.outlined({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.style,
    this.color,
    this.disabledColor,
    this.iconSize,
    this.splashRadius,
    this.padding,
    this.constraints,
    this.visualDensity,
    this.isSelected,
    this.selectedIcon,
    this.focusNode,
    this.autofocus = false,
    this.enableFeedback,
  }) : _variant = _IconVariant.outlined;
  const AppIconButton.filled({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.style,
    this.color,
    this.disabledColor,
    this.iconSize,
    this.splashRadius,
    this.padding,
    this.constraints,
    this.visualDensity,
    this.isSelected,
    this.selectedIcon,
    this.focusNode,
    this.autofocus = false,
    this.enableFeedback,
  }) : _variant = _IconVariant.filled;
  const AppIconButton.filledTonal({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.style,
    this.color,
    this.disabledColor,
    this.iconSize,
    this.splashRadius,
    this.padding,
    this.constraints,
    this.visualDensity,
    this.isSelected,
    this.selectedIcon,
    this.focusNode,
    this.autofocus = false,
    this.enableFeedback,
  }) : _variant = _IconVariant.filledTonal;
  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final ButtonStyle? style;
  final Color? color;
  final Color? disabledColor;
  final double? iconSize;
  final double? splashRadius;
  final EdgeInsetsGeometry? padding;
  final BoxConstraints? constraints;
  final VisualDensity? visualDensity;
  final bool? isSelected;
  final Widget? selectedIcon;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool? enableFeedback;
  final _IconVariant _variant;
  @override
  Widget build(BuildContext context) => switch (_variant) {
    _IconVariant.standard => IconButton(
      icon: icon,
      onPressed: onPressed,
      tooltip: tooltip,
      style: style,
      color: color,
      disabledColor: disabledColor,
      iconSize: iconSize,
      splashRadius: splashRadius,
      padding: padding,
      constraints: constraints,
      visualDensity: visualDensity,
      isSelected: isSelected,
      selectedIcon: selectedIcon,
      focusNode: focusNode,
      autofocus: autofocus,
      enableFeedback: enableFeedback,
    ),
    _IconVariant.outlined => IconButton.outlined(
      icon: icon,
      onPressed: onPressed,
      tooltip: tooltip,
      style: style,
      color: color,
      disabledColor: disabledColor,
      iconSize: iconSize,
      splashRadius: splashRadius,
      padding: padding,
      constraints: constraints,
      visualDensity: visualDensity,
      isSelected: isSelected,
      selectedIcon: selectedIcon,
      focusNode: focusNode,
      autofocus: autofocus,
      enableFeedback: enableFeedback,
    ),
    _IconVariant.filled => IconButton.filled(
      icon: icon,
      onPressed: onPressed,
      tooltip: tooltip,
      style: style,
      color: color,
      disabledColor: disabledColor,
      iconSize: iconSize,
      splashRadius: splashRadius,
      padding: padding,
      constraints: constraints,
      visualDensity: visualDensity,
      isSelected: isSelected,
      selectedIcon: selectedIcon,
      focusNode: focusNode,
      autofocus: autofocus,
      enableFeedback: enableFeedback,
    ),
    _IconVariant.filledTonal => IconButton.filledTonal(
      icon: icon,
      onPressed: onPressed,
      tooltip: tooltip,
      style: style,
      color: color,
      disabledColor: disabledColor,
      iconSize: iconSize,
      splashRadius: splashRadius,
      padding: padding,
      constraints: constraints,
      visualDensity: visualDensity,
      isSelected: isSelected,
      selectedIcon: selectedIcon,
      focusNode: focusNode,
      autofocus: autofocus,
      enableFeedback: enableFeedback,
    ),
  };
}
