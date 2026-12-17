part of 'text_font_cubit.dart';

extension FontSelection on TextFontCubit {
  Future<(String, String)?> resolve(
    String selection, {
    bool throwOnFailure = false,
  }) async {
    if (selection == 'automatic') return ('', '');
    if (selection == 'bundled' || selection == 'arabic') {
      return (selection == 'arabic' ? 'Noto Sans Arabic' : 'Noto Sans', '');
    }
    if (selection.startsWith('saved:')) {
      final entry = state.saved
          .where((font) => font.id == selection.substring(6))
          .firstOrNull;
      if (entry != null) {
        return open(
          entry.name,
          () => library.load(entry),
          throwOnFailure: throwOnFailure,
        );
      }
    }
    if (selection.startsWith('device:')) {
      final index = int.tryParse(selection.substring(7));
      if (index != null && index >= 0 && index < state.fonts.length) {
        final entry = state.fonts[index];
        return save(
          entry.$1,
          () => readDevice(entry.$2),
          throwOnFailure: throwOnFailure,
        );
      }
    }
    return null;
  }
}
