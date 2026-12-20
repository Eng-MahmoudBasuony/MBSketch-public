import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';

import '../../../../../core/document/domain/custom_hand_placement.dart';
import '../../../../../core/rendering/hand_rig.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/images/app_image.dart';
import '../../../data/calibration_preview.dart';

class HandCalibrationPreview extends StatefulWidget {
  const HandCalibrationPreview({
    super.key,
    required this.encodedImage,
    required this.value,
    required this.onChanged,
  });
  final String encodedImage;
  final CustomHandPlacement value;
  final ValueChanged<CustomHandPlacement> onChanged;
  @override
  State<HandCalibrationPreview> createState() => _HandCalibrationPreviewState();
}

class _HandCalibrationPreviewState extends State<HandCalibrationPreview> {
  Uint8List? bytes;
  double? aspect;
  @override
  void initState() {
    super.initState();
    decode();
  }

  @override
  void didUpdateWidget(HandCalibrationPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.encodedImage != widget.encodedImage) decode();
  }

  int generation = 0;

  Future<void> decode() async {
    final request = ++generation;
    bytes = null;
    aspect = null;
    final result = await compute(decodeCalibrationImage, widget.encodedImage);
    if (!mounted || generation != request) return;
    setState(() {
      bytes = result?.$1;
      aspect = result?.$2;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final value = widget.value;
    if (bytes == null || aspect == null) return const SizedBox.shrink();
    final sourceSize = value.sourceSize;
    final profile = sourceSize == null
        ? null
        : HandRig.imported(value, sourceSize)?.profile;
    final marker = IgnorePointer(
      child: Icon(Icons.circle, color: colors.primary, size: 8),
    );
    return SizedBox(
      height: 180,
      child: Center(
        child: AspectRatio(
          aspectRatio: aspect!,
          child: LayoutBuilder(
            builder: (context, bounds) => Semantics(
              label: context.l10n.penTipAlignment,
              child: GestureDetector(
                onTapUp: (details) => widget.onChanged(
                  CustomHandPlacement(
                    tipX: (details.localPosition.dx / bounds.maxWidth).clamp(
                      0,
                      1,
                    ),
                    tipY: (details.localPosition.dy / bounds.maxHeight).clamp(
                      0,
                      1,
                    ),
                    scale: value.scale,
                    fit: value.fit,
                    landmarks: value.landmarks,
                  ),
                ),
                child: ColoredBox(
                  color: colors.surfaceContainerHighest,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: AppImage.memory(
                          bytes!,
                          fit: BoxFit.fill,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.broken_image_outlined),
                        ),
                      ),
                      if (profile != null)
                        for (final point in [
                          profile.thumb.pad,
                          profile.index.pad,
                          profile.middle.pad,
                          profile.wrist,
                        ])
                          Positioned(
                            left:
                                point.dx /
                                    profile.size.width *
                                    bounds.maxWidth -
                                4,
                            top:
                                point.dy /
                                    profile.size.height *
                                    bounds.maxHeight -
                                4,
                            child: marker,
                          ),
                      Positioned(
                        left: bounds.maxWidth * value.tipX - 12,
                        top: bounds.maxHeight * value.tipY - 12,
                        child: IgnorePointer(
                          child: Icon(
                            Icons.my_location,
                            size: 24,
                            color: colors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
