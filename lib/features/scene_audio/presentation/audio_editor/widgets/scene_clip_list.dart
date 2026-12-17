import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../scene_audio_cubit.dart';
import '../../../../../core/document/domain/project.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';

class SceneClipList extends StatelessWidget {
  const SceneClipList({
    super.key,
    required this.state,
    required this.selected,
    required this.reorder,
    required this.select,
    required this.trim,
    required this.remove,
    required this.replace,
  });
  final SceneAudioState state;
  final String? selected;
  final void Function(int, int) reorder;
  final ValueChanged<String> select;
  final ValueChanged<String> trim;
  final ValueChanged<SceneAudioClip> remove;
  final ValueChanged<SceneAudioClip> replace;
  @override
  Widget build(BuildContext context) {
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: state.clips.length,
      onReorderItem: reorder,
      itemBuilder: (context, i) {
        final c = state.clips[i];
        return ListTile(
          key: ValueKey(c.id),
          selected: c.id == selected,
          leading: ReorderableDragStartListener(
            index: i,
            enabled: !state.busy,
            child: Icon(
              Icons.drag_handle,
              semanticLabel: context.l10n.reorderAudioClips,
            ),
          ),
          title: AppText(c.clip.name),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIconButton(
                tooltip: context.l10n.editAudio,
                icon: const Icon(Icons.content_cut),
                onPressed: state.busy || c.sourceDuration <= 0
                    ? null
                    : () => trim(c.id),
              ),
              AppIconButton(
                tooltip: context.l10n.replaceAudio,
                icon: const Icon(Icons.swap_horiz),
                onPressed: state.busy ? null : () => replace(c),
              ),
              AppIconButton(
                tooltip: context.l10n.removeAudio,
                icon: Icon(
                  Icons.delete_outline,
                  color: Theme.of(context).colorScheme.error,
                ),
                onPressed: state.busy ? null : () => remove(c),
              ),
            ],
          ),
          subtitle: AppText(
            context.l10n.startsAtSDurationS(
              c.start.toStringAsFixed(2),
              c.duration.toStringAsFixed(2),
            ),
          ),
          onTap: state.busy ? null : () => select(c.id),
        );
      },
    );
  }
}
