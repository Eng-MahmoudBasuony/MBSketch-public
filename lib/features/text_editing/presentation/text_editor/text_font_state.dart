part of 'text_font_cubit.dart';

class TextFontState {
  TextFontState({
    List<(String, String)> fonts = const [],
    List<SavedFont> saved = const [],
    this.busy = false,
    this.error,
    this.savedReadFailed = false,
    this.deviceReadFailed = false,
  }) : fonts = List.unmodifiable(fonts),
       saved = List.unmodifiable(saved);
  final List<(String, String)> fonts;
  final List<SavedFont> saved;
  final bool busy;
  final String? error;
  final bool savedReadFailed, deviceReadFailed;
  bool get refreshFailed => savedReadFailed || deviceReadFailed;

  TextFontState operation({bool busy = false, String? error}) => TextFontState(
    fonts: fonts,
    saved: saved,
    busy: busy,
    error: error,
    savedReadFailed: savedReadFailed,
    deviceReadFailed: deviceReadFailed,
  );
}
