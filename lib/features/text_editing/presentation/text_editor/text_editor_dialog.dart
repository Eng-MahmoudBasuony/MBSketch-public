export '../../text_editing_feature.dart' show pickAppTextFont;
import '../../../design_system/presentation/theme/preset_color_tokens.dart';
import '../../../design_system/presentation/widgets/preset_color_swatch.dart';
import '../../../design_system/presentation/menus/app_menu.dart';
import '../font_download/download_fonts_dialog.dart';

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'text_editor_cubit.dart';
import 'text_font_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/document/domain/code_text.dart';
import '../../../../core/rendering/text/text_direction.dart';
import '../../data/saved_font_library.dart';
import '../../../../l10n/app_strings.dart';
import 'formatted_text_controller.dart';
import '../../../design_system/presentation/branding/brand_logo.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import 'widgets/text_font_picker.dart';

class TextEditorDialog extends StatefulWidget {
  const TextEditorDialog({
    super.key,
    required this.graphic,
    required this.editing,
    required this.pickFont,
    this.previewLoader,
    this.savedFonts,
  });
  final TextPreviewLoader? previewLoader;
  final Graphic graphic;
  final bool editing;
  final Future<(String, Uint8List)?> Function() pickFont;
  final SavedFontLibrary? savedFonts;
  @override
  State<TextEditorDialog> createState() => _TextEditorDialogState();
}

class _TextEditorDialogState extends State<TextEditorDialog> {
  final _controlsKey = GlobalKey();
  late final cubit = TextEditorCubit(
    widget.graphic,
    loader: widget.previewLoader,
  );
  late final text = FormattedTextController(widget.graphic);
  late final size = TextEditingController(
    text: widget.graphic.fontSize.toString(),
  );
  late final fontSession = TextFontCubit(library: widget.savedFonts);
  List<(String, String)> get fonts => fontSession.state.fonts;
  List<SavedFont> get savedFonts => fontSession.state.saved;
  bool get importing => fontSession.state.busy;
  String? get fontError => fontSession.state.error;
  @override
  void initState() {
    super.initState();
    text.addListener(changed);
    cubit.update(widget.graphic);
    fontSession.load();
  }

  void changed() => cubit.update(
    cubit.state.graphic.copyWith(
      text: text.text,
      name: text.text,
      formatRuns: text.runs,
    ),
  );
  @override
  void dispose() {
    text.removeListener(changed);
    text.dispose();
    size.dispose();
    fontSession.close();
    cubit.close();
    super.dispose();
  }

  void applyFont((String, String)? font) {
    if (!mounted || font == null) return;
    cubit.update(
      cubit.state.graphic.copyWith(
        font: font.$1,
        fontData: font.$2.isEmpty ? null : font.$2,
        clearFontData: font.$2.isEmpty,
        languageFonts: const TextLanguageFonts(),
      ),
    );
  }

  Future<void> fontPicker() async {
    final selection = await showDialog<String>(
      context: context,
      builder: (context) => TextFontPicker(
        fonts: fonts,
        savedFonts: savedFonts,
        removeSavedFont: fontSession.remove,
      ),
    );
    if (selection == null || !mounted) return;
    if (selection == 'download') {
      final downloaded = await showDialog<(String, Uint8List)>(
        context: context,
        builder: (_) => const DownloadFontsDialog(),
      );
      if (downloaded != null && mounted) {
        applyFont(
          await fontSession.open(downloaded.$1, () async => downloaded.$2),
        );
      }
      return;
    }
    if (selection == 'import') {
      await importAndSaveFont();
      return;
    }
    applyFont(await fontSession.resolve(selection));
  }

