import '../../features/text_editing/domain/contracts/saved_font_store.dart';
import '../../features/text_editing/presentation/text_editor/text_font_cubit.dart';
import 'font_sources.dart';

TextFontCubit createFontPicker({SavedFontStore? library}) => TextFontCubit(
  library: library ?? createSavedFontStore(),
  discover: discoverDeviceFonts,
  readDevice: readDeviceFont,
);
