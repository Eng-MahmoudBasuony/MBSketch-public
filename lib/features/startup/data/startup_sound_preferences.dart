import 'package:shared_preferences/shared_preferences.dart';

/// Opening sounds only; never changes document or system audio settings.
class StartupSoundPreferences {
  StartupSoundPreferences({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const key = 'mbsketch.startupSoundEnabled';
  final SharedPreferencesAsync _preferences;

  Future<bool> readEnabled() async {
    try {
      return await _preferences.getBool(key) ?? true;
    } catch (_) {
      // An unreadable stored mute must not be bypassed. Keep startup usable
      // silently, without replacing or writing the owner's preference.
      return false;
    }
  }

  Future<void> save(bool enabled) => _preferences.setBool(key, enabled);
}
