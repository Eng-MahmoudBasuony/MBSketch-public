import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/contour_ink.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class PenInkControls extends StatelessWidget {
  const PenInkControls({super.key, required this.ink, required this.onChanged});

  final PenInk ink;
  final ValueChanged<PenInk> onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final theme = Theme.of(context);
    final percent = MaterialLocalizations.of(context)
        .formatDecimal(ink.strength);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(strings.penInkStyle, style: theme.textTheme.labelMedium),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final style in PenStyle.values)
              ChoiceChip(
                label: AppText(switch (style) {
                  PenStyle.classic => strings.penInkClassic,
                  PenStyle.pencil => strings.penInkPencil,
                  PenStyle.marker => strings.penInkMarker,
                  PenStyle.ballpoint => strings.penInkBallpoint,
                  PenStyle.brush => strings.penInkBrush,
                }),
                selected: ink.style == style,
                onSelected: (selected) {
                  if (selected) {
                    onChanged((style: style, strength: ink.strength));
                  }
                },
              ),
          ],
        ),
        SizedBox(
          height: 64,
          child: CustomPaint(
            painter: _InkSwatch(ink, theme.colorScheme.onSurface),
          ),
        ),
        AppText(
          '${strings.penInkStrength}  $percent%',
          style: theme.textTheme.labelMedium,
        ),
        Slider(
          value: ink.strength.toDouble(),
          max: 100,
          divisions: 20,
          label: '$percent%',
          semanticFormatterCallback: (value) =>
              '${strings.penInkStrength} ${value.round()}%',
          onChanged: (value) =>
              onChanged((style: ink.style, strength: value.round())),
        ),
      ],
    );
  }
}

class _InkSwatch extends CustomPainter {
  const _InkSwatch(this.ink, this.color);
  final PenInk ink;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 40) return;
    final path = Path()
      ..moveTo(12, 40)
      ..cubicTo(
        size.width * .42,
        -26,
        size.width * .55,
        90,
        size.width - 12,
        22,
      );
    final builder = InkMotionBuilder()..add(path.computeMetrics().single, 10);
    builder.build()?.paintAt(
      canvas,
      1,
      color,
      retainPressure: true,
      penInk: ink,
    );
  }

  @override
  bool shouldRepaint(_InkSwatch old) => ink != old.ink || color != old.color;
}
