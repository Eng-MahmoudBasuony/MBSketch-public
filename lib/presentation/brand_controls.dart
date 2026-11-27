import 'package:flutter/material.dart';

import '../domain/project.dart';
import '../engine/brand_signature.dart';
import '../engine/board_background_painter.dart';
import '../l10n/app_strings.dart';

class BrandControls extends StatelessWidget {
  const BrandControls({
    super.key,
    required this.settings,
    required this.onChanged,
  });
  final ProjectSettings settings;
  final ValueChanged<ProjectSettings> onChanged;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: const LText('Show my logo'),
        subtitle: const LText(
          'A subtle signature in preview and export. Artwork stays above it.',
        ),
        value: settings.showBrand,
        onChanged: (value) => onChanged(settings.copyWith(showBrand: value)),
      ),
      if (settings.showBrand) ...[
        DropdownButton<String>(
          value: settings.brandCorner,
          items: [
            for (final entry in const {
              'bottomRight': 'Bottom right',
              'bottomLeft': 'Bottom left',
              'topRight': 'Top right',
              'topLeft': 'Top left',
            }.entries)
              DropdownMenuItem(value: entry.key, child: LText(entry.value)),
          ],
          onChanged: (value) {
            if (value != null) onChanged(settings.copyWith(brandCorner: value));
          },
        ),
        FutureBuilder<void>(
          future: BrandSignature.ensureLoaded(),
          builder: (context, snapshot) => AspectRatio(
            aspectRatio: settings.size.aspectRatio,
            child: CustomPaint(
              painter: _BrandPreview(
                settings,
                snapshot.connectionState == ConnectionState.done,
              ),
            ),
          ),
        ),
      ],
    ],
  );
}

class _BrandPreview extends CustomPainter {
  _BrandPreview(this.settings, this.ready);
  final ProjectSettings settings;
  final bool ready;
  @override
  void paint(Canvas canvas, Size size) {
    if (settings.isTransparent) {
      BoardBackgroundPainter.checkerboard(canvas, size);
    }
    BoardBackgroundPainter.paint(canvas, size, settings);
    if (ready) BrandSignature.paint(canvas, size, settings);
  }

  @override
  bool shouldRepaint(_BrandPreview old) =>
      old.settings != settings || old.ready != ready;
}
