import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../editor/domain/document/editor_cubit.dart';
import '../../../../../core/document/domain/project.dart';
import 'layer_header.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// One mounted row observes only its own selection bit. Its immutable artwork,
/// actions and drag index remain stable until the committed graphics change.
class LayerSelectionRow extends StatelessWidget {
  const LayerSelectionRow({
    super.key,
    required this.editor,
    required this.graphic,
    required this.index,
    required this.position,
    required this.anchor,
    required this.canReorder,
    required this.onSelect,
  });
  final EditorCubit editor;
  final Graphic graphic;
  final int index, position;
  final GlobalKey anchor;
  final bool canReorder;
  final ValueChanged<bool> onSelect;

  @override
  Widget build(BuildContext context) {
    final header = LayerHeader(
      graphic: graphic,
      artworks: editor.artworks,
      index: index,
      compact: true,
      canReorder: canReorder,
      onLock: () =>
          editor.updateGraphic(graphic.copyWith(locked: !graphic.locked)),
      onVisibility: () =>
          editor.updateGraphic(graphic.copyWith(visible: !graphic.visible)),
    );
    return BlocSelector<EditorCubit, EditorState, bool>(
      bloc: editor,
      selector: (state) => state.selection.contains(graphic.id),
      builder: (context, active) {
        final theme = Theme.of(context), colors = theme.colorScheme;
        return Card(
          key: ValueKey(graphic.id),
          margin: const EdgeInsets.only(bottom: 4),
          elevation: 0,
          color: active
              ? colors.primary.withValues(alpha: .10)
              : colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(7),
            side: BorderSide(
              color: active ? colors.primary : colors.outlineVariant,
            ),
          ),
          child: InkWell(
            onTap: () => onSelect(false),
            borderRadius: BorderRadius.circular(7),
            child: SizedBox(
              key: anchor,
              height:
                  48 * math.max(1.0, MediaQuery.textScalerOf(context).scale(1)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  textDirection: TextDirection.ltr,
                  children: [
                    SizedBox(
                      width: 24,
                      child: Checkbox(
                        value: active,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        onChanged: (_) => onSelect(true),
                      ),
                    ),
                    Expanded(child: header),
                    SizedBox(
                      width: 20,
                      child: AppText(
                        '$position',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
