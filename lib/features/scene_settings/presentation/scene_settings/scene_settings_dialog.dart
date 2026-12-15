import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../editor/domain/document/editor_cubit.dart';
import 'scene_settings_cubit.dart';
import 'widgets/scene_camera_effect_tile.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/dialog_completion.dart';
import '../../../design_system/presentation/settings/settings_form_fields.dart';
import '../../../design_system/presentation/settings/settings_widgets.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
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
  Future<void> editCamera({CameraMove? original}) async {
    final request = draft.beginCameraEdit();
    if (request == null) return;
    try {
      final updated = await openCamera(request.scene, original: original);
      draft.completeCameraEdit(request, updated);
    } finally {
      draft.cancelCameraEdit(request);
    }
  }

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
                  onChanged: draft.rename,
                ),
                const SizedBox(height: 12),
                SettingsIndexedChoice(
                  'Outgoing Transition',
                  state.scene.transitionOverride,
                  ['Inherit', 'None', 'Crossfade', 'Wipe'],
                  draft.transition,
                ),
                settingsNumberField(
                  'Hold after drawing (s)',
                  state.scene.holdDuration,
                  draft.hold,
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
                for (final item in state.cameraEffects)
                  SceneCameraEffectTile(
                    item: item,
                    onDelete: () => draft.removeCamera(item.camera),
                    onEdit: () => editCamera(original: item.camera),
                  ),
                SettingsAction(
                  onTap: editCamera,
                  icon: Icons.add_rounded,
                  label: ctx.l10n.addCameraEffect,
                ),
                SettingsAction(
                  onTap: () async {
                    await openVoiceover();
                    if (ctx.mounted) draft.narrationEdited();
                  },
                  icon: Icons.mic_none_rounded,
                  label: state.narrationName ?? ctx.l10n.sceneVoiceover,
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
