import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:mbsketch/features/appearance/data/appearance_store.dart';
import 'package:mbsketch/features/design_system/presentation/branding/brand_logo.dart';
import 'package:mbsketch/features/design_system/presentation/theme/mbsketch_themes.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _Store implements AppearanceStore {
  final writes = <AppearanceState>[];
  final gate = Completer<void>();
  bool blockFirst = false;
  bool failFirst = false;
  @override
  Future<AppearanceState> read() async => const AppearanceState();
  @override
  Future<void> write(AppearanceState value) async {
    writes.add(value);
    if (writes.length == 1 && blockFirst) await gate.future;
    if (writes.length == 1 && failFirst) throw StateError('write unavailable');
  }
}

final class _ReadFailure extends InMemorySharedPreferencesAsync {
  _ReadFailure() : super.empty();
  @override
  Future<String?> getString(
    String key,
    SharedPreferencesOptions options,
  ) async => throw StateError('platform unavailable');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'preloaded explicit seed is synchronous; palette and mode independent',
    () async {
      final store = _Store();
      final cubit = AppearanceCubit(
        store,
        initialState: const AppearanceState(
          mode: ThemeMode.light,
          palette: AppearancePalette.classic,
        ),
      );
      expect(cubit.state.mode, ThemeMode.light);
      expect(cubit.state.palette, AppearancePalette.classic);
      final save = cubit.setPalette(AppearancePalette.reference);
      expect(cubit.state.mode, ThemeMode.light);
      expect(cubit.state.palette, AppearancePalette.reference);
      expect(await save, isTrue);
      await cubit.setMode(ThemeMode.dark);
      expect(cubit.state.palette, AppearancePalette.reference);
      await cubit.close();
    },
  );

  test('writes serialize full snapshots and close drains without accepting changes', () async {
    final store = _Store()..blockFirst = true;
    final cubit = AppearanceCubit(store);
    final first = cubit.setMode(ThemeMode.dark);
    final second = cubit.setPalette(AppearancePalette.classic);
    expect(
      cubit.state,
      const AppearanceState(
        mode: ThemeMode.dark,
        palette: AppearancePalette.classic,
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(store.writes.length, 1);
    final closing = cubit.close();
    expect(await cubit.setMode(ThemeMode.light), isFalse);
    store.gate.complete();
    expect(await first, isTrue);
    expect(await second, isTrue);
    await closing;
    expect(store.writes, [
      const AppearanceState(mode: ThemeMode.dark),
      const AppearanceState(
        mode: ThemeMode.dark,
        palette: AppearancePalette.classic,
      ),
    ]);
    expect(cubit.isClosed, isTrue);
  });

  test('failed persistence retains choice and later intent saves without stale retry', () async {
    final store = _Store()
      ..blockFirst = true
      ..failFirst = true;
    final cubit = AppearanceCubit(store);
    final first = cubit.setMode(ThemeMode.dark);
    await Future<void>.delayed(Duration.zero);
    final second = cubit.setMode(ThemeMode.light);
    store.gate.complete();
    expect(await first, isFalse);
    expect(await second, isTrue);
    expect(cubit.state.mode, ThemeMode.light);
    expect(store.writes.last.mode, ThemeMode.light);
    await cubit.close();
  });

  test('selecting the default explicitly persists it', () async {
    final store = _Store();
    final cubit = AppearanceCubit(store);
    expect(await cubit.setMode(ThemeMode.system), isTrue);
    expect(store.writes, [const AppearanceState()]);
    await cubit.close();
  });

  test(
    'valid saved fields survive independently of unknown/malformed fields',
    () {
      expect(
        AppearanceState.fromJson({'mode': 'dark', 'palette': 'future'}),
        const AppearanceState(mode: ThemeMode.dark),
      );
      expect(
        AppearanceState.fromJson({'mode': 4, 'palette': 'classic'}),
        const AppearanceState(palette: AppearancePalette.classic),
      );
      expect(AppearanceState.fromJson(null), const AppearanceState());
      expect(
        AppearanceState.fromJson({'mode': 'light', 'palette': 'classic'}),
        const AppearanceState(
          mode: ThemeMode.light,
          palette: AppearancePalette.classic,
        ),
      );
    },
  );

  test('preferences round trip only appearance key and preserve unrelated user data', () async {
    final previous = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'mbsketch.language': 'ar',
          'opendoodler.recovery': 'project-data',
        });
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
    final preferences = SharedPreferencesAsync();
    final store = PreferencesAppearanceStore(preferences: preferences);
    expect(await store.read(), const AppearanceState());
    const selected = AppearanceState(
      mode: ThemeMode.light,
      palette: AppearancePalette.classic,
    );
    await store.write(selected);
    expect(await store.read(), selected);
    expect(await preferences.getString('mbsketch.language'), 'ar');
    expect(await preferences.getString('opendoodler.recovery'), 'project-data');
    expect(
      jsonDecode(
        (await preferences.getString(PreferencesAppearanceStore.key))!,
      ),
      selected.toJson(),
    );
    await preferences.setString(PreferencesAppearanceStore.key, '{malformed');
    expect(await store.read(), const AppearanceState());
  });

  test(
    'unavailable preference platform uses documented fallback without blocking',
    () async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance = _ReadFailure();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
      expect(
        await PreferencesAppearanceStore().read(),
        const AppearanceState(),
      );
    },
  );

  for (final brightness in Brightness.values) {
    for (final locale in ['en', 'ar']) {
      test(
        'classic theme preserves full prior definition $brightness $locale',
        () {
          final previous = ThemeData(
            useMaterial3: false,
            brightness: brightness,
            fontFamily: 'Inter',
            fontFamilyFallback: const [
              'Tajawal',
              'Noto Sans Arabic',
              'Noto Sans',
            ],
            colorSchemeSeed: BrandPalette.blue,
            visualDensity: VisualDensity.compact,
            scaffoldBackgroundColor: brightness == Brightness.dark
                ? const Color(0xff202020)
                : const Color(0xfff5f5f5),
            inputDecorationTheme: const InputDecorationTheme(
              isDense: true,
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            ),
            tooltipTheme: const TooltipThemeData(
              waitDuration: Duration(milliseconds: 500),
            ),
          );
          expect(
            MBSketchThemes.build(brightness, locale, AppearancePalette.classic),
            previous,
          );
        },
      );
    }
    test(
      'reference uses sampled dark base and legible independently derived light $brightness',
      () {
        final theme = MBSketchThemes.build(
          brightness,
          'ar',
          AppearancePalette.reference,
        );
        expect(theme.brightness, brightness);
        if (brightness == Brightness.dark) {
          expect(theme.scaffoldBackgroundColor, const Color(0xff1b1b1b));
          expect(theme.colorScheme.primary, const Color(0xffbaa7fd));
        }
        double contrast(Color a, Color b) {
          final x = a.computeLuminance(), y = b.computeLuminance();
          return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
        }

        expect(
          contrast(theme.colorScheme.surface, theme.colorScheme.onSurface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrast(theme.colorScheme.primary, theme.colorScheme.onPrimary),
          greaterThanOrEqualTo(4.5),
        );
        expect(theme.primaryColor, theme.colorScheme.primary);
        expect(theme.tabBarTheme.indicatorColor, theme.colorScheme.primary);
        expect(theme.textSelectionTheme.cursorColor, theme.colorScheme.primary);
        expect(
          theme.textSelectionTheme.selectionHandleColor,
          theme.colorScheme.primary,
        );
        expect(theme.buttonTheme.colorScheme, theme.colorScheme);
        expect(
          theme.inputDecorationTheme.contentPadding,
          const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        );
        expect(theme.textTheme.bodyMedium!.fontFamily, 'Inter');
      },
    );
  }
}
