import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

abstract interface class StudioPreferences {
  Future<Map<String, String>> read();
  Future<void> write(Map<String, String> choices);
}

/// Non-secret generation preferences. Authentication stays in Codex's store.
class PreferencesStudioStore implements StudioPreferences {
  final _prefs = SharedPreferencesAsync();
  static const key = 'mbsketch.studio.generation';

  @override
  Future<Map<String, String>> read() async {
    final raw = await _prefs.getString(key);
    if (raw == null) return {};
    return Map<String, String>.from(jsonDecode(raw) as Map);
  }

  @override
  Future<void> write(Map<String, String> choices) =>
      _prefs.setString(key, jsonEncode(choices));
}
