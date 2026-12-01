import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/startup/data/startup_sound_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

final class _ReadFailure extends InMemorySharedPreferencesAsync {
  _ReadFailure() : super.withData({StartupSoundPreferences.key: false});
  var writes = 0;
  @override
  Future<bool> setBool(
    String key,
    bool value,
    SharedPreferencesOptions options,
  ) {
    writes++;
    return super.setBool(key, value, options);
  }

  Future<bool?> readStoredMute() => super.getBool(
    StartupSoundPreferences.key,
    const SharedPreferencesOptions(),
  );
  @override
  Future<bool?> getBool(String key, SharedPreferencesOptions options) async =>
      throw StateError('preferences unavailable');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferencesAsyncPlatform? original;
  setUp(() {
    original = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  tearDown(() {
    SharedPreferencesAsyncPlatform.instance = original;
  });

  test(
    'unreadable backend stays silent without overriding stored mute',
    () async {
      final backend = _ReadFailure();
      SharedPreferencesAsyncPlatform.instance = backend;
      expect(await StartupSoundPreferences().readEnabled(), false);
      expect(backend.writes, 0);
      expect(await backend.readStoredMute(), false);
    },
  );

  test(
    'opening sound defaults enabled; explicit choice persists independently',
    () async {
      final preferences = SharedPreferencesAsync();
      await preferences.setBool('projectAudioEnabled', true);
      await preferences.setString('themeMode', 'dark');
      final sound = StartupSoundPreferences(preferences: preferences);
      expect(await sound.readEnabled(), true);
      await sound.save(false);
      expect(
        await StartupSoundPreferences(preferences: preferences).readEnabled(),
        false,
      );
      expect(await preferences.getBool('projectAudioEnabled'), true);
      expect(await preferences.getString('themeMode'), 'dark');
      await sound.save(true);
      expect(await sound.readEnabled(), true);
    },
  );
}
