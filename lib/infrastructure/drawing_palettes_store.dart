import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../features/drawing/drawing_palettes_cubit.dart';

class LocalDrawingPalettesStore implements DrawingPalettesStore {
  LocalDrawingPalettesStore({SharedPreferencesAsync? preferences})
    : preferences = preferences ?? SharedPreferencesAsync();
  final SharedPreferencesAsync preferences;
  static const key = 'mbsketch.drawing.palettes.v1';
  static const maxEntryLength = 1024;
  @override
  Future<List<DrawingPalette>> read() async {
    final entries = await preferences.getStringList(key) ?? const [];
    final palettes = <DrawingPalette>[];
    for (final entry in entries) {
      if (entry.length > maxEntryLength) continue;
      try {
        final value = jsonDecode(entry);
        if (value is! Map ||
            value['name'] is! String ||
            value['colors'] is! List) {
          continue;
        }
        final palette = DrawingPalette.validated(
          value['name'] as String,
          (value['colors'] as List).whereType<int>(),
        );
        if (palette == null ||
            palettes.any(
              (p) => p.name.toLowerCase() == palette.name.toLowerCase(),
            )) {
          continue;
        }
        palettes.add(palette);
        if (palettes.length == DrawingPalettesCubit.limit) break;
      } on FormatException {
        continue;
      }
    }
    return palettes;
  }

  @override
  Future<void> write(List<DrawingPalette> palettes) =>
      preferences.setStringList(key, [
        for (final palette in palettes.take(DrawingPalettesCubit.limit))
          jsonEncode({'name': palette.name, 'colors': palette.colors}),
      ]);
}
