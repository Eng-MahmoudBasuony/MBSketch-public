import 'package:shared_preferences/shared_preferences.dart';

import '../application/language_cubit.dart';

/// Persists the existing language key without changing unrelated preferences.
class PreferencesLanguageStore implements LanguageStore {
  PreferencesLanguageStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const key = 'mbsketch.language';
  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> read() => _preferences.getString(key);

  @override
  Future<void> write(String code) => _preferences.setString(key, code);
}
