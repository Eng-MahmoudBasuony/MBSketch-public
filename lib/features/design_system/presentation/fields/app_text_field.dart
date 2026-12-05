import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shared text input presentation. The caller owns supplied controllers/focus.
/// NumericField keeps its existing stable editing buffer and validation policy.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.decoration = const InputDecoration(),
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.style,
    this.textDirection,
    this.textAlign = TextAlign.start,
    this.autofocus = false,
    this.readOnly = false,
    this.obscureText = false,
    this.enabled,
    this.maxLines = 1,
    this.minLines,
    this.expands = false,
    this.maxLength,
    this.maxLengthEnforcement,
    this.inputFormatters,
    this.onChanged,
    this.onEditingComplete,
    this.onTapOutside,
    this.onTap,
    this.onSubmitted,
  }) : _form = false,
       initialValue = null,
       validator = null,
       autovalidateMode = null,
       onSaved = null,
       formFieldKey = null;
  const AppTextField.form({
    super.key,
    this.controller,
    this.focusNode,
    this.decoration = const InputDecoration(),
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.style,
    this.textDirection,
    this.textAlign = TextAlign.start,
    this.autofocus = false,
    this.readOnly = false,
    this.obscureText = false,
    this.enabled,
    this.maxLines = 1,
    this.minLines,
    this.expands = false,
    this.maxLength,
    this.maxLengthEnforcement,
    this.inputFormatters,
    this.onChanged,
    this.onEditingComplete,
    this.onTapOutside,
    this.onTap,
    ValueChanged<String>? onFieldSubmitted,
    this.initialValue,
    this.validator,
    this.autovalidateMode,
    this.onSaved,
    this.formFieldKey,
  }) : _form = true,
       onSubmitted = onFieldSubmitted;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final InputDecoration? decoration;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final TextStyle? style;
  final TextDirection? textDirection;
  final TextAlign textAlign;
  final bool autofocus;
  final bool readOnly;
  final bool obscureText;
  final bool? enabled;
  final int? maxLines;
  final int? minLines;
  final bool expands;
  final int? maxLength;
  final MaxLengthEnforcement? maxLengthEnforcement;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onEditingComplete;
  final TapRegionCallback? onTapOutside;
  final VoidCallback? onTap;
  final ValueChanged<String>? onSubmitted;
  final String? initialValue;
  final FormFieldValidator<String>? validator;
  final AutovalidateMode? autovalidateMode;
  final FormFieldSetter<String>? onSaved;

  /// Optional key for direct access to the inner FormFieldState.
  final GlobalKey<FormFieldState<String>>? formFieldKey;
  final bool _form;

  @override
  Widget build(BuildContext context) {
    if (_form) {
      return TextFormField(
        controller: controller,
        focusNode: focusNode,
        decoration: decoration,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        textCapitalization: textCapitalization,
        style: style,
        textDirection: textDirection,
        textAlign: textAlign,
        autofocus: autofocus,
        readOnly: readOnly,
        obscureText: obscureText,
        enabled: enabled,
        maxLines: maxLines,
        minLines: minLines,
        expands: expands,
        maxLength: maxLength,
        maxLengthEnforcement: maxLengthEnforcement,
        inputFormatters: inputFormatters,
        onChanged: onChanged,
        onEditingComplete: onEditingComplete,
        onTapOutside: onTapOutside,
        onTap: onTap,
        key: formFieldKey,
        initialValue: initialValue,
        validator: validator,
        autovalidateMode: autovalidateMode,
        onSaved: onSaved,
        onFieldSubmitted: onSubmitted,
      );
    }
    return TextField(
      controller: controller,
      focusNode: focusNode,
      decoration: decoration,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      style: style,
      textDirection: textDirection,
      textAlign: textAlign,
      autofocus: autofocus,
      readOnly: readOnly,
      obscureText: obscureText,
      enabled: enabled,
      maxLines: maxLines,
      minLines: minLines,
      expands: expands,
      maxLength: maxLength,
      maxLengthEnforcement: maxLengthEnforcement,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
      onEditingComplete: onEditingComplete,
      onTapOutside: onTapOutside,
      onTap: onTap,
      onSubmitted: onSubmitted,
    );
  }
}
