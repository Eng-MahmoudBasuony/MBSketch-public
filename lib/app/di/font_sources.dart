import 'dart:typed_data';

import '../../features/text_editing/data/downloadable_fonts.dart';
import '../../features/text_editing/data/saved_font_library.dart';
import '../../features/text_editing/data/text_font_catalog.dart';
import '../../features/text_editing/domain/contracts/font_download_repository.dart';
import '../../features/text_editing/domain/contracts/saved_font_store.dart';

SavedFontStore createSavedFontStore() => SavedFontLibrary();
FontDownloadRepository createFontDownloads() => DownloadableFonts();

const Future<List<(String, String)>> Function() discoverDeviceFonts =
    availableTextFonts;
const Future<Uint8List> Function(String) readDeviceFont = readTextFont;
