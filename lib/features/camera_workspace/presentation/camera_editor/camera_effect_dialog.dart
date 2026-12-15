import 'package:flutter/material.dart';

import '../../domain/camera_edit_validation.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/renderer.dart';
import '../../../../l10n/app_strings.dart';
import 'widgets/camera_frame_editor.dart';
import '../../../design_system/presentation/settings/settings_form_fields.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';

Future<CameraMove?> showCameraEffectDialog(
  BuildContext context, {
  required EditorCubit editor,
  required DoodleRenderer renderer,
  CameraMove? original,
  Scene? sceneOverride,
}) async {
  final size = editor.state.project.settings.size;
  final c =
      original ??
      CameraMove(
        fromX: size.width / 2,
        fromY: size.height / 2,
        toX: size.width / 2,
        toY: size.height / 2,
      );
  final values = c.toJson();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AppDialog.alert(
        title: AppText(ctx.l10n.cameraEffect),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (editor.state.plan case final plan?) ...[
                  for (final (prefix, label) in [
                    ('Start', 'Start frame · drag to set focus'),
                    ('End', 'End frame · drag to set focus'),
                  ]) ...[
                    if (prefix == 'End') const SizedBox(height: 12),
                    AppText(ctx.localizeMessage(label)),
                    CameraFrameEditor(
                      plan: plan,
                      renderer: renderer,
                      sceneIndex: editor.state.sceneIndex,
                      focus: Offset(
                        number(values['${prefix}FocusX']),
                        number(values['${prefix}FocusY']),
                      ),
                      zoom: number(values['${prefix}Zoom'], 1),
                      onChanged: (point) => refresh(() {
                        values['${prefix}FocusX'] = point.dx;
                        values['${prefix}FocusY'] = point.dy;
                      }),
                    ),
                  ],
                ],
                for (final (key, label) in [
                  ('StartTime', 'Start time (s)'),
                  ('EndTime', 'End time (s)'),
                  ('StartFocusX', 'Start focus X'),
                  ('StartFocusY', 'Start focus Y'),
                  ('StartZoom', 'Start zoom'),
                  ('EndFocusX', 'End focus X'),
                  ('EndFocusY', 'End focus Y'),
                  ('EndZoom', 'End zoom'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: settingsNumberField(
                      label,
                      number(values[key]),
                      (v) => values[key] = v,
                    ),
                  ),
                SettingsIndexedChoice('Easing', values['Easing'], [
                  'Linear',
                  'Ease In',
                  'Ease Out',
                  'Ease In Out',
                ], (v) => refresh(() => values['Easing'] = v)),
              ],
            ),
          ),
        ),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.pop(ctx, false),
            child: AppText(ctx.l10n.cancel),
          ),
          AppButton.elevated(
            onPressed: () => Navigator.pop(ctx, true),
            child: AppText(ctx.l10n.apply),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return null;
  return validateCameraEdit(values, sceneOverride ?? editor.state.scene);
}
