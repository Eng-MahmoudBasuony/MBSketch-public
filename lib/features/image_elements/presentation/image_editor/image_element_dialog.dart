import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../application/image_edit_preparation.dart';
import '../../../../core/document/domain/image_element.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/document/domain/raster_artwork.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../l10n/app_strings.dart';
import '../../../layers/presentation/layer_panel/widgets/layer_header.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import '../../../design_system/presentation/settings/settings_widgets.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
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
  late final data = rasterArtwork(widget.graphic)!;
  late Rect crop = rasterCrop(data);
  late final original = widget.artworks.load(
    widget.graphic.copyWith(
      sourceJson: freezeSource({
        ...widget.graphic.sourceJson,
        rasterArtworkKey: {
          ...data,
          'crop': [0, 0, 1, 1],
        },
        imageElementKey: const ImageElement().toJson(),
      }),
    ),
  );
  late Map<String, dynamic> style = ImageElement.of(widget.graphic)!.toJson();
  late double delay = widget.graphic.delay, duration = widget.graphic.duration;
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Offset? anchor;
  bool applying = false;
  String? error;
  final invalidColors = <String>{};

  Graphic draft() => widget.graphic.copyWith(
    delay: delay,
    duration: duration,
    sourceJson: freezeSource({
      ...widget.graphic.sourceJson,
      rasterArtworkKey: {
        ...data,
        'crop': [crop.left, crop.top, crop.width, crop.height],
      },
      imageElementKey: style,
    }),
  );
  Future<void> apply() async {
    if (applying || invalidColors.isNotEmpty) return;
    setState(() {
      applying = true;
      error = null;
    });
    try {
      final prepared = await prepareImageEdit(draft(), widget.artworks);
      if (mounted) {
        Navigator.pop(context, prepared);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          applying = false;
          error = 'Could not apply image settings';
        });
      }
    }
  }

  Widget number(String label, double value, ValueChanged<double> changed) =>
      NumericField(
        label: label,
        value: value,
        onChanged: (v) => setState(() => changed(v)),
      );
  Widget color(String label, String field, int fallback) => AppTextField.form(
    key: ValueKey('image-color-$field'),
    initialValue:
        '#${((style[field] as int?) ?? fallback).toRadixString(16).padLeft(8, '0')}',
    textDirection: TextDirection.ltr,
    autovalidateMode: AutovalidateMode.onUserInteraction,
    validator: (text) => _parseImageColor(text ?? '') == null
        ? context.l10n.enterSixEightHexDigits
        : null,
    decoration: InputDecoration(
      labelText: context.localizeMessage(label),
      helperText: '#RRGGBB / #AARRGGBB',
    ),
    onChanged: (text) => setState(() {
      final value = _parseImageColor(text);
      if (value == null) {
        invalidColors.add(field);
      } else {
        invalidColors.remove(field);
        style[field] = value;
      }
    }),
  );
  @override
  Widget build(BuildContext context) => SettingsDialog(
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
              FutureBuilder<Artwork>(
                future: original,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return AppText(context.l10n.couldNotLoadImage);
                  }
                  if (!snapshot.hasData) {
                    return const AppLinearProgressIndicator();
                  }
                  final art = snapshot.data!;
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final width = math.min(
                        constraints.maxWidth,
                        280 * art.size.aspectRatio,
                      );
                      final size = Size(width, width / art.size.aspectRatio);
                      Offset point(Offset p) => Offset(
                        (p.dx / size.width).clamp(0, 1),
                        (p.dy / size.height).clamp(0, 1),
                      );
                      void updateCrop(Offset position) {
                        if (anchor == null) return;
                        final next = Rect.fromPoints(anchor!, point(position));
                        if (next.width >= .01 && next.height >= .01) {
                          setState(() => crop = next);
                        }
                      }

                      return Center(
                        child: SizedBox.fromSize(
                          size: size,
                          child: GestureDetector(
                            key: const ValueKey('image-crop-preview'),
                            onPanDown: (d) => anchor = point(d.localPosition),
                            onPanStart: (d) => updateCrop(d.localPosition),
                            onPanUpdate: (d) => updateCrop(d.localPosition),
                            onPanEnd: (_) => anchor = null,
                            onPanCancel: () => anchor = null,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                CustomPaint(
                                  painter: LayerThumbnailPainter(art),
                                ),
                                CustomPaint(
                                  painter: _CropPainter(
                                    crop,
                                    Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
              AppButton.textIcon(
                onPressed: () =>
                    setState(() => crop = const Rect.fromLTWH(0, 0, 1, 1)),
                icon: const Icon(Icons.crop_free),
                label: AppText(context.l10n.resetCrop),
              ),
              Row(
                children: [
                  Expanded(
                    child: number(
                      'Crop left (%)',
                      crop.left * 100,
                      (v) => crop = Rect.fromLTWH(
                        (v / 100).clamp(0, 1 - crop.width),
                        crop.top,
                        crop.width,
                        crop.height,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: number(
                      'Crop top (%)',
                      crop.top * 100,
                      (v) => crop = Rect.fromLTWH(
                        crop.left,
                        (v / 100).clamp(0, 1 - crop.height),
                        crop.width,
                        crop.height,
                      ),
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
                      (v) => crop = Rect.fromLTWH(
                        crop.left,
                        crop.top,
                        (v / 100).clamp(.01, 1 - crop.left),
                        crop.height,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: number(
                      'Crop height (%)',
                      crop.height * 100,
                      (v) => crop = Rect.fromLTWH(
                        crop.left,
                        crop.top,
                        crop.width,
                        (v / 100).clamp(.01, 1 - crop.top),
                      ),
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
                    child: number(
                      'Delay (s)',
                      delay,
                      (v) => delay = v.clamp(0, 3600),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: number(
                      'Duration (s)',
                      duration,
                      (v) => duration = v.clamp(0, 3600),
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
                onChanged: (value) => setState(() {
                  style['entrance'] = value;
                  style['fadeIn'] = value == 'fadeIn';
                }),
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
                (v) => style['padding'] = v.clamp(0, 1000),
              ),
              number(
                'Corner radius (px)',
                (style['radius'] as num).toDouble(),
                (v) => style['radius'] = v.clamp(0, 1000),
              ),
              number(
                'Frame width (px)',
                (style['borderWidth'] as num).toDouble(),
                (v) => style['borderWidth'] = v.clamp(0, 100),
              ),
              color('Frame color', 'borderColor', 0xff000000),
              SwitchListTile(
                title: AppText(context.l10n.imageBackground),
                value: style['backgroundColor'] != null,
                onChanged: (v) => setState(() {
                  style['backgroundColor'] = v ? 0xffffffff : null;
                  invalidColors.remove('backgroundColor');
                }),
              ),
              if (style['backgroundColor'] != null)
                color('Background color', 'backgroundColor', 0xffffffff),
              if (error != null)
                AppText(
                  context.localizeMessage(error!),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      AppButton.text(
        onPressed: applying ? null : () => Navigator.pop(context),
        child: AppText(context.l10n.cancel),
      ),
      AppButton.primary(
        onPressed: applying || invalidColors.isNotEmpty ? null : apply,
        child: AppText(context.l10n.apply),
      ),
    ],
  );
}

class _CropPainter extends CustomPainter {
  const _CropPainter(this.crop, this.color);
  final Rect crop;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      crop.left * size.width,
      crop.top * size.height,
      crop.width * size.width,
      crop.height * size.height,
    );
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(rect);
    canvas.drawPath(outside, Paint()..color = Colors.black54);
    canvas.drawRect(
      rect,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_CropPainter old) =>
      crop != old.crop || color != old.color;
}

/// Parse a complete color buffer only; partial/invalid edits never replace
/// the last valid draft color or silently allow Apply.
int? _parseImageColor(String text) {
  final hex = text.trim().replaceFirst(RegExp(r'^#'), '');
  if (!RegExp(r'^(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$').hasMatch(hex)) {
    return null;
  }
  final value = int.parse(hex, radix: 16);
  return hex.length == 6 ? value | 0xff000000 : value;
}
