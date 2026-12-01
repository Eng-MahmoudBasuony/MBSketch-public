import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../editor/application/editor_cubit.dart';
import 'scene_settings_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../focus/domain/focus_effect.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/dialog_completion.dart';
import '../../../design_system/presentation/settings/settings_form_fields.dart';
import '../../../design_system/presentation/settings/settings_widgets.dart';

Future<void> showSceneSettingsDialog(
  BuildContext context, {
  required EditorCubit editor,
  required Future<Scene?> Function(Scene scene, {CameraMove? original})
  openCamera,
  required Future<void> Function() openVoiceover,
}) async {
  final draft = SceneSettingsCubit(editor);
  final route = DialogRoute<void>(
    context: context,
    builder: (ctx) => BlocBuilder<SceneSettingsCubit, SceneSettingsState>(
      bloc: draft,
      builder: (ctx, state) => SettingsDialog(
        title: const LText('Scene Settings'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: state.scene.name,
                  decoration: InputDecoration(labelText: ctx.tr('Scene name')),
                  onChanged: (v) => draft.update(state.scene.copyWith(name: v)),
                ),
                const SizedBox(height: 12),
                SettingsIndexedChoice(
                  'Outgoing Transition',
                  state.scene.transitionOverride,
                  ['Inherit', 'None', 'Crossfade', 'Wipe'],
                  (v) =>
                      draft.update(state.scene.copyWith(transitionOverride: v)),
                ),
                settingsNumberField(
                  'Hold after drawing (s)',
                  state.scene.holdDuration,
                  (v) => draft.update(state.scene.copyWith(holdDuration: v)),
                ),
                const LText(
                  'Keep the completed scene visible while narration continues. 0 adds no extra time.',
                ),
                if (state.error != null)
                  Text(
                    ctx.tr(state.error!),
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                  ),
                const SettingsSection('Camera and voice'),
                for (final camera in state.scene.cameras.where(
                  (c) => FocusEffect.of(c) == null || FocusEffect.isFirst(c),
                ))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: Theme.of(ctx).colorScheme.outlineVariant,
                        ),
                      ),
                      leading: const Icon(Icons.videocam_outlined),
                      title: Text(
                        FocusEffect.of(camera) != null
                            ? ctx.tr(
                                camera.enabled
                                    ? 'Focus on selection'
                                    : 'Focus disabled',
                              )
                            : ctx.tr('Camera {start}s → {end}s', {
                                'start': camera.start,
                                'end': camera.end,
                              }),
                      ),
                      subtitle: Text('${camera.fromZoom}× → ${camera.toZoom}×'),
                      trailing: IconButton(
                        tooltip: ctx.tr('Delete'),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => draft.update(
                          state.scene.copyWith(
                            cameras: FocusEffect.of(camera) == null
                                ? state.scene.cameras
                                      .where((c) => c.id != camera.id)
                                      .toList()
                                : FocusEffect.remove(
                                    state.scene,
                                    FocusEffect.of(camera)!.id,
                                  ),
                          ),
                        ),
                      ),
                      onTap: () async {
                        final original = draft.state.scene;
                        final updated = await openCamera(
                          state.scene,
                          original: camera,
                        );
                        if (updated != null &&
                            identical(original, draft.state.scene)) {
                          draft.update(updated);
                        }
                      },
                    ),
                  ),
                SettingsAction(
                  onTap: () async {
                    final updated = await openCamera(state.scene);
                    if (updated != null && ctx.mounted) {
                      draft.update(updated);
                    }
                  },
                  icon: Icons.add_rounded,
                  label: ctx.tr('Add Camera Effect'),
                ),
                SettingsAction(
                  onTap: () async {
                    await openVoiceover();
                    if (ctx.mounted) draft.update(draft.state.scene);
                  },
                  icon: Icons.mic_none_rounded,
                  label:
                      editor.state.scene.voiceover?.name ??
                      ctx.tr('Scene Voiceover'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: state.finished
                ? null
                : () {
                    if (draft.cancel()) Navigator.pop(ctx);
                  },
            child: const LText('Cancel'),
          ),
          FilledButton(
            onPressed: state.finished
                ? null
                : () {
                    if (draft.apply()) Navigator.pop(ctx);
                  },
            child: const LText('Apply'),
          ),
        ],
      ),
    ),
  );
  try {
    final popped = Navigator.of(context).push(route);
    await waitForDialogCompletion(route, popped);
  } finally {
    await draft.close();
  }
}
