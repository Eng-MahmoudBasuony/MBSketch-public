import '../../../../l10n/app_strings.dart';

import 'package:flutter/material.dart';

import 'app_text_field.dart';

/// Keeps the editing buffer stable while timeline recompilation updates the UI.
class NumericField extends StatefulWidget {
  const NumericField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.validator,
    this.enabled = true,
    this.onValidityChanged,
  });
  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final FormFieldValidator<String>? validator;
  final bool enabled;
  final ValueChanged<bool>? onValidityChanged;
  @override
  State<NumericField> createState() => _NumericFieldState();
}

class _NumericFieldState extends State<NumericField> {
  late final controller = TextEditingController(text: formatted(widget.value));
  final focus = FocusNode();
  String formatted(double n) =>
      n.toStringAsFixed(n == n.roundToDouble() ? 0 : 2);
  @override
  void initState() {
    super.initState();
    focus.addListener(() {
      if (!focus.hasFocus &&
          (widget.validator == null ||
              widget.validator!(controller.text) == null)) {
        controller.text = formatted(widget.value);
      }
    });
  }

  @override
  void didUpdateWidget(NumericField old) {
    super.didUpdateWidget(old);
    if (!focus.hasFocus && old.value != widget.value) {
      if (widget.validator == null) {
        controller.text = formatted(widget.value);
      } else {
        // Updating a FormField's controller during its child build would mark
        // the parent Form dirty. Synchronize after the current frame instead.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !focus.hasFocus) {
            controller.text = formatted(widget.value);
            widget.onValidityChanged?.call(
              widget.validator?.call(controller.text) == null,
            );
          }
        });
      }
    }
  }

  @override
  void dispose() {
    controller.dispose();
    focus.dispose();
    super.dispose();
  }

  void changed(String text) {
    final valid = widget.validator?.call(text) == null;
    widget.onValidityChanged?.call(valid);
    // Strict draft controls opt in; existing numeric controls retain their
    // established editing behavior when no validity listener is supplied.
    if (widget.onValidityChanged != null && !valid) return;
    final value = double.tryParse(text);
    if (value != null && value.isFinite) widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final decoration = InputDecoration(
      labelText: context.localizeMessage(widget.label),
    );
    const keyboard = TextInputType.numberWithOptions(
      decimal: true,
      signed: true,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: widget.validator == null
          ? AppTextField(
              enabled: widget.enabled,
              textDirection: TextDirection.ltr,
              controller: controller,
              focusNode: focus,
              keyboardType: keyboard,
              decoration: decoration,
              onChanged: changed,
              onTapOutside: (_) => focus.unfocus(),
              onSubmitted: (_) => focus.unfocus(),
            )
          : AppTextField.form(
              autovalidateMode: widget.onValidityChanged == null
                  ? AutovalidateMode.disabled
                  : AutovalidateMode.onUserInteraction,
              enabled: widget.enabled,
              textDirection: TextDirection.ltr,
              controller: controller,
              focusNode: focus,
              keyboardType: keyboard,
              decoration: decoration,
              validator: widget.validator,
              onChanged: changed,
              onTapOutside: (_) => focus.unfocus(),
              onFieldSubmitted: (_) => focus.unfocus(),
            ),
    );
  }
}
