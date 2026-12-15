import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/appearance/presentation/language/language_cubit.dart';
import 'package:mbsketch/features/appearance/data/language_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

final class _UnavailablePreferences extends InMemorySharedPreferencesAsync {
  _UnavailablePreferences() : super.empty();
  bool unavailable = true;

  @override
  Future<String?> getString(String key, SharedPreferencesOptions options) {
    if (unavailable) throw StateError('Preferences unavailable');
    return super.getString(key, options);
  }

  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) {
    if (unavailable) throw StateError('Preferences unavailable');
    return super.setString(key, value, options);
  }
}

void main() {
  setUp(() {
    final previous = SharedPreferencesAsyncPlatform.instance;
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
  });

  for (final code in ['en', 'ar']) {
    test(
      'existing $code preference survives the data-layer extraction',
      () async {
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.withData({
              'mbsketch.language': code,
              'mbsketch.appearance.v1': 'unchanged appearance',
              'opendoodler.recovery': 'unchanged project',
            });
        final preferences = SharedPreferencesAsync();
        final store = code == 'en'
            ? PreferencesLanguageStore()
            : PreferencesLanguageStore(preferences: preferences);
        final cubit = LanguageCubit(store);
        addTearDown(cubit.close);
        expect(await store.read(), code);
        await cubit.load();
        expect(cubit.state.code, code);
        final next = code == 'en' ? 'ar' : 'en';
        await cubit.setLanguage(next);
        expect(await preferences.getString('mbsketch.language'), next);
        expect(await store.read(), next);
        expect(
          await preferences.getString('mbsketch.appearance.v1'),
          'unchanged appearance',
        );
        expect(
          await preferences.getString('opendoodler.recovery'),
          'unchanged project',
        );
      },
    );
  }

  test('missing and unsupported saved languages retain the existing default policy', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final preferences = SharedPreferencesAsync();
    final store = PreferencesLanguageStore(preferences: preferences);
    final cubit = LanguageCubit(store);
    addTearDown(cubit.close);
    expect(await store.read(), isNull);
    await cubit.load();
    expect(cubit.state.code, 'en');
    expect(await store.read(), isNull);
    await preferences.setString('mbsketch.language', 'future-locale');
    await cubit.load();
    expect(cubit.state.code, 'en');
    expect(await store.read(), 'future-locale');
  });

  test(
    'storage failures retain session state and allow a later successful write',
    () async {
      final platform = _UnavailablePreferences();
      SharedPreferencesAsyncPlatform.instance = platform;
      final store = PreferencesLanguageStore();
      final cubit = LanguageCubit(store);
      addTearDown(cubit.close);
      await expectLater(store.read(), throwsStateError);
      await cubit.load();
      expect(cubit.state.code, 'en');
      await expectLater(cubit.setLanguage('ar'), throwsStateError);
      expect(cubit.state.code, 'en');
      platform.unavailable = false;
      expect(await store.read(), isNull);
      await cubit.setLanguage('ar');
      expect(cubit.state.code, 'ar');
      expect(await store.read(), 'ar');
    },
  );
}
