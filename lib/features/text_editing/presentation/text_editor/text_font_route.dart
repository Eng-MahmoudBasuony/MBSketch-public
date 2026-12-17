import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../app/di/text_editing_dependencies.dart';
import '../font_download/download_fonts_dialog.dart';
import 'widgets/text_font_picker.dart';
import 'text_font_cubit.dart';

/// Returns embedded bytes so projects survive removal of a saved library font.
Future<(String, String)?> pickAppTextFont(
  BuildContext context, {
  required Future<(String, Uint8List)?> Function() importFont,
}) async {
  final fonts = createFontPicker();
  try {
    await fonts.load();
    if (!context.mounted) return null;
    return await chooseTextFont(context, fonts, importFont, studio: true);
  } finally {
    await fonts.close();
  }
}

Future<(String, String)?> chooseTextFont(
  BuildContext context,
  TextFontCubit fonts,
  Future<(String, Uint8List)?> Function() importFont, {
  bool studio = false,
}) async {
  final selection = await showDialog<String>(
    context: context,
    builder: (_) => TextFontPicker(
      fonts: fonts.state.fonts,
      savedFonts: fonts.state.saved,
      includeAutomatic: studio,
      removeSavedFont: fonts.remove,
      refreshFailed: fonts.state.refreshFailed,
    ),
  );
  if (selection == null || !context.mounted) return null;
  (String, Uint8List)? file;
  if (selection == 'download') {
    file = await showDialog<(String, Uint8List)>(
      context: context,
      builder: (_) => const DownloadFontsDialog(),
    );
  } else if (selection == 'import') {
    file = await importFont();
  } else {
    return await fonts.resolve(selection, throwOnFailure: studio);
  }
  if (file == null || !context.mounted) return null;
  final selected = file;
  if (selection == 'download' && !studio) {
    return fonts.open(selected.$1, () async => selected.$2);
  }
  return await fonts.save(
    selected.$1,
    () async => selected.$2,
    throwOnFailure: studio,
  );
}
