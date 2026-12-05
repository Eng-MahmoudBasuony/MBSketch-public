import '../../../design_system/presentation/theme/preset_color_tokens.dart';
import '../../../design_system/presentation/widgets/preset_color_swatch.dart';
import '../../../design_system/presentation/menus/app_menu.dart';
import '../font_download/download_fonts_dialog.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'text_editor_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/document/domain/code_text.dart';
import '../../../../core/rendering/text/text_direction.dart';
import '../../data/text_font_catalog.dart';
import '../../data/saved_font_library.dart';
import '../../../../l10n/app_strings.dart';
import 'formatted_text_controller.dart';
import '../../../design_system/presentation/branding/brand_logo.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_text.dart';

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
  List<(String, String)> fonts = [];
  List<SavedFont> savedFonts = [];
  late final SavedFontLibrary savedFontLibrary =
      widget.savedFonts ?? SavedFontLibrary();
  bool importing = false;
  String? fontError;
  @override
  void initState() {
    super.initState();
    text.addListener(changed);
    cubit.update(widget.graphic);
    _loadFonts();
  }

  Future<void> _loadFonts({bool refreshDevice = true}) async {
    final savedFuture = savedFontLibrary.list().catchError(
      (_) => <SavedFont>[],
    );
    final deviceFuture = refreshDevice
        ? availableTextFonts().catchError((_) => <(String, String)>[])
        : Future.value(fonts);
    final saved = await savedFuture;
    if (!mounted) return;
    setState(() => savedFonts = saved);
    final device = await deviceFuture;
    if (mounted) setState(() => fonts = device);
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
    cubit.close();
    super.dispose();
  }

  Future<void> chooseFont(
    String name,
    Future<Uint8List> Function() load,
  ) async {
    setState(() {
      importing = true;
      fontError = null;
    });
    try {
      final bytes = await load();
      if (bytes.length > 32 * 1024 * 1024) {
        throw const FormatException();
      }
      if (!mounted) return;
      cubit.update(
        cubit.state.graphic.copyWith(
          font: name,
          fontData: base64Encode(bytes),
          languageFonts: const TextLanguageFonts(),
        ),
      );
    } catch (_) {
      if (mounted) setState(() => fontError = 'Unable to open this font file.');
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  Future<void> fontPicker() async {
    final selection = await showDialog<String>(
      context: context,
      builder: (context) => _FontPicker(
        fonts: fonts,
        savedFonts: savedFonts,
        removeSavedFont: (font) async {
          await savedFontLibrary.remove(font);
          await _loadFonts(refreshDevice: false);
        },
      ),
    );
    if (selection == null || !mounted) return;
    if (selection == 'download') {
      final downloaded = await showDialog<(String, Uint8List)>(
        context: context,
        builder: (_) => const DownloadFontsDialog(),
      );
      if (downloaded != null && mounted) {
        await chooseFont(downloaded.$1, () async => downloaded.$2);
      }
      return;
    }
    if (selection == 'import') {
      await importAndSaveFont();
      return;
    }
    if (selection == 'bundled' || selection == 'arabic') {
      cubit.update(
        cubit.state.graphic.copyWith(
          font: selection == 'arabic' ? 'Noto Sans Arabic' : 'Noto Sans',
          clearFontData: true,
          languageFonts: const TextLanguageFonts(),
        ),
      );
    } else if (selection.startsWith('saved:')) {
      final id = selection.substring('saved:'.length);
      final entry = savedFonts.firstWhere((font) => font.id == id);
      await chooseFont(entry.name, () => savedFontLibrary.load(entry));
    } else if (selection.startsWith('device:')) {
      final index = int.parse(selection.substring('device:'.length));
      final entry = fonts[index];
      await saveAndChooseFont(entry.$1, () => readTextFont(entry.$2));
    }
  }

  Future<void> importAndSaveFont() async {
    final file = await widget.pickFont();
    if (file == null || !mounted) return;
    await saveAndChooseFont(file.$1, () async => file.$2);
  }

  Future<void> saveAndChooseFont(
    String fileName,
    Future<Uint8List> Function() load,
  ) async {
    setState(() {
      importing = true;
      fontError = null;
    });
    try {
      final saved = await savedFontLibrary.save(fileName, await load());
      await _loadFonts(refreshDevice: false);
      await chooseFont(saved.name, () => savedFontLibrary.load(saved));
    } catch (_) {
      if (mounted) setState(() => fontError = 'Unable to save this font file.');
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<TextEditorCubit, TextEditorState>(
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
              context.l10n.savedFontsStayAvailableMbsketchIfOriginalFileRemoved,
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
                        final String legacyUiMessage => context.localizeMessage(
                          legacyUiMessage,
                        ),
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
  );
}

class _FontPicker extends StatefulWidget {
  const _FontPicker({
    required this.fonts,
    required this.savedFonts,
    required this.removeSavedFont,
    this.includeAutomatic = false,
  });
  final List<(String, String)> fonts;
  final List<SavedFont> savedFonts;
  final Future<void> Function(SavedFont) removeSavedFont;
  final bool includeAutomatic;
  @override
  State<_FontPicker> createState() => _FontPickerState();
}

class _FontPickerState extends State<_FontPicker> {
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
                if (widget.includeAutomatic)
                  ListTile(
                    title: AppText(context.l10n.automaticByTextLanguage),
                    onTap: () => Navigator.pop(context, 'automatic'),
                  ),
                if (savedFonts.any(
                  (font) => font.name.toLowerCase().contains(query),
                ))
                  const _FontSectionTitle('Saved in MBSketch'),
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
                  const _FontSectionTitle('Included with MBSketch'),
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
                  const _FontSectionTitle('Device fonts'),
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

class _FontSectionTitle extends StatelessWidget {
  const _FontSectionTitle(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
    child: AppText.label(context.localizeMessage(label)),
  );
}

/// Shares the editor's font catalog and picker with other text-only workflows.
/// Returns embedded bytes for saved/device/imported fonts, so projects remain
/// portable even when the library entry is later removed.
Future<(String, String)?> pickAppTextFont(
  BuildContext context, {
  required Future<(String, Uint8List)?> Function() importFont,
}) async {
  final library = SavedFontLibrary();
  final saved = await library.list().catchError((_) => <SavedFont>[]);
  final fonts = await availableTextFonts().catchError(
    (_) => <(String, String)>[],
  );
  if (!context.mounted) return null;
  final selection = await showDialog<String>(
    context: context,
    builder: (_) => _FontPicker(
      fonts: fonts,
      savedFonts: saved,
      includeAutomatic: true,
      removeSavedFont: library.remove,
    ),
  );
  if (selection == null || !context.mounted) return null;
  if (selection == 'automatic') return ('', '');
  if (selection == 'bundled' || selection == 'arabic') {
    return (selection == 'arabic' ? 'Noto Sans Arabic' : 'Noto Sans', '');
  }
  if (selection.startsWith('saved:')) {
    final font = saved.firstWhere((f) => f.id == selection.substring(6));
    return (font.name, base64Encode(await library.load(font)));
  }
  (String, Uint8List)? file;
  if (selection == 'download') {
    file = await showDialog<(String, Uint8List)>(
      context: context,
      builder: (_) => const DownloadFontsDialog(),
    );
  } else if (selection == 'import') {
    file = await importFont();
  } else if (selection.startsWith('device:')) {
    final entry = fonts[int.parse(selection.substring(7))];
    file = (entry.$1, await readTextFont(entry.$2));
  }
  if (file == null) return null;
  final stored = await library.save(file.$1, file.$2);
  return (stored.name, base64Encode(file.$2));
}