  Future<void> importAndSaveFont() async {
    final file = await widget.pickFont();
    if (file == null || !mounted) return;
    applyFont(await fontSession.save(file.$1, () async => file.$2));
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<TextFontCubit, TextFontState>(
    bloc: fontSession,
    builder: (context, fontState) => BlocBuilder<TextEditorCubit, TextEditorState>(
      bloc: cubit,
      builder: (context, state) {
        final g = state.graphic, colors = Theme.of(context).colorScheme;
        final preview = state.preview;
        final controls = Column(
          key: _controlsKey,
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
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppMenuField<String>(
                    initialValue: '${g.bold}:${g.italic}',
                    decoration: InputDecoration(
                      labelText: context.l10n.fontStyle,
                    ),
                    items: [
                      for (final entry in [
                        ('false:false', 'Regular'),
                        ('true:false', 'Bold'),
                        ('false:true', 'Italic'),
                        ('true:true', 'Bold Italic'),
                      ])
                        DropdownMenuItem(
                          value: entry.$1,
                          child: AppText(context.localizeMessage(entry.$2)),
                        ),
                    ],
                    onChanged: g.fontData != null
                        ? null
                        : (value) {
                            final flags = value!.split(':');
                            text.apply('bold', flags[0] == 'true');
                            text.apply('italic', flags[1] == 'true');
                            cubit.update(
                              cubit.state.graphic.copyWith(
                                bold: text.bold,
                                italic: text.italic,
                                formatRuns: text.runs,
                              ),
                            );
                          },
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 100,
                  child: AppTextField(
                    controller: size,
                    textDirection: TextDirection.ltr,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: context.l10n.fontSize,
                      errorText: g.fontSize < 1 || g.fontSize > 1000
                          ? '1–1000'
                          : null,
                    ),
                    onChanged: (value) => cubit.update(
                      cubit.state.graphic.copyWith(
                        fontSize: double.tryParse(value) ?? 0,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (g.fontData != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: AppText.caption(
                  context
                      .l10n
                      .importedFileSuppliesOwnFontFaceChooseBoldItalicFileAnotherStyle,
                ),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in [
                  ('underline', 'Underline', g.underline),
                  ('strike', 'Strikethrough', g.strike),
                ])
                  FilterChip(
                    label: AppText(context.localizeMessage(entry.$2)),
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
                    selected: g.color == color,
                    button: true,
                    child: PresetColorSwatch.text(
                      color: color,
                      selected: g.color == color,
                      onTap: () => cubit.update(g.copyWith(color: color)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            AppButton.textIcon(
              onPressed: importing ? null : importAndSaveFont,
              icon: const Icon(Icons.add_to_photos_outlined),
              label: AppText(context.l10n.importSaveFontTtfOtf),
            ),
            Padding(
              padding: EdgeInsets.only(top: 4),
              child: AppText(
                context
                    .l10n
                    .savedFontsStayAvailableMbsketchIfOriginalFileRemoved,
              ),
            ),
            if (fontError != null)
              AppText(
                context.localizeMessage(fontError!),
                style: TextStyle(color: colors.error),
              ),
          ],
        );
        final previewPanel = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText.title(context.l10n.livePreview),
            const SizedBox(height: 8),
            AppText(context.l10n.sameOutlinesUsedOnCanvasExport),
            const SizedBox(height: 16),
            Container(
              height: 220,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: g.color == 0xffffffff
                    ? colors.inverseSurface
                    : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.outline.withValues(alpha: .3)),
              ),
              child: Center(
                child: state.busy
                    ? const AppProgressIndicator()
                    : preview != null
                    ? AppImage.memory(
                        preview.png,
                        fit: BoxFit.contain,
                        gaplessPlayback: false,
                      )
                    : AppText(
                        switch (state.error) {
                          final String legacyUiMessage =>
                            context.localizeMessage(legacyUiMessage),
                          _ => context.l10n.writeTextPreviewIt,
                        },
                        style: TextStyle(
                          color: state.error == null
                              ? Colors.black54
                              : colors.error,
                        ),
                      ),
              ),
            ),
            if (preview != null) ...[
              const SizedBox(height: 8),
              AppText(
                '${preview.size.width.toStringAsFixed(1)} × ${preview.size.height.toStringAsFixed(1)}',
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
              ),
              for (final warning in preview.warnings)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: AppText(
                    context.localizeMessage(warning),
                    style: TextStyle(color: colors.error),
                  ),
                ),
            ],
          ],
        );
        return AppDialog.alert(
          title: AppText(
            (widget.editing ? context.l10n.editText : context.l10n.addText),
          ),
          content: SizedBox(
            width: 880,
            child: SingleChildScrollView(
              child: LayoutBuilder(
                builder: (context, box) => box.maxWidth >= 680
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: controls),
                          const SizedBox(width: 28),
                          Expanded(child: previewPanel),
                        ],
                      )
                    : Column(
                        children: [
                          controls,
                          const SizedBox(height: 24),
                          previewPanel,
                        ],
                      ),
              ),
            ),
          ),
          actions: [
            AppButton.text(
              onPressed: () => Navigator.pop(context),
              child: AppText(context.l10n.cancel),
            ),
            AppButton.primaryIcon(
              onPressed:
                  state.valid &&
                      !state.busy &&
                      !importing &&
                      state.preview != null &&
                      state.error == null
                  ? () => Navigator.pop(context, state.graphic)
                  : null,
              icon: Icon(widget.editing ? Icons.check : Icons.add),
              label: AppText(
                widget.editing ? context.l10n.apply : context.l10n.addText,
              ),
            ),
          ],
        );
      },
    ),
  );
}
