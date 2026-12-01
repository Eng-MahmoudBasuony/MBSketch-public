import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../application/appearance_cubit.dart';

/// Stores one atomic appearance snapshot without changing any other preference.
/// Current predecessors used an in-memory ThemeMode only: no legacy theme or
/// mute key is fabricated or migrated here.
class PreferencesAppearanceStore implements AppearanceStore {
  PreferencesAppearanceStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const key = 'mbsketch.appearance.v1';
  final SharedPreferencesAsync _preferences;

  @override
  Future<AppearanceState> read() async {
    try {
      final value = await _preferences.getString(key);
      return value == null
          ? const AppearanceState()
          : AppearanceState.fromJson(jsonDecode(value));
    } catch (_) {
      // Unavailable/corrupt preferences must not prevent starting the editor.
      // This fallback is not evidence that a user's choice was persisted.
      return const AppearanceState();
    }
  }

  @override
  Future<void> write(AppearanceState value) =>
      _preferences.setString(key, jsonEncode(value.toJson()));
}
