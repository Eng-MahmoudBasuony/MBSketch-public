import 'package:flutter/material.dart';

import '../feedback/app_progress_indicator.dart';

enum _ButtonVariant { primary, secondary, text, elevated, tonal }

/// Shared button policy; callbacks and operation state remain with the caller.
/// Native Material buttons retain focus, keyboard, theme and disabled behavior.
class AppButton extends StatelessWidget {
  const AppButton.primary({
    super.key,
    required this.onPressed,
    required this.child,
    this.onLongPress,
    this.onHover,
    this.onFocusChange,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.clipBehavior = Clip.none,
    this.statesController,
    this.loading = false,
  }) : _variant = _ButtonVariant.primary,
       _withIcon = false,
       icon = null,
       iconAlignment = null;

  const AppButton.primaryIcon({
    super.key,
    required this.onPressed,
    required Widget label,
    this.icon,
    this.iconAlignment,
    this.onLongPress,
    this.onHover,
    this.onFocusChange,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.clipBehavior = Clip.none,
    this.statesController,
    this.loading = false,
  }) : child = label,
       _variant = _ButtonVariant.primary,
       _withIcon = true;

  const AppButton.secondary({
    super.key,
    required this.onPressed,
    required this.child,
    this.onLongPress,
    this.onHover,
    this.onFocusChange,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.clipBehavior = Clip.none,
    this.statesController,
    this.loading = false,
  }) : _variant = _ButtonVariant.secondary,
       _withIcon = false,
       icon = null,
       iconAlignment = null;

  const AppButton.secondaryIcon({
    super.key,
    required this.onPressed,
    required Widget label,
    this.icon,
    this.iconAlignment,
    this.onLongPress,
    this.onHover,
    this.onFocusChange,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.clipBehavior = Clip.none,
    this.statesController,
    this.loading = false,
  }) : child = label,
       _variant = _ButtonVariant.secondary,
       _withIcon = true;

  const AppButton.text({
    super.key,
    required this.onPressed,
    required this.child,
    this.onLongPress,
    this.onHover,
    this.onFocusChange,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.clipBehavior = Clip.none,
    this.statesController,
    this.loading = false,
  }) : _variant = _ButtonVariant.text,
       _withIcon = false,
       icon = null,
       iconAlignment = null;

  const AppButton.textIcon({
    super.key,
    required this.onPressed,
    required Widget label,
    this.icon,
    this.iconAlignment,
    this.onLongPress,
    this.onHover,
    this.onFocusChange,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.clipBehavior = Clip.none,
    this.statesController,
    this.loading = false,
  }) : child = label,
       _variant = _ButtonVariant.text,
       _withIcon = true;

  const AppButton.elevated({
    super.key,
    required this.onPressed,
    required this.child,
    this.onLongPress,
    this.onHover,
    this.onFocusChange,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.clipBehavior = Clip.none,
    this.statesController,
    this.loading = false,
  }) : _variant = _ButtonVariant.elevated,
       _withIcon = false,
       icon = null,
       iconAlignment = null;

  const AppButton.elevatedIcon({
    super.key,
    required this.onPressed,
    required Widget label,
    this.icon,
    this.iconAlignment,
    this.onLongPress,
    this.onHover,
    this.onFocusChange,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.clipBehavior = Clip.none,
    this.statesController,
    this.loading = false,
  }) : child = label,
       _variant = _ButtonVariant.elevated,
       _withIcon = true;

  const AppButton.tonal({
    super.key,
    required this.onPressed,
    required this.child,
    this.onLongPress,
    this.onHover,
    this.onFocusChange,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.clipBehavior = Clip.none,
    this.statesController,
    this.loading = false,
  }) : _variant = _ButtonVariant.tonal,
       _withIcon = false,
       icon = null,
       iconAlignment = null;

  const AppButton.tonalIcon({
    super.key,
    required this.onPressed,
    required Widget label,
    this.icon,
    this.iconAlignment,
    this.onLongPress,
    this.onHover,
    this.onFocusChange,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.clipBehavior = Clip.none,
    this.statesController,
    this.loading = false,
  }) : child = label,
       _variant = _ButtonVariant.tonal,
       _withIcon = true;

  final Widget child;
  final Widget? icon;
  final IconAlignment? iconAlignment;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onHover;
  final ValueChanged<bool>? onFocusChange;
  final ButtonStyle? style;
  final FocusNode? focusNode;
  final bool autofocus;
  final Clip clipBehavior;
  final WidgetStatesController? statesController;
  final bool loading;
  final _ButtonVariant _variant;
  final bool _withIcon;

