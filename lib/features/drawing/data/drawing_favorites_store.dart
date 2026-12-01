import 'package:shared_preferences/shared_preferences.dart';

import '../domain/drawing_favorites_store.dart';

class LocalDrawingFavoritesStore implements DrawingFavoritesStore {
  LocalDrawingFavoritesStore({SharedPreferencesAsync? preferences})
    : preferences = preferences ?? SharedPreferencesAsync();
  final SharedPreferencesAsync preferences;
  static const key = 'mbsketch.drawing.favoritePresets.v1';
  @override
  Future<List<String>> read() async =>
      await preferences.getStringList(key) ?? const [];
  @override
  Future<void> write(List<String> tools) =>
      preferences.setStringList(key, tools);
}
