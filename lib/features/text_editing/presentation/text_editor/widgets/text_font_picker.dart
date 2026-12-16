import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/contracts/saved_font_store.dart';
import 'font_section_title.dart';

class TextFontPicker extends StatefulWidget {
  const TextFontPicker({
    super.key,
    required this.fonts,
    required this.savedFonts,
    required this.removeSavedFont,
    this.includeAutomatic = false,
    this.refreshFailed = false,
  });
  final List<(String, String)> fonts;
  final List<SavedFont> savedFonts;
  final Future<void> Function(SavedFont) removeSavedFont;
  final bool includeAutomatic;
  final bool refreshFailed;
  @override
  State<TextFontPicker> createState() => _FontPickerState();
}

class _FontPickerState extends State<TextFontPicker> {
  String query = '';
  late final List<SavedFont> savedFonts = [...widget.savedFonts];
  @override
  Widget build(BuildContext context) => AppDialog.alert(
    title: AppText(context.l10n.fontFamily),
    content: SizedBox(
      width: 420,
      height: 400,
      child: Column(
        children: [
          AppTextField(
            autofocus: true,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: context.l10n.searchFonts,
            ),
            onChanged: (value) => setState(() => query = value.toLowerCase()),
          ),
          const SizedBox(height: 12),
          AppButton.secondaryIcon(
            onPressed: () => Navigator.pop(context, 'download'),
            icon: const Icon(Icons.download_outlined),
            label: AppText(context.l10n.downloadArabicFonts),
          ),
          const SizedBox(height: 8),
          AppButton.tonalIcon(
            onPressed: () => Navigator.pop(context, 'import'),
            icon: const Icon(Icons.add_to_photos_outlined),
            label: AppText(context.l10n.importSaveFont),
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: AppText(
              context
                  .l10n
                  .deviceFontsAlreadyInstalledButMayNotContainArabicLetters,
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                if (widget.refreshFailed)
                  AppText(
                    context.l10n.fontCatalogRefreshFailed,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (widget.includeAutomatic)
                  ListTile(
                    title: AppText(context.l10n.automaticByTextLanguage),
                    onTap: () => Navigator.pop(context, 'automatic'),
                  ),
                if (savedFonts.any(
                  (font) => font.name.toLowerCase().contains(query),
                ))
                  const FontSectionTitle('Saved in MBSketch'),
                for (final font in savedFonts.where(
                  (font) => font.name.toLowerCase().contains(query),
                ))
                  ListTile(
                    leading: const Icon(Icons.offline_pin_outlined),
                    title: AppText(font.name),
                    subtitle: AppText(context.l10n.availableOffline),
                    trailing: AppIconButton(
                      tooltip: context.l10n.removeSavedFont,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final remove = await showDialog<bool>(
                          context: context,
                          builder: (dialogContext) => AppDialog.alert(
                            title: AppText(
                              dialogContext.l10n.removeSavedFontConfirmation,
                            ),
                            content: AppText(
                              dialogContext
                                  .l10n
                                  .textAlreadyUsingFontKeepsEmbeddedCopy,
                            ),
                            actions: [
                              AppButton.text(
                                onPressed: () =>
                                    Navigator.pop(dialogContext, false),
                                child: AppText(dialogContext.l10n.cancel),
                              ),
                              AppButton.primary(
                                onPressed: () =>
                                    Navigator.pop(dialogContext, true),
                                child: AppText(dialogContext.l10n.remove),
                              ),
                            ],
                          ),
                        );
                        if (remove == true) {
                          await widget.removeSavedFont(font);
                          if (mounted) setState(() => savedFonts.remove(font));
                        }
                      },
                    ),
                    onTap: () => Navigator.pop(context, 'saved:${font.id}'),
                  ),
                if ('noto sans noto sans arabic'.contains(query))
                  const FontSectionTitle('Included with MBSketch'),
                if ('noto sans'.contains(query))
                  ListTile(
                    title: const AppText('Noto Sans'),
                    subtitle: AppText(context.l10n.bundledFont),
                    onTap: () => Navigator.pop(context, 'bundled'),
                  ),
                if ('noto sans arabic'.contains(query))
                  ListTile(
                    title: const AppText('Noto Sans Arabic'),
                    subtitle: AppText(context.l10n.bundledArabicFont),
                    onTap: () => Navigator.pop(context, 'arabic'),
                  ),
                if (widget.fonts.any(
                  (font) => font.$1.toLowerCase().contains(query),
                ))
                  const FontSectionTitle('Device fonts'),
                for (final indexed in widget.fonts.indexed.where(
                  (entry) => entry.$2.$1.toLowerCase().contains(query),
                ))
                  ListTile(
                    title: AppText(indexed.$2.$1),
                    subtitle: AppText(context.l10n.saveWhenSelected),
                    onTap: () => Navigator.pop(context, 'device:${indexed.$1}'),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
    actions: [
      AppButton.text(
        onPressed: () => Navigator.pop(context),
        child: AppText(context.l10n.cancel),
      ),
    ],
  );
}
