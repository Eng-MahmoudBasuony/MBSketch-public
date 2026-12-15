import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Expand each document command for both macOS and Control keyboards.
/// Each editor mode supplies only the commands that it can currently handle.
Map<ShortcutActivator, VoidCallback> documentShortcuts({
  required Map<LogicalKeyboardKey, VoidCallback> commands,
  Map<LogicalKeyboardKey, VoidCallback> shiftedCommands = const {},
  required Map<LogicalKeyboardKey, VoidCallback> plainKeys,
}) {
  final bindings = <ShortcutActivator, VoidCallback>{};

  void bindCommands(
    Map<LogicalKeyboardKey, VoidCallback> actions, {
    required bool shift,
  }) {
    for (final action in actions.entries) {
      for (final meta in [true, false]) {
        final shortcut = SingleActivator(
          action.key,
          meta: meta,
          control: !meta,
          shift: shift,
        );
        bindings[shortcut] = action.value;
      }
    }
  }

  bindCommands(commands, shift: false);
  bindCommands(shiftedCommands, shift: true);
  for (final action in plainKeys.entries) {
    bindings[SingleActivator(action.key)] = action.value;
  }
  return bindings;
}
