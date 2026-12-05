import 'package:flutter/material.dart';

enum _TextRole { inherited, title, body, label, caption }

/// Displays already-resolved UI text. Localization remains at the call site.
/// The default constructor preserves the enclosing DefaultTextStyle; named
/// roles opt into the existing TextTheme without fixing colors or text scaling.
class AppText extends StatelessWidget {
  const AppText(
    String this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.semanticsIdentifier,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.selectionColor,
  }) : textSpan = null,
       _role = _TextRole.inherited;

  const AppText.title(
    String text, {
    Key? key,
    TextStyle? style,
    TextAlign? textAlign,
    TextDirection? textDirection,
    int? maxLines,
    TextOverflow? overflow,
  }) : this._roleText(
         text,
         _TextRole.title,
         key: key,
         style: style,
         textAlign: textAlign,
         textDirection: textDirection,
         maxLines: maxLines,
         overflow: overflow,
       );

  const AppText.body(
    String text, {
    Key? key,
    TextStyle? style,
    TextAlign? textAlign,
    TextDirection? textDirection,
    int? maxLines,
    TextOverflow? overflow,
  }) : this._roleText(
         text,
         _TextRole.body,
         key: key,
         style: style,
         textAlign: textAlign,
         textDirection: textDirection,
         maxLines: maxLines,
         overflow: overflow,
       );

  const AppText.label(
    String text, {
    Key? key,
    TextStyle? style,
    TextAlign? textAlign,
    TextDirection? textDirection,
    int? maxLines,
    TextOverflow? overflow,
  }) : this._roleText(
         text,
         _TextRole.label,
         key: key,
         style: style,
         textAlign: textAlign,
         textDirection: textDirection,
         maxLines: maxLines,
         overflow: overflow,
       );

  const AppText.caption(
    String text, {
    Key? key,
    TextStyle? style,
    TextAlign? textAlign,
    TextDirection? textDirection,
    int? maxLines,
    TextOverflow? overflow,
  }) : this._roleText(
         text,
         _TextRole.caption,
         key: key,
         style: style,
         textAlign: textAlign,
         textDirection: textDirection,
         maxLines: maxLines,
         overflow: overflow,
       );

  const AppText._roleText(
    String this.data,
    this._role, {
    super.key,
    this.style,
    this.textAlign,
    this.textDirection,
    this.maxLines,
    this.overflow,
  }) : textSpan = null,
       strutStyle = null,
       locale = null,
       softWrap = null,
       textScaler = null,
       semanticsLabel = null,
       semanticsIdentifier = null,
       textWidthBasis = null,
       textHeightBehavior = null,
       selectionColor = null;

  const AppText.rich(
    InlineSpan this.textSpan, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.semanticsIdentifier,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.selectionColor,
  }) : data = null,
       _role = _TextRole.inherited;

  final String? data;
  final InlineSpan? textSpan;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final Locale? locale;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel, semanticsIdentifier;
  final TextWidthBasis? textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final Color? selectionColor;
  final _TextRole _role;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final roleStyle = switch (_role) {
      _TextRole.inherited => null,
      _TextRole.title => theme.titleMedium,
      _TextRole.body => theme.bodyMedium,
      _TextRole.label => theme.labelLarge,
      _TextRole.caption => theme.bodySmall,
    };
    final resolvedStyle = roleStyle?.merge(style) ?? style;
    if (textSpan != null) {
      return Text.rich(
        textSpan!,
        style: resolvedStyle,
        strutStyle: strutStyle,
        textAlign: textAlign,
        textDirection: textDirection,
        locale: locale,
        softWrap: softWrap,
        overflow: overflow,
        textScaler: textScaler,
        maxLines: maxLines,
        semanticsLabel: semanticsLabel,
        semanticsIdentifier: semanticsIdentifier,
        textWidthBasis: textWidthBasis,
        textHeightBehavior: textHeightBehavior,
        selectionColor: selectionColor,
      );
    }
    return Text(
      data!,
      style: resolvedStyle,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      locale: locale,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel,
      semanticsIdentifier: semanticsIdentifier,
      textWidthBasis: textWidthBasis,
      textHeightBehavior: textHeightBehavior,
      selectionColor: selectionColor,
    );
  }
}
