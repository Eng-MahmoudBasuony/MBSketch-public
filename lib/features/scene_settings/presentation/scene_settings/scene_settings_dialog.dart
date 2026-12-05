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
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/typography/app_text.dart';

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
        title: AppText(ctx.l10n.sceneSettings),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppTextField.form(
                  initialValue: state.scene.name,
                  decoration: InputDecoration(labelText: ctx.l10n.sceneName),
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
                AppText(
                  ctx
                      .l10n
                      .keepCompletedSceneVisibleWhileNarrationContinues0AddsNoExtraTime,
                ),
                if (state.error != null)
                  AppText(
                    ctx.localizeMessage(state.error!),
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
                      title: AppText(
                        FocusEffect.of(camera) != null
                            ? (camera.enabled
                                  ? ctx.l10n.focusOnSelection
                                  : ctx.l10n.focusDisabled)
                            : ctx.l10n.cameraTimeRange(
                                camera.start,
                                camera.end,
                              ),
                      ),
                      subtitle: AppText(
                        '${camera.fromZoom}× → ${camera.toZoom}×',
                      ),
                      trailing: AppIconButton(
                        tooltip: ctx.l10n.delete,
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
                  label: ctx.l10n.addCameraEffect,
                ),
                SettingsAction(
                  onTap: () async {
                    await openVoiceover();
                    if (ctx.mounted) draft.update(draft.state.scene);
                  },
                  icon: Icons.mic_none_rounded,
                  label:
                      editor.state.scene.voiceover?.name ??
                      ctx.l10n.sceneVoiceover,
                ),
              ],
            ),
          ),
        ),
        actions: [
          AppButton.text(
            onPressed: state.finished
                ? null
                : () {
                    if (draft.cancel()) Navigator.pop(ctx);
                  },
            child: AppText(ctx.l10n.cancel),
          ),
          AppButton.primary(
            onPressed: state.finished
                ? null
                : () {
                    if (draft.apply()) Navigator.pop(ctx);
                  },
            child: AppText(ctx.l10n.apply),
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
