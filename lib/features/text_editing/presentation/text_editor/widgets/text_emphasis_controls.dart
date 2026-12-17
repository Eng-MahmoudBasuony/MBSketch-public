import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../formatted_text_controller.dart';
import '../text_editor_cubit.dart';
import '../../../../design_system/presentation/branding/brand_logo.dart';
import '../../../../design_system/presentation/theme/preset_color_tokens.dart';
import '../../../../design_system/presentation/widgets/preset_color_swatch.dart';

class TextEmphasisControls extends StatelessWidget {
  const TextEmphasisControls({
    super.key,
    required this.cubit,
    required this.text,
  });
  final TextEditorCubit cubit;
  final FormattedTextController text;
  @override
  Widget build(BuildContext context) {
    final g = cubit.state.graphic;
    final selected = text.selectedStyle;
    final activeColor = selected?.color ?? g.color;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in [
              (
                'underline',
                context.l10n.underline,
                selected?.underline ?? g.underline,
              ),
              (
                'strike',
                context.l10n.strikethrough,
                selected?.strike ?? g.strike,
              ),
            ])
              FilterChip(
                label: AppText(entry.$2),
                selected: entry.$3,
                onSelected: (value) {
                  text.apply(entry.$1, value);
                  cubit.update(
                    cubit.state.graphic.copyWith(
                      underline: text.underline,
                      strike: text.strike,
                      formatRuns: text.runs,
                    ),
                  );
                },
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (RegExp(r'[\u0600-\u08ff]').hasMatch(g.text ?? '') &&
            g.fontData == null)
          Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: AppText(
              context.l10n.arabicTextUsesBundledNotoSansArabicFont,
            ),
          ),
        AppText(context.l10n.textColor),
        const SizedBox(height: 8),
        Wrap(
          spacing: PresetColorTokens.gap,
          runSpacing: PresetColorTokens.gap,
          children: [
            for (final color in BrandPalette.textColors)
              Semantics(
                label: '#${color.toRadixString(16).substring(2)}',
                selected: activeColor == color,
                button: true,
                child: PresetColorSwatch.text(
                  color: color,
                  selected: activeColor == color,
                  onTap: () {
                    if (text.hasRange) {
                      text.applyColor(color);
                    } else {
                      cubit.update(g.copyWith(color: color));
                    }
                  },
                ),
              ),
          ],
        ),
      ],
    );
  }
}
