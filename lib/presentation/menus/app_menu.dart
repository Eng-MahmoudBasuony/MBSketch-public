import 'package:flutter/material.dart';

/// Shared application menu surface. Flutter retains focus traversal, dismissal,
/// route placement and keyboard activation; commands stay with their owners.
class AppMenuButton<T> extends StatelessWidget {
  const AppMenuButton({
    super.key,
    this.tooltip,
    this.icon,
    this.child,
    required this.itemBuilder,
    required this.onSelected,
  });
  final String? tooltip;
  final Widget? icon;
  final Widget? child;
  final PopupMenuItemBuilder<T> itemBuilder;
  final PopupMenuItemSelected<T> onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<T>(
    tooltip: tooltip,
    icon: icon,
    position: PopupMenuPosition.under,
    offset: const Offset(0, 8),
    constraints: const BoxConstraints(minWidth: 224, maxWidth: 320),
    shape: menuShape(context),
    color: Theme.of(context).colorScheme.surface,
    elevation: 8,
    itemBuilder: itemBuilder,
    onSelected: onSelected,
    child: child,
  );
}

RoundedRectangleBorder menuShape(BuildContext context) =>
    RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .12),
      ),
    );

class AppMenuItem<T> extends PopupMenuItem<T> {
  AppMenuItem({
    super.key,
    super.value,
    super.enabled,
    required Widget child,
    bool selected = false,
  }) : super(
         height: 48,
         child: _MenuRow(
           value: value,
           selected: selected,
           enabled: enabled,
           label: child,
         ),
       );
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.value,
    required this.selected,
    required this.enabled,
    required this.label,
  });
  final Object? value;
  final bool selected;
  final bool enabled;
  final Widget label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final danger = value == 'delete';
    final color = !enabled
        ? colors.onSurface.withValues(alpha: .38)
        : danger
        ? colors.error
        : selected
        ? colors.primary
        : colors.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: selected ? colors.primary.withValues(alpha: .10) : null,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(_icon(value), size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: DefaultTextStyle.merge(
              style: TextStyle(
                color: color,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              child: label,
            ),
          ),
          const SizedBox(width: 16),
          if (selected) Icon(Icons.check_rounded, size: 18, color: color),
        ],
      ),
    );
  }
}

IconData _icon(Object? value) => switch (value) {
  'en' || 'ar' => Icons.translate_rounded,
  ThemeMode.system => Icons.brightness_auto_outlined,
  ThemeMode.light => Icons.light_mode_outlined,
  ThemeMode.dark => Icons.dark_mode_outlined,
  'new' => Icons.note_add_outlined,
  'open' => Icons.folder_open_rounded,
  'save' => Icons.save_outlined,
  'close' => Icons.close_rounded,
  'undo' => Icons.undo_rounded,
  'redo' => Icons.redo_rounded,
  'copy' => Icons.content_copy_rounded,
  'cut' => Icons.content_cut_rounded,
  'paste' => Icons.content_paste_rounded,
  'duplicate' => Icons.copy_all_outlined,
  'saveImage' => Icons.save_alt_rounded,
  'group' => Icons.workspaces_outline,
  'ungroup' => Icons.grid_view_rounded,
  'delete' => Icons.delete_outline_rounded,
  'rename' => Icons.drive_file_rename_outline,
  'settings' => Icons.tune_rounded,
  'preview' => Icons.play_circle_outline,
  'template' => Icons.bookmark_add_outlined,
  false => Icons.info_outline_rounded,
  true => Icons.auto_awesome_outlined,
  _ => Icons.radio_button_unchecked_rounded,
};

/// Form selector sharing the action-menu surface, including selected-state
/// treatment. FormField owns transient form state, not project state.
class AppMenuField<T> extends FormField<T> {
  AppMenuField({
    super.key,
    super.initialValue,
    required List<DropdownMenuItem<T>> items,
    required InputDecoration decoration,
    required ValueChanged<T?>? onChanged,
  }) : super(
         enabled: onChanged != null,
         builder: (field) {
           final selected = items.where((item) => item.value == field.value);
           final label = selected.isEmpty
               ? const SizedBox.shrink()
               : selected.first.child;
           final content = InputDecorator(
             decoration: decoration.copyWith(enabled: onChanged != null),
             child: Row(
               children: [
                 Expanded(child: label),
                 const SizedBox(width: 8),
                 const Icon(Icons.unfold_more_rounded, size: 20),
               ],
             ),
           );
           if (onChanged == null) return content;
           return AppMenuButton<T>(
             tooltip: decoration.labelText,
             onSelected: (value) {
               field.didChange(value);
               onChanged(value);
             },
             itemBuilder: (_) => [
               for (final item in items)
                 AppMenuItem<T>(
                   value: item.value,
                   enabled: item.enabled,
                   selected: item.value == field.value,
                   child: item.child,
                 ),
             ],
             child: content,
           );
         },
       );
  @override
  FormFieldState<T> createState() => _AppMenuFieldState<T>();
}

class _AppMenuFieldState<T> extends FormFieldState<T> {
  @override
  void didUpdateWidget(covariant AppMenuField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialValue != oldWidget.initialValue) {
      setValue(widget.initialValue);
    }
  }
}
