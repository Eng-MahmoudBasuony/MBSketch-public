import 'package:flutter/foundation.dart' show listEquals;

const drawingPaletteLimit = 12;

/// Small value objects only: palettes never retain artwork or editor state.
class DrawingPalette {
  DrawingPalette({required this.name, required Iterable<int> colors})
    : colors = List.unmodifiable(colors);
  final String name;
  final List<int> colors;
  static const colorLimit = 8, nameLimit = 40;
  static bool validName(String name) {
    final label = name.trim();
    return label.isNotEmpty && label.runes.length <= nameLimit;
  }

  static DrawingPalette? validated(String name, Iterable<int> values) {
    final label = name.trim();
    if (!validName(label)) return null;
    final colors = <int>[];
    for (final value in values) {
      if (value < 0 || value > 0xffffffff) continue;
      final color = 0xff000000 | (value & 0xffffff);
      if (!colors.contains(color)) colors.add(color);
      if (colors.length == colorLimit) break;
    }
    return colors.isEmpty ? null : DrawingPalette(name: label, colors: colors);
  }

  @override
  bool operator ==(Object other) =>
      other is DrawingPalette &&
      name == other.name &&
      listEquals(colors, other.colors);
  @override
  int get hashCode => Object.hash(name, Object.hashAll(colors));
}

abstract interface class DrawingPalettesStore {
  Future<List<DrawingPalette>> read();
  Future<void> write(List<DrawingPalette> palettes);
}
