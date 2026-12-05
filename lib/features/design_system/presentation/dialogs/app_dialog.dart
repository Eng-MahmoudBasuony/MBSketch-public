import 'package:flutter/material.dart';

enum _DialogKind { alert, surface, fullscreen }

/// Shared dialog presentation; callers retain navigation and workflow ownership.
/// Rich settings continue to compose SettingsWorkspace/SettingsDialog.
class AppDialog extends StatelessWidget {
  const AppDialog.alert({
    super.key,
    this.backgroundColor,
    this.elevation,
    this.surfaceTintColor,
    this.shadowColor,
    this.insetPadding,
    this.clipBehavior,
    this.shape,
    this.alignment,
    this.constraints,
    this.icon,
    this.iconPadding,
    this.iconColor,
    this.title,
    this.titlePadding,
    this.titleTextStyle,
    this.content,
    this.contentPadding,
    this.contentTextStyle,
    this.actions,
    this.actionsPadding,
    this.actionsAlignment,
    this.actionsOverflowAlignment,
    this.actionsOverflowDirection,
    this.actionsOverflowButtonSpacing,
    this.buttonPadding,
    this.semanticLabel,
    this.scrollable = false,
  }) : _kind = _DialogKind.alert,
       child = null;
  const AppDialog.surface({
    super.key,
    this.backgroundColor,
    this.elevation,
    this.surfaceTintColor,
    this.shadowColor,
    this.insetPadding,
    this.clipBehavior,
    this.shape,
    this.alignment,
    this.constraints,
    this.child,
  }) : _kind = _DialogKind.surface,
       icon = null,
       iconPadding = null,
       iconColor = null,
       title = null,
       titlePadding = null,
       titleTextStyle = null,
       content = null,
       contentPadding = null,
       contentTextStyle = null,
       actions = null,
       actionsPadding = null,
       actionsAlignment = null,
       actionsOverflowAlignment = null,
       actionsOverflowDirection = null,
       actionsOverflowButtonSpacing = null,
       buttonPadding = null,
       semanticLabel = null,
       scrollable = false;
  const AppDialog.fullscreen({super.key, this.backgroundColor, this.child})
    : _kind = _DialogKind.fullscreen,
      elevation = null,
      surfaceTintColor = null,
      shadowColor = null,
      insetPadding = null,
      clipBehavior = null,
      shape = null,
      alignment = null,
      constraints = null,
      icon = null,
      iconPadding = null,
      iconColor = null,
      title = null,
      titlePadding = null,
      titleTextStyle = null,
      content = null,
      contentPadding = null,
      contentTextStyle = null,
      actions = null,
      actionsPadding = null,
      actionsAlignment = null,
      actionsOverflowAlignment = null,
      actionsOverflowDirection = null,
      actionsOverflowButtonSpacing = null,
      buttonPadding = null,
      semanticLabel = null,
      scrollable = false;
  final Color? backgroundColor;
  final double? elevation;
  final Color? surfaceTintColor;
  final Color? shadowColor;
  final EdgeInsets? insetPadding;
  final Clip? clipBehavior;
  final ShapeBorder? shape;
  final AlignmentGeometry? alignment;
  final BoxConstraints? constraints;
  final Widget? icon;
  final EdgeInsetsGeometry? iconPadding;
  final Color? iconColor;
  final Widget? title;
  final EdgeInsetsGeometry? titlePadding;
  final TextStyle? titleTextStyle;
  final Widget? content;
  final EdgeInsetsGeometry? contentPadding;
  final TextStyle? contentTextStyle;
  final List<Widget>? actions;
  final EdgeInsetsGeometry? actionsPadding;
  final MainAxisAlignment? actionsAlignment;
  final OverflowBarAlignment? actionsOverflowAlignment;
  final VerticalDirection? actionsOverflowDirection;
  final double? actionsOverflowButtonSpacing;
  final EdgeInsetsGeometry? buttonPadding;
  final String? semanticLabel;
  final bool scrollable;
  final Widget? child;
  final _DialogKind _kind;

  @override
  Widget build(BuildContext context) => switch (_kind) {
    _DialogKind.alert => AlertDialog(
      backgroundColor: backgroundColor,
      elevation: elevation,
      surfaceTintColor: surfaceTintColor,
      shadowColor: shadowColor,
      insetPadding: insetPadding,
      clipBehavior: clipBehavior,
      shape: shape,
      alignment: alignment,
      constraints: constraints,
      icon: icon,
      iconPadding: iconPadding,
      iconColor: iconColor,
      title: title,
      titlePadding: titlePadding,
      titleTextStyle: titleTextStyle,
      content: content,
      contentPadding: contentPadding,
      contentTextStyle: contentTextStyle,
      actions: actions,
      actionsPadding: actionsPadding,
      actionsAlignment: actionsAlignment,
      actionsOverflowAlignment: actionsOverflowAlignment,
      actionsOverflowDirection: actionsOverflowDirection,
      actionsOverflowButtonSpacing: actionsOverflowButtonSpacing,
      buttonPadding: buttonPadding,
      semanticLabel: semanticLabel,
      scrollable: scrollable,
    ),
    _DialogKind.surface => Dialog(
      backgroundColor: backgroundColor,
      elevation: elevation,
      surfaceTintColor: surfaceTintColor,
      shadowColor: shadowColor,
      insetPadding: insetPadding,
      clipBehavior: clipBehavior,
      shape: shape,
      alignment: alignment,
      constraints: constraints,
      child: child,
    ),
    _DialogKind.fullscreen => Dialog.fullscreen(
      backgroundColor: backgroundColor,
      child: child,
    ),
  };
}
