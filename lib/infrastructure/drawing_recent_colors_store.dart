import 'package:shared_preferences/shared_preferences.dart';

import '../features/drawing/drawing_recent_colors_cubit.dart';

class LocalDrawingRecentColorsStore implements DrawingRecentColorsStore {
  LocalDrawingRecentColorsStore({SharedPreferencesAsync? preferences})
    : preferences = preferences ?? SharedPreferencesAsync();
  final SharedPreferencesAsync preferences;
  static const key = 'mbsketch.drawing.recentColors.v1';
  @override
  Future<List<int>> read() async {
    final values = await preferences.getStringList(key) ?? const [];
    final colors = <int>[];
    for (final value in values) {
      if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(value)) continue;
      final color = 0xff000000 | int.parse(value, radix: 16);
      if (!colors.contains(color)) colors.add(color);
      if (colors.length == DrawingRecentColorsCubit.limit) break;
    }
    return colors;
  }

  @override
  Future<void> write(List<int> colors) => preferences.setStringList(key, [
    for (final color in colors.take(DrawingRecentColorsCubit.limit))
      (color & 0xffffff).toRadixString(16).padLeft(6, '0'),
  ]);
}
