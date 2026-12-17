import 'dart:typed_data';

import '../../core/document/domain/project.dart';
import '../../features/text_editing/data/downloadable_fonts.dart';
import '../../features/text_editing/data/font_family_catalog.dart';
import '../../features/text_editing/domain/use_cases/resolve_font_variants.dart';
import '../../features/text_editing/data/saved_font_library.dart';
import '../../features/text_editing/data/text_font_catalog.dart';
import '../../features/text_editing/domain/contracts/font_download_repository.dart';
import '../../features/text_editing/domain/contracts/saved_font_store.dart';

SavedFontStore createSavedFontStore() => SavedFontLibrary();
FontDownloadRepository createFontDownloads() => DownloadableFonts();

const Future<List<(String, String)>> Function() discoverDeviceFonts =
    availableTextFonts;
const Future<Uint8List> Function(String) readDeviceFont = readTextFont;

ResolveFontVariants createFontResolver({
  required Iterable<Graphic> project,
  required SavedFontStore library,
  required Future<List<(String, String)>> Function() device,
  required Future<Uint8List> Function(String) readDevice,
}) => ResolveFontVariants(
  FontFamilyCatalog(project, library, device, readDevice).files,
);
