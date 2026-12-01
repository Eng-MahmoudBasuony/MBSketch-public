import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../l10n/app_strings.dart';

/// Native menu presentation uses the editor's existing commands and state.
/// Text fields retain their own editing Actions, including those in dialogs.
class NativeAppMenu extends StatefulWidget {
  const NativeAppMenu({
    super.key,
    required this.commands,
    required this.child,
    this.commandScopeActive,
  });
  final Map<String, VoidCallback?> commands;
  final Widget child;

  /// A root-hosted menu can represent a different active document route.
  /// Null retains the established route-current policy for drawing consumers.
  final bool? commandScopeActive;
  @override
  State<NativeAppMenu> createState() => _NativeAppMenuState();
}

class _NativeAppMenuState extends State<NativeAppMenu> {
  List<PlatformMenuItem> _menus = const [];
  String? _signature;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_focusChanged);
  }

  void _focusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_focusChanged);
    super.dispose();
  }

  static const textIntents = <String, Intent>{
    'Undo': UndoTextIntent(SelectionChangedCause.keyboard),
    'Redo': RedoTextIntent(SelectionChangedCause.keyboard),
    'Copy': CopySelectionTextIntent.copy,
    'Cut': CopySelectionTextIntent.cut(SelectionChangedCause.keyboard),
    'Paste': PasteTextIntent(SelectionChangedCause.keyboard),
    'Select All': SelectAllTextIntent(SelectionChangedCause.keyboard),
  };

  // A focus attachment can outlive deactivation until the frame is finalized.
  // mounted alone is still true then. Read the render tree without performing
  // an ancestor lookup, and only use focus contexts still attached to the view.
  BuildContext? _attachedFocusContext() {
    final target = FocusManager.instance.primaryFocus?.context;
    return target is Element &&
            target.mounted &&
            target.renderObject?.attached == true
        ? target
        : null;
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.macOS) {
      return widget.child;
    }
    final focusContext = _attachedFocusContext();
    final focusReady =
        focusContext != null ||
        FocusManager.instance.primaryFocus?.context == null;
    final editingText =
        focusContext?.findAncestorStateOfType<EditableTextState>() != null;
    final rootActive =
        widget.commandScopeActive ??
        (ModalRoute.of(context)?.isCurrent ?? true);
    PlatformMenuItem item(
      String label, {
      LogicalKeyboardKey? key,
      bool shift = false,
    }) {
      final intent = textIntents[label];
      final textAction = editingText && intent != null;
      final graphicOnly = {
        'Duplicate',
        'Delete',
        'Group',
        'Ungroup',
      }.contains(label);
      final callback = rootActive && focusReady && !(editingText && graphicOnly)
          ? widget.commands[label]
          : null;
      return PlatformMenuItem(
        label: context.localizeMessage(label),
        shortcut: key == null
            ? null
            : SingleActivator(key, meta: true, shift: shift),
        onSelected: textAction
            ? () {
                if (!mounted) return;
                final target = _attachedFocusContext();
                if (target?.findAncestorStateOfType<EditableTextState>() !=
                    null) {
                  Actions.maybeInvoke(target!, intent);
                }
              }
            : callback == null
            ? null
            : () => widget.commands[label]?.call(),
      );
    }

    PlatformProvidedMenuItem native(PlatformProvidedMenuItemType type) =>
        PlatformProvidedMenuItem(type: type);
    final signature =
        '${Localizations.localeOf(context)}|$rootActive|$focusReady|$editingText|${widget.commands.entries.where((e) => e.value != null).map((e) => e.key).join(',')}';
    if (_signature != signature) {
      _signature = signature;
      _menus = [
        PlatformMenu(
          label: 'MBSketch',
          menus: [
            item('About MBSketch'),
            item('What’s New'),
            PlatformMenuItemGroup(
              members: [
                item('Project Settings', key: LogicalKeyboardKey.comma),
              ],
            ),
            native(PlatformProvidedMenuItemType.servicesSubmenu),
            PlatformMenuItemGroup(
              members: [
                native(PlatformProvidedMenuItemType.hide),
                native(PlatformProvidedMenuItemType.hideOtherApplications),
                native(PlatformProvidedMenuItemType.showAllApplications),
              ],
            ),
            native(PlatformProvidedMenuItemType.quit),
          ],
        ),
        PlatformMenu(
          label: context.l10n.file,
          menus: [
            item('New Project', key: LogicalKeyboardKey.keyN),
            item('Open Project', key: LogicalKeyboardKey.keyO),
            if (widget.commands.containsKey('Video annotation'))
              item('Video annotation'),
            if (widget.commands.containsKey('Import video'))
              item('Import video'),
            PlatformMenuItemGroup(
              members: [
                item('Save Project', key: LogicalKeyboardKey.keyS),
                item(
                  'Save a New Copy',
                  key: LogicalKeyboardKey.keyS,
                  shift: true,
                ),
                item('Close Project', key: LogicalKeyboardKey.keyW),
              ],
            ),
            item('Project Settings'),
            item('Scene Settings'),
            item('Unify narration loudness'),
            item('Export', key: LogicalKeyboardKey.keyE, shift: true),
          ],
        ),
        PlatformMenu(
          label: context.l10n.edit,
          menus: [
            item('Undo', key: LogicalKeyboardKey.keyZ),
            item('Redo', key: LogicalKeyboardKey.keyZ, shift: true),
            PlatformMenuItemGroup(
              members: [
                item('Cut', key: LogicalKeyboardKey.keyX),
                item('Copy', key: LogicalKeyboardKey.keyC),
                item('Paste', key: LogicalKeyboardKey.keyV),
                item('Select All', key: LogicalKeyboardKey.keyA),
              ],
            ),
            item('Duplicate', key: LogicalKeyboardKey.keyD),
            item('Delete'),
            PlatformMenuItemGroup(members: [item('Group'), item('Ungroup')]),
          ],
        ),
        PlatformMenu(
          label: context.l10n.view,
          menus: [
            item('Zoom In', key: LogicalKeyboardKey.equal),
            item('Zoom Out', key: LogicalKeyboardKey.minus),
            item('Zoom to Fit', key: LogicalKeyboardKey.digit0),
            item('Zoom to Selection'),
            PlatformMenuItemGroup(
              members: [item('Preview'), item('Stop Preview')],
            ),
            PlatformMenu(
              label: context.l10n.appearance,
              menus: [item('light'), item('dark'), item('system')],
            ),
            PlatformMenu(
              label: context.l10n.language,
              menus: [item('English'), item('العربية')],
            ),
            native(PlatformProvidedMenuItemType.toggleFullScreen),
          ],
        ),
        PlatformMenu(
          label: context.l10n.window,
          menus: [
            native(PlatformProvidedMenuItemType.minimizeWindow),
            native(PlatformProvidedMenuItemType.zoomWindow),
            native(PlatformProvidedMenuItemType.arrangeWindowsInFront),
          ],
        ),
        PlatformMenu(
          label: context.l10n.help,
          menus: [item('About MBSketch'), item('What’s New')],
        ),
      ];
    }
    return PlatformMenuBar(menus: _menus, child: widget.child);
  }
}
