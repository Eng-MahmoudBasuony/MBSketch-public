import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/sessions/drawing_recent_colors_cubit.dart';
import '../../../domain/sessions/drawing_palettes_cubit.dart';
import '../drawing_palettes_panel.dart';
import 'drawing_color_swatch.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Dialog edits a local draft; only Apply changes the drawing Cubit.
class DrawingColorPicker extends StatefulWidget {
  const DrawingColorPicker({
    super.key,
    required this.color,
    this.recentColors,
    this.palettes,
  });
  final int color;
  final DrawingRecentColorsCubit? recentColors;
  final DrawingPalettesCubit? palettes;
  @override
  State<DrawingColorPicker> createState() => _DrawingColorPickerState();
}

class _DrawingColorPickerState extends State<DrawingColorPicker> {
  late HSVColor hsv;
  late TextEditingController hex;
  String? error;
  @override
  void initState() {
    super.initState();
    hsv = HSVColor.fromColor(Color(widget.color).withAlpha(255));
    hex = TextEditingController(text: _hex);
  }

  String get _hex => (hsv.toColor().toARGB32() & 0xffffff)
      .toRadixString(16)
      .padLeft(6, '0')
      .toUpperCase();

  void change(HSVColor value) => setState(() {
    hsv = value;
    hex.text = _hex;
    error = null;
  });

  bool readHex() {
    final value = hex.text.trim().replaceFirst('#', '');
    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(value)) {
      setState(() => error = context.l10n.enterSixHexDigits);
      return false;
    }
    change(HSVColor.fromColor(Color(0xff000000 | int.parse(value, radix: 16))));
    return true;
  }

  @override
  void dispose() {
    hex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppDialog.alert(
    title: AppText(context.l10n.customColor),
    content: SizedBox(
      width: 280,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.recentColors != null)
              BlocBuilder<DrawingRecentColorsCubit, DrawingRecentColorsState>(
                bloc: widget.recentColors,
                builder: (context, state) => state.colors.isEmpty
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: AppText(context.l10n.recentColors),
                                ),
                                if (state.saveFailed)
                                  Tooltip(
                                    message:
                                        context.l10n.couldNotSaveRecentColors,
                                    child: const Icon(
                                      Icons.error_outline,
                                      size: 18,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 2,
                              runSpacing: 2,
                              children: [
                                for (final color in state.colors)
                                  DrawingColorSwatch(
                                    key: ValueKey('recent-color-$color'),
                                    color: color,
                                    selected: hsv.toColor().toARGB32() == color,
                                    onPressed: () => change(
                                      HSVColor.fromColor(Color(color)),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
              ),
            Semantics(
              label: context.l10n.colorSaturationBrightness,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: LayoutBuilder(
                  builder: (_, constraints) {
                    void pick(Offset position) => change(
                      hsv
                          .withSaturation(
                            (position.dx / constraints.maxWidth).clamp(0, 1),
                          )
                          .withValue((1 - position.dy / 160).clamp(0, 1)),
                    );
                    return GestureDetector(
                      key: const ValueKey('drawing-color-plane'),
                      onTapDown: (event) => pick(event.localPosition),
                      onPanStart: (event) => pick(event.localPosition),
                      onPanUpdate: (event) => pick(event.localPosition),
                      child: SizedBox(
                        height: 160,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.white,
                                      HSVColor.fromAHSV(
                                        1,
                                        hsv.hue,
                                        1,
                                        1,
                                      ).toColor(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [Colors.transparent, Colors.black],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: hsv.saturation * constraints.maxWidth - 7,
                              top: (1 - hsv.value) * 160 - 7,
                              child: Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Colors.black54,
                                      blurRadius: 2,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppText(context.l10n.hue),
            Slider(
              key: const ValueKey('drawing-color-hue'),
              value: hsv.hue,
              min: 0,
              max: 360,
              activeColor: HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor(),
              onChanged: (value) => change(hsv.withHue(value)),
            ),
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: hsv.toColor(),
                    border: Border.all(color: Theme.of(context).dividerColor),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppTextField(
                    controller: hex,
                    textDirection: TextDirection.ltr,
                    maxLength: 7,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp('[#0-9a-fA-F]')),
                    ],
                    decoration: InputDecoration(
                      labelText: 'HEX',
                      prefixText: '#',
                      errorText: error,
                      counterText: '',
                    ),
                    onSubmitted: (_) => readHex(),
                  ),
                ),
              ],
            ),
            if (widget.palettes != null)
              DrawingPalettesPanel(
                cubit: widget.palettes!,
                resolveColor: () => readHex() ? hsv.toColor().toARGB32() : null,
                color: hsv.toColor().toARGB32(),
                recentColors: widget.recentColors?.state.colors ?? const [],
                onColor: (color) => change(HSVColor.fromColor(Color(color))),
              ),
          ],
        ),
      ),
    ),
    actions: [
      AppButton.text(
        onPressed: () => Navigator.pop(context),
        child: AppText(context.l10n.cancel),
      ),
      AppButton.primary(
        onPressed: () {
          if (readHex()) Navigator.pop(context, hsv.toColor().toARGB32());
        },
        child: AppText(context.l10n.apply),
      ),
    ],
  );
}
