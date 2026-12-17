import 'package:flutter/material.dart';

import '../../../../../core/document/domain/code_text.dart';
import '../../../../../core/rendering/text/text_direction.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../formatted_text_controller.dart';
import '../text_editor_cubit.dart';
import '../text_font_cubit.dart';

import 'text_style_fields.dart';
import 'text_emphasis_controls.dart';

class TextEditorControls extends StatelessWidget {
  const TextEditorControls({
    super.key,
    required this.cubit,
    required this.text,
    required this.size,
    required this.fontState,
    required this.fontPicker,
    required this.importAndSaveFont,
  });
  final TextEditorCubit cubit;
  final FormattedTextController text;
  final TextEditingController size;
  final TextFontState fontState;
  final VoidCallback fontPicker, importAndSaveFont;
  @override
  Widget build(BuildContext context) {
    final importing = fontState.busy, fontError = fontState.error;
    final g = cubit.state.graphic, colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField.form(
          controller: text,
          textDirection: graphicParagraphDirection(g, text.text),
          style: hasCodeTextLayout(g.sourceJson)
              ? TextStyle(
                  fontFamily: g.font,
                  fontFamilyFallback: const ['Noto Sans Arabic'],
                )
              : null,
          minLines: 4,
          maxLines: 7,
          decoration: InputDecoration(
            labelText: context.l10n.text,
            hintText: context.l10n.writeText,
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 16),
        AppButton.secondaryIcon(
          onPressed: importing ? null : fontPicker,
          icon: const Icon(Icons.font_download_outlined),
          label: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: AppText(
              g.languageFonts.enabled
                  ? context.l10n.separateArabicEnglishFonts
                  : '${context.l10n.fontFamily} · ${g.font}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        if (g.languageFonts.enabled)
          AppText(context.l10n.choosingFontHereAppliesItWholeText),
        const SizedBox(height: 12),
        TextStyleFields(cubit: cubit, text: text, size: size),
        if (g.fontData != null ||
            g.languageFonts.english.data.isNotEmpty ||
            g.languageFonts.arabic.data.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: AppText.caption(
              context
                  .l10n
                  .importedFileSuppliesOwnFontFaceChooseBoldItalicFileAnotherStyle,
            ),
          ),
        const SizedBox(height: 12),
        TextEmphasisControls(cubit: cubit, text: text),
        const SizedBox(height: 12),
        AppButton.textIcon(
          onPressed: importing ? null : importAndSaveFont,
          icon: const Icon(Icons.add_to_photos_outlined),
          label: AppText(context.l10n.importSaveFontTtfOtf),
        ),
        Padding(
          padding: EdgeInsets.only(top: 4),
          child: AppText(
            context.l10n.savedFontsStayAvailableMbsketchIfOriginalFileRemoved,
          ),
        ),
        if (fontError != null)
          AppText(
            context.localizeMessage(fontError),
            style: TextStyle(color: colors.error),
          ),
      ],
    );
  }
}
