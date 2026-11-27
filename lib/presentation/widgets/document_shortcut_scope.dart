import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Keeps document shortcuts out of text entry without changing field editing
/// actions or explicit modifier shortcuts such as Save. Child input actions
/// receive events first; an unhandled typing key is returned to native text input.
class DocumentShortcutScope extends StatelessWidget {
  const DocumentShortcutScope({
    super.key,
    required this.bindings,
    required this.child,
  });

  final Map<ShortcutActivator, VoidCallback> bindings;
  final Widget child;

  KeyEventResult _protectTextInput(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final focusedContext = FocusManager.instance.primaryFocus?.context;
    final editing =
        focusedContext?.widget is EditableText ||
        focusedContext?.findAncestorWidgetOfExactType<EditableText>() != null;
    if (editing && bindings.keys.any((key) => key.accepts(event, keyboard))) {
      // Unlike handled, this stops document callbacks but allows native IME
      // delivery. No focus listener or rebuild is needed for keyboard dispatch.
      return KeyEventResult.skipRemainingHandlers;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: bindings,
    child: Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _protectTextInput,
      child: child,
    ),
  );
}
