import 'package:flutter/material.dart';

/// Selectable UI content retains Flutter selection, focus and accessibility.
class AppSelectableText extends StatelessWidget {
  const AppSelectableText(
    this.data, {
    super.key,
    this.style,
    this.textDirection,
    this.textAlign = TextAlign.start,
    this.focusNode,
    this.autofocus = false,
    this.minLines,
    this.maxLines,
    this.onTap,
    this.semanticsLabel,
  });
  final String data;
  final TextStyle? style;
  final TextDirection? textDirection;
  final TextAlign textAlign;
  final FocusNode? focusNode;
  final bool autofocus;
  final int? minLines, maxLines;
  final VoidCallback? onTap;
  final String? semanticsLabel;
  @override
  Widget build(BuildContext context) => SelectableText(
    data,
    style: style,
    textDirection: textDirection,
    textAlign: textAlign,
    focusNode: focusNode,
    autofocus: autofocus,
    minLines: minLines,
    maxLines: maxLines,
    onTap: onTap,
    semanticsLabel: semanticsLabel,
  );
}
