import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing/application/drawing_cubit.dart';
import 'package:mbsketch/features/drawing/application/drawing_recent_colors_cubit.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/widgets/drawing_toolbar.dart';
import 'package:mbsketch/features/drawing/data/drawing_recent_colors_store.dart';
import 'package:mbsketch/l10n/app_strings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class Store implements DrawingRecentColorsStore {
  List<int> saved = [];
  final writes = <List<int>>[];
  Completer<List<int>>? loading;
  Completer<void>? writing;
  bool failRead = false, failWrite = false;
  int active = 0, maxActive = 0;
  @override
  Future<List<int>> read() async {
    if (failRead) throw StateError('read');
    return loading?.future ?? saved;
  }

  @override
  Future<void> write(List<int> colors) async {
    active++;
    if (active > maxActive) maxActive = active;
    writes.add(List.of(colors));
    final gate = writing;
    writing = null;
    try {
      if (gate != null) await gate.future;
      if (failWrite) throw StateError('write');
      saved = List.of(colors);
    } finally {
      active--;
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'bounded immutable MRU does not change drawing draft or favorites',
    () async {
      final drawing = DrawingCubit()..choose(DrawingTool.freehand);
      drawing.begin(const Offset(1, 2), 'scene');
      final draft = drawing.state;
      for (var i = 0; i < 1000; i++) {
        drawing.recentColors.record(i);
      }
      expect(drawing.recentColors.state.colors, [
        for (var i = 999; i >= 992; i--) 0xff000000 | i,
      ]);
      drawing.recentColors.record(995);
      expect(drawing.recentColors.state.colors.first, 0xff0003e3);
      expect(drawing.recentColors.state.colors.length, 8);
      drawing.recentColors.record(-1);
      drawing.recentColors.record(0x100000000);
      expect(drawing.recentColors.state.colors.length, 8);
      expect(
        () => drawing.recentColors.state.colors.clear(),
        throwsUnsupportedError,
      );
      expect(drawing.state, same(draft));
      expect(drawing.favorites.state.tools, isEmpty);
      await drawing.close();
      expect(drawing.recentColors.isClosed, true);
      drawing.recentColors.record(0);
      expect(drawing.recentColors.state.colors.first, 0xff0003e3);
    },
  );
  test('loading merges latest choices and closes after flushing', () async {
    final gate = Completer<List<int>>();
    final store = Store()..loading = gate;
    final c = DrawingRecentColorsCubit(store: store);
    c.record(3);
    c.record(4);
    c.record(3);
    final closing = c.close();
    gate.complete([0xff000001, 0xff000003, 0xff000002, -1]);
    await closing;
    expect(store.saved, [0xff000003, 0xff000004, 0xff000001, 0xff000002]);
    expect(store.maxActive, 1);
  });
  test(
    '1000 changes retain one latest snapshot behind one active write',
    () async {
      final store = Store();
      final c = DrawingRecentColorsCubit(store: store);
      await c.ready;
      final gate = Completer<void>();
      store.writing = gate;
      c.record(1);
      await Future<void>.delayed(Duration.zero);
      for (var i = 2; i < 1002; i++) {
        c.record(i);
      }
      expect(store.writes.length, 1);
      final expected = c.state.colors;
      gate.complete();
      await c.close();
      expect(store.writes.length, 2);
      expect(store.saved, expected);
      expect(store.maxActive, 1);
    },
  );
  test(
    'storage errors keep colors usable and same-color retry succeeds',
    () async {
      final store = Store()..failRead = true;
      final c = DrawingRecentColorsCubit(store: store);
      await c.ready;
      expect(c.state.saveFailed, true);
      store.failWrite = true;
      c.record(1);
      await Future<void>.delayed(Duration.zero);
      expect(c.state.colors, [0xff000001]);
      expect(c.state.saveFailed, true);
      store.failWrite = false;
      c.record(1);
      await c.close();
      expect(store.saved, [0xff000001]);
    },
  );
  test('preferences reopen, bound data and ignore malformed values', () async {
    final previous = SharedPreferencesAsyncPlatform.instance;
    final memory = InMemorySharedPreferencesAsync.empty();
    SharedPreferencesAsyncPlatform.instance = memory;
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
    await SharedPreferencesAsync().setStringList(
      LocalDrawingRecentColorsStore.key,
      ['broken', 'FFFFFF', 'ffffff', '000000', '12345678'],
    );
    final c = DrawingRecentColorsCubit(store: LocalDrawingRecentColorsStore());
    await c.ready;
    expect(c.state.colors, [0xffffffff, 0xff000000]);
    c.record(0xff8647c9);
    await c.close();
    final reopened = DrawingRecentColorsCubit(
      store: LocalDrawingRecentColorsStore(),
    );
    await reopened.ready;
    expect(reopened.state.colors, [0xff8647c9, 0xffffffff, 0xff000000]);
    await reopened.close();
  });
  setUpAll(() async {
    for (final font in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });
  for (final config in [
    (locale: 'en', width: 800.0, dark: false),
    (locale: 'ar', width: 800.0, dark: true),
    (locale: 'en', width: 320.0, dark: true),
    (locale: 'ar', width: 320.0, dark: false),
  ]) {
    testWidgets(
      'recent colors draft/apply/cancel ${config.locale} ${config.width}',
      (tester) async {
        tester.view.physicalSize = Size(config.width, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final c = DrawingCubit()
          ..choose(DrawingTool.curvedArrow)
          ..configure(const DrawingStyle(color: 0xff8647c9, width: 8));
        for (final color in [
          0xffffffff,
          0xff000000,
          0xff1565c0,
          0xffd32f2f,
          0xff2e7d32,
          0xffef6c00,
          0xff123456,
          0xff8647c9,
        ]) {
          c.recentColors.record(color);
        }
        final snapshot = GlobalKey();
        String tr(String s) =>
            config.locale == 'ar' ? arabicStrings[s] ?? s : s;
        await tester.pumpWidget(
          RepaintBoundary(
            key: snapshot,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              locale: Locale(config.locale),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: ThemeData(
                brightness: config.dark ? Brightness.dark : Brightness.light,
                fontFamily: 'Inter',
                fontFamilyFallback: const ['Tajawal'],
              ),
              home: Scaffold(body: DrawingToolbar(cubit: c)),
            ),
          ),
        );
        await tester.ensureVisible(find.byTooltip(tr('Custom color')));
        await tester.tap(find.byTooltip(tr('Custom color')));
        await tester.pumpAndSettle();
        expect(find.text(tr('Recent colors')), findsOneWidget);
        final previous = c.recentColors.state.colors;
        await tester.tap(find.byKey(const ValueKey('recent-color-4294967295')));
        await tester.pumpAndSettle();
        expect(c.state.style.color, 0xff8647c9);
        expect(c.recentColors.state.colors, same(previous));
        if (Platform.environment['MBSKETCH_COLOR_REVIEW'] == '1') {
          await tester.runAsync(() async {
            final image =
                await (snapshot.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            final file = File(
              'artifacts/review/recent-colors-0.8.98/${config.locale}-${config.width.toInt()}.png',
            );
            await file.parent.create(recursive: true);
            await file.writeAsBytes(data!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.tap(find.text(tr('Cancel')));
        await tester.pumpAndSettle();
        expect(c.state.style.color, 0xff8647c9);
        expect(c.recentColors.state.colors, same(previous));
        await tester.tap(find.byTooltip(tr('Custom color')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('recent-color-4294967295')));
        await tester.ensureVisible(find.text(tr('Apply')));
        await tester.tap(find.text(tr('Apply')));
        await tester.pumpAndSettle();
        expect(c.state.style.color, 0xffffffff);
        expect(c.state.style.width, 8);
        expect(c.state.tool, DrawingTool.curvedArrow);
        expect(c.recentColors.state.colors.first, 0xffffffff);
        expect(c.recentColors.state.colors.length, 8);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await c.close();
      },
    );
  }
}