  @override
  Widget build(BuildContext context) {
    final content = loading ? _LoadingLabel(child: child) : child;
    final pressed = loading ? null : onPressed;
    final longPress = loading ? null : onLongPress;
    if (_withIcon) {
      return switch (_variant) {
        _ButtonVariant.primary => FilledButton.icon(
          onPressed: pressed,
          onLongPress: longPress,
          onHover: onHover,
          onFocusChange: onFocusChange,
          style: style,
          focusNode: focusNode,
          autofocus: autofocus,
          clipBehavior: clipBehavior,
          statesController: statesController,
          icon: icon,
          label: content,
          iconAlignment: iconAlignment,
        ),
        _ButtonVariant.secondary => OutlinedButton.icon(
          onPressed: pressed,
          onLongPress: longPress,
          onHover: onHover,
          onFocusChange: onFocusChange,
          style: style,
          focusNode: focusNode,
          autofocus: autofocus,
          clipBehavior: clipBehavior,
          statesController: statesController,
          icon: icon,
          label: content,
          iconAlignment: iconAlignment,
        ),
        _ButtonVariant.text => TextButton.icon(
          onPressed: pressed,
          onLongPress: longPress,
          onHover: onHover,
          onFocusChange: onFocusChange,
          style: style,
          focusNode: focusNode,
          autofocus: autofocus,
          clipBehavior: clipBehavior,
          statesController: statesController,
          icon: icon,
          label: content,
          iconAlignment: iconAlignment,
        ),
        _ButtonVariant.elevated => ElevatedButton.icon(
          onPressed: pressed,
          onLongPress: longPress,
          onHover: onHover,
          onFocusChange: onFocusChange,
          style: style,
          focusNode: focusNode,
          autofocus: autofocus,
          clipBehavior: clipBehavior,
          statesController: statesController,
          icon: icon,
          label: content,
          iconAlignment: iconAlignment,
        ),
        _ButtonVariant.tonal => FilledButton.tonalIcon(
          onPressed: pressed,
          onLongPress: longPress,
          onHover: onHover,
          onFocusChange: onFocusChange,
          style: style,
          focusNode: focusNode,
          autofocus: autofocus,
          clipBehavior: clipBehavior,
          statesController: statesController,
          icon: icon,
          label: content,
          iconAlignment: iconAlignment,
        ),
      };
    }
    return switch (_variant) {
      _ButtonVariant.primary => FilledButton(
        onPressed: pressed,
        onLongPress: longPress,
        onHover: onHover,
        onFocusChange: onFocusChange,
        style: style,
        focusNode: focusNode,
        autofocus: autofocus,
        clipBehavior: clipBehavior,
        statesController: statesController,
        child: content,
      ),
      _ButtonVariant.secondary => OutlinedButton(
        onPressed: pressed,
        onLongPress: longPress,
        onHover: onHover,
        onFocusChange: onFocusChange,
        style: style,
        focusNode: focusNode,
        autofocus: autofocus,
        clipBehavior: clipBehavior,
        statesController: statesController,
        child: content,
      ),
      _ButtonVariant.text => TextButton(
        onPressed: pressed,
        onLongPress: longPress,
        onHover: onHover,
        onFocusChange: onFocusChange,
        style: style,
        focusNode: focusNode,
        autofocus: autofocus,
        clipBehavior: clipBehavior,
        statesController: statesController,
        child: content,
      ),
      _ButtonVariant.elevated => ElevatedButton(
        onPressed: pressed,
        onLongPress: longPress,
        onHover: onHover,
        onFocusChange: onFocusChange,
        style: style,
        focusNode: focusNode,
        autofocus: autofocus,
        clipBehavior: clipBehavior,
        statesController: statesController,
        child: content,
      ),
      _ButtonVariant.tonal => FilledButton.tonal(
        onPressed: pressed,
        onLongPress: longPress,
        onHover: onHover,
        onFocusChange: onFocusChange,
        style: style,
        focusNode: focusNode,
        autofocus: autofocus,
        clipBehavior: clipBehavior,
        statesController: statesController,
        child: content,
      ),
    };
  }
}

/// Retains the normal label dimensions and accessible name while busy.
class _LoadingLabel extends StatelessWidget {
  const _LoadingLabel({required this.child});
  final Widget child;
  static const indicatorSize = 16.0;
  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    clipBehavior: Clip.none,
    children: [
      Opacity(opacity: 0, alwaysIncludeSemantics: true, child: child),
      const ExcludeSemantics(
        child: SizedBox.square(
          dimension: indicatorSize,
          child: AppProgressIndicator(strokeWidth: 2),
        ),
      ),
    ],
  );
}
