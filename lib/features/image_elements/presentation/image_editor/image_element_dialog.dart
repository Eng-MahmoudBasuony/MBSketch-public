import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'image_editor_cubit.dart';
import 'widgets/image_crop_preview.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import '../../../design_system/presentation/settings/settings_widgets.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/typography/app_text.dart';

/// Edits a local draft. Cancel never changes project/history or source bytes.
class ImageElementDialog extends StatefulWidget {
  const ImageElementDialog({
    super.key,
    required this.graphic,
    required this.artworks,
  });
  final Graphic graphic;
  final ArtworkStore artworks;
  @override
  State<ImageElementDialog> createState() => _ImageElementDialogState();
}

class _ImageElementDialogState extends State<ImageElementDialog> {
  late final draft = ImageEditorCubit(widget.graphic, widget.artworks);
  late final original = widget.artworks.load(draft.previewGraphic);
  final scroll = ScrollController();

  @override
  void dispose() {
    scroll.dispose();
    unawaited(draft.close());
    super.dispose();
  }

  Future<void> apply() async {
    final prepared = await draft.apply();
    if (mounted && prepared != null) Navigator.pop(context, prepared);
  }

  Widget number(String label, double value, ValueChanged<double> changed) =>
      NumericField(label: label, value: value, onChanged: changed);
  Widget color(String label, String field, int fallback) => AppTextField.form(
    key: ValueKey('image-color-$field'),
    initialValue:
        '#${((draft.state.style[field] as int?) ?? fallback).toRadixString(16).padLeft(8, '0')}',
    textDirection: TextDirection.ltr,
    autovalidateMode: AutovalidateMode.onUserInteraction,
    validator: (text) => !draft.validColor(text ?? '')
        ? context.l10n.enterSixEightHexDigits
        : null,
    decoration: InputDecoration(
      labelText: context.localizeMessage(label),
      helperText: '#RRGGBB / #AARRGGBB',
    ),
    onChanged: (text) => draft.colorInput(field, text),
  );
  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ImageEditorCubit, ImageEditorState>(
    bloc: draft,
    builder: (context, state) {
      final crop = state.crop, style = state.style;
      return SettingsDialog(
        title: AppText(context.l10n.imageSettings),
        content: SizedBox(
          width: 600,
          child: Scrollbar(
            controller: scroll,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: scroll,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppText(context.l10n.dragOnOriginalImageCropOriginalKept),
                  const SizedBox(height: 12),
                  ImageCropPreview(
                    artwork: original,
                    crop: crop,
                    onChanged: draft.crop,
                  ),
                  AppButton.textIcon(
                    onPressed: draft.resetCrop,
                    icon: const Icon(Icons.crop_free),
                    label: AppText(context.l10n.resetCrop),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: number(
                          'Crop left (%)',
                          crop.left * 100,
                          draft.cropLeft,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: number(
                          'Crop top (%)',
                          crop.top * 100,
                          draft.cropTop,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: number(
                          'Crop width (%)',
                          crop.width * 100,
                          draft.cropWidth,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: number(
                          'Crop height (%)',
                          crop.height * 100,
                          draft.cropHeight,
                        ),
                      ),
                    ],
                  ),
                  AppText(
                    context
                        .l10n
                        .lockImageLayersThenUsePenLineArrowToolAboveItAnnotations,
                  ),
                  const SettingsSection('Image timing'),
                  Row(
                    children: [
                      Expanded(
                        child: number('Delay (s)', state.delay, draft.delay),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: number(
                          'Duration (s)',
                          state.duration,
                          draft.duration,
                        ),
                      ),
                    ],
                  ),
                  DropdownButtonFormField<String>(
                    initialValue:
                        style['entrance'] as String? ??
                        (style['fadeIn'] == true ? 'fadeIn' : 'instant'),
                    decoration: InputDecoration(
                      labelText: context.l10n.entranceStyle,
                    ),
                    items: [
                      for (final entry in {
                        'instant': context.l10n.instant,
                        'handDrawn': context.l10n.imageReveal,
                        'fadeIn': context.l10n.fade,
                        'popIn': context.l10n.pop,
                      }.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: AppText(context.localizeMessage(entry.value)),
                        ),
                    ],
                    onChanged: draft.entrance,
                  ),
                  AppText(
                    context
                        .l10n
                        .imagesFollowDrawingOrderRemainVisibleUntilSceneEndsDurationControlsEntrance,
                  ),
                  const SettingsSection('Image frame and background'),
                  number(
                    'Image padding (px)',
                    (style['padding'] as num).toDouble(),
                    draft.padding,
                  ),
                  number(
                    'Corner radius (px)',
                    (style['radius'] as num).toDouble(),
                    draft.radius,
                  ),
                  number(
                    'Frame width (px)',
                    (style['borderWidth'] as num).toDouble(),
                    draft.borderWidth,
                  ),
                  color('Frame color', 'borderColor', 0xff000000),
                  SwitchListTile(
                    title: AppText(context.l10n.imageBackground),
                    value: style['backgroundColor'] != null,
                    onChanged: draft.background,
                  ),
                  if (style['backgroundColor'] != null)
                    color('Background color', 'backgroundColor', 0xffffffff),
                  if (state.preparationFailed)
                    AppText(
                      context.l10n.couldNotApplyImageSettings,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          AppButton.text(
            onPressed: state.applying ? null : () => Navigator.pop(context),
            child: AppText(context.l10n.cancel),
          ),
          AppButton.primary(
            onPressed: state.canApply ? apply : null,
            child: AppText(context.l10n.apply),
          ),
        ],
      );
    },
  );
}
