import 'support/legacy_demo_project.dart';
import 'support/async_test_driver.dart';

import 'dart:convert';

import 'package:audioplayers_platform_interface/audioplayers_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/library/domain/sessions/library_cubit.dart';
import 'package:mbsketch/features/library/data/flutter_demo_artwork.dart'
    show dashDemoAsset, flutterDemoAsset;
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/features/library/presentation/library_manager/library_manager.dart';
import 'package:mbsketch/features/library/presentation/library_manager/widgets/paged_library_grid.dart';
import 'package:mbsketch/features/library/presentation/library_manager/widgets/library_item_menu.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/text_editor_dialog.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

import 'preview_start_widget_test.dart'
    show DelayedPausePlatform, SilentAudioGlobal;

const librarySidebarSvg =
    '<svg width="40" height="20"><rect width="40" height="20" fill="blue"/></svg>';

final class LibrarySidebarPreferences extends InMemorySharedPreferencesAsync {
  LibrarySidebarPreferences(super.data) : super.withData();
  bool failLibraryRead = false;
  int libraryReads = 0;
  @override
  Future<String?> getString(String key, SharedPreferencesOptions options) {
    if (key.startsWith('mbsketch.library.')) {
      libraryReads++;
    }
    if (failLibraryRead && key.startsWith('mbsketch.library.')) {
      throw StateError('QA library read failed');
    }
    return super.getString(key, options);
  }
}

/// Actual EditorWindow fixture shared with matched headless capture tests.
/// Only preferences/audio are controlled; no native window/picker claim.
class LibrarySidebarFixture {
  LibrarySidebarFixture(
    this.tester,
    this.window,
    this.locale,
    this.preferences,
  );
  final WidgetTester tester;
  final dynamic window;
  final String locale;
  final LibrarySidebarPreferences preferences;
  EditorCubit get editor => window.editor as EditorCubit;
  LibraryCubit get library => window.libraryCubit as LibraryCubit;

  String label(String english) => locale == 'en'
      ? english
      : {
              'Library': 'المكتبة',
              'Shapes': 'أشكال',
              'Graphics': 'رسومات',
              'Text': 'نص',
              'Templates': 'قوالب',
              'Search library': 'البحث في المكتبة',
              'Manage library': 'إدارة المكتبة',
              'Close': 'إغلاق',
              'Load more graphics': 'تحميل المزيد من الرسومات',
              'Rename': 'إعادة تسمية',
              'Delete': 'حذف',
              'Save': 'حفظ',
              'Cancel': 'إلغاء',
              'Add Text': 'إضافة نص',
            }[english] ??
            english;

  Finder get search => find.byWidgetPredicate(
    (widget) =>
        widget is TextField &&
        widget.decoration?.hintText == label('Search library'),
  );
  Finder get grid => find.byType(PagedLibraryGrid);
  GridView get gridView => tester.widget<GridView>(
    find.descendant(of: grid, matching: find.byType(GridView)),
  );
  int get visibleCount =>
      (gridView.childrenDelegate as SliverChildBuilderDelegate).childCount!;
  Finder card(String name) =>
      find.ancestor(of: find.text(name), matching: find.byType(Card));

  static Future<void> fonts() async {
    for (final font in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  }

  static List<Graphic> graphics() => [
    for (var i = 0; i < 40; i++)
      Graphic(
        id: 'saved-$i',
        name: 'Saved ${i < 20 ? 'Alpha' : 'Beta'} $i',
        svg: i == 0 ? null : librarySidebarSvg,
        text: i == 0 ? 'مكتبة Library' : null,
        fontSize: 20,
        width: 40,
        height: 20,
      ),
    Graphic(
      id: 'long',
      name: 'Saved extraordinarily long name مكتبة طويلة جدًا',
      svg: librarySidebarSvg,
    ),
    Graphic(id: 'raw-rectangle', name: 'Rectangle', svg: librarySidebarSvg),
  ];

  static Future<LibrarySidebarFixture> open(
    WidgetTester tester, {
    String locale = 'en',
    double width = 1360,
    ThemeMode theme = ThemeMode.light,
    double textScale = 1,
    GlobalKey? captureKey,
  }) async {
    rootBundle.clear();
    final oldPrefs = SharedPreferencesAsyncPlatform.instance;
    final oldAudio = AudioplayersPlatformInterface.instance;
    final oldGlobal = GlobalAudioplayersPlatformInterface.instance;
    final prefs = LibrarySidebarPreferences({
      'mbsketch.language': locale,
      'opendoodler.library': jsonEncode(
        graphics().map((g) => g.toJson()).toList(),
      ),
      'opendoodler.templates': jsonEncode([
        Scene(
          id: 'saved-template',
          name: 'Saved Template',
          graphics: [Graphic(id: 'template-graphic', svg: librarySidebarSvg)],
        ).toJson(),
      ]),
    });
    SharedPreferencesAsyncPlatform.instance = prefs;
    AudioplayersPlatformInterface.instance = DelayedPausePlatform();
    GlobalAudioplayersPlatformInterface.instance = SilentAudioGlobal();
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    tester.platformDispatcher.platformBrightnessTestValue =
        theme == ThemeMode.dark ? Brightness.dark : Brightness.light;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      SharedPreferencesAsyncPlatform.instance = oldPrefs;
      AudioplayersPlatformInterface.instance = oldAudio;
      GlobalAudioplayersPlatformInterface.instance = oldGlobal;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
    });
    await tester.pumpWidget(
      captureKey == null
          ? const MBSketchApp(
              demoProjectBuilder: legacyDemoProject,
              showDemo: true,
            )
          : RepaintBoundary(
              key: captureKey,
              child: const MBSketchApp(
                demoProjectBuilder: legacyDemoProject,
                showDemo: true,
              ),
            ),
    );
    final dynamic window = tester.state(find.byType(EditorWindow));
    final fixture = LibrarySidebarFixture(tester, window, locale, prefs);
    await fixture.until(() => window.ready as bool);
    await fixture.settle();
    if (width < 1100) {
      await fixture.tap(find.byTooltip(fixture.label('Library')));
    }
    expect(fixture.search, findsOneWidget);
    return fixture;
  }

  Future<void> until(bool Function() condition) async {
    for (var i = 0; i < 300 && !condition(); i++) {
      await pumpRealIoFrame(tester);
    }
    expect(condition(), isTrue, reason: 'Library fixture boundary timed out');
  }

  Future<void> settle() async {
    for (var i = 0; i < 10; i++) {
      await pumpRealIoFrame(
        tester,
        frameDuration: const Duration(milliseconds: 40),
      );
    }
  }

  Future<void> tap(Finder finder) async {
    await tester.tap(finder);
    await settle();
  }

  Future<void> tab(String name) => tap(find.byTooltip(label(name)));
  Future<void> query(String value) async {
    await tester.enterText(search, value);
    await settle();
    if (window.libraryTab == 1) {
      await until(
        () =>
            !library.state.busy &&
            library.state.graphicsQuery == value.trim().toLowerCase(),
      );
    }
  }
}

void main() {
  setUpAll(LibrarySidebarFixture.fonts);
  for (final locale in ['en', 'ar']) {
    for (final width in [800.0, 1360.0]) {
      testWidgets(
        'real library catalog/filter/IDs/manage/adjacent tabs $locale $width',
        (tester) async {
          final f = await LibrarySidebarFixture.open(
            tester,
            locale: locale,
            width: width,
            theme: locale == 'ar' ? ThemeMode.dark : ThemeMode.light,
          );
          final initial = f.editor.state.project;
          expect(f.library.state.graphics.length, 20);
          expect(f.library.state.graphicsTotal, 42);
          await f.query('RECTANGLE');
          expect(f.window.filter, 'rectangle');
          expect(f.tester.widget<PagedLibraryGrid>(f.grid).itemCount, 2);
          expect(
            find.text(locale == 'ar' ? 'مستطيل' : 'Rectangle'),
            findsOneWidget,
          );
          expect(f.library.state.graphicsQuery, '');
          await f.query(locale == 'ar' ? 'مستطيل' : 'rectangle');
          expect(f.tester.widget<PagedLibraryGrid>(f.grid).itemCount, 2);
          await f.tap(f.card(locale == 'ar' ? 'مستطيل' : 'Rectangle'));
          await f.until(
            () =>
                f.editor.state.scene.graphics.length ==
                initial.scenes.first.graphics.length + 1,
          );
          final builtin = f.editor.state.scene.graphics.last;
          expect(builtin.name, 'Rectangle');
          expect(builtin.svg, contains('<svg'));
          f.editor.undo();
          expect(f.editor.state.project, same(initial));
          await f.query('Saved Alpha 0');
          expect(f.tester.widget<PagedLibraryGrid>(f.grid).itemCount, 0);
          expect(f.library.state.graphicsQuery, '');
          await f.tab('Graphics');
          await f.until(() => f.library.state.graphicsQuery == 'saved alpha 0');
          expect(f.tester.widget<PagedLibraryGrid>(f.grid).itemCount, 1);
          final stored = f.library.state.graphics.single;
          await f.tap(f.card(stored.name));
          final added = f.editor.state.scene.graphics.last;
          expect(added.id, isNot(stored.id));
          expect(added.text, stored.text);
          expect(added.sourceJson, stored.sourceJson);
          expect(f.editor.state.selection, {added.id});
          f.editor.undo();
          expect(f.editor.state.project, same(initial));
          f.editor.redo();
          expect(f.editor.state.scene.graphics.last.id, added.id);
          final after = f.editor.state.project;
          await f.tap(find.byTooltip(f.label('Manage library')));
          expect(find.byType(LibraryManager), findsOneWidget);
          await tester.enterText(
            find.descendant(
              of: find.byType(LibraryManager),
              matching: f.search,
            ),
            'Saved Beta',
          );
          await f.until(() => f.library.state.graphicsQuery == 'saved beta');
          await f.tap(find.byTooltip(f.label('Close')));
          await f.until(() => f.library.state.graphicsQuery == 'saved alpha 0');
          expect(f.window.filter, 'saved alpha 0');
          await f.query(locale == 'ar' ? 'مستطيل' : 'rectangle');
          expect(f.library.state.graphics.length, locale == 'ar' ? 0 : 1);
          expect(
            f.tester.widget<PagedLibraryGrid>(f.grid).itemCount,
            locale == 'ar' ? 0 : 1,
          );
          await f.tab('Text');
          expect(find.text(f.label('Add Text')), findsOneWidget);
          await f.tap(find.text(f.label('Add Text')));
          expect(find.byType(TextEditorDialog), findsOneWidget);
          await f.tap(find.text(f.label('Cancel')));
          expect(f.editor.state.project, same(after));
          await f.query('Saved Template');
          await f.tab('Templates');
          expect(
            find.widgetWithText(ListTile, 'Saved Template'),
            findsOneWidget,
          );
          await f.tap(find.widgetWithText(ListTile, 'Saved Template'));
          expect(f.editor.state.project.scenes.length, after.scenes.length + 1);
          expect(f.editor.state.scene.id, isNot('saved-template'));
          expect(f.editor.state.scene.graphics.single.id, 'template-graphic');
          f.editor.undo();
          expect(f.editor.state.project, same(after));
          expect(
            find.text(
              locale == 'ar' ? 'استيراد PNG / JPEG' : 'Import PNG / JPEG',
            ),
            findsOneWidget,
          );
          expect(
            find.text(locale == 'ar' ? 'استيراد SVG' : 'Import SVG'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final width in [800.0, 1360.0]) {
    testWidgets('real library batch/page/key reset $width', (tester) async {
      final f = await LibrarySidebarFixture.open(tester, width: width);
      await f.tab('Graphics');
      final builtIns = (f.window.catalog as List<Map<String, dynamic>>)
          .where((item) => item['category'] == 'Graphics')
          .toList();
      final builtInCount = builtIns.length;
      expect(
        builtIns.map((item) => item['asset']).toSet(),
        hasLength(builtInCount),
      );
      for (final asset in [dashDemoAsset, flutterDemoAsset]) {
        expect(builtIns.where((item) => item['asset'] == asset), hasLength(1));
      }
      expect(
        f.tester.widget<PagedLibraryGrid>(f.grid).itemCount,
        builtInCount + 20,
      );
      expect(f.visibleCount, 20);
      final savedFirstPage = f.library.state.graphics;
      final readsBeforeLocalBatch = f.preferences.libraryReads;
      await f.tap(find.text(f.label('Load more graphics')));
      expect(f.visibleCount, builtInCount + 20);
      expect(f.library.state.graphics, same(savedFirstPage));
      expect(f.preferences.libraryReads, readsBeforeLocalBatch);
      expect(f.library.state.graphics.length, 20);
      await f.tap(find.text(f.label('Load more graphics')));
      await f.until(() => f.library.state.graphics.length == 40);
      expect(f.visibleCount, builtInCount + 40);
      expect(f.library.state.graphics.map((g) => g.id).toSet(), hasLength(40));
      await f.tap(find.text(f.label('Load more graphics')));
      await f.until(() => !f.library.state.hasMoreGraphics);
      final totalSaved = LibrarySidebarFixture.graphics().length;
      expect(f.visibleCount, builtInCount + totalSaved);
      expect(f.library.state.graphics, hasLength(totalSaved));
      expect(
        f.library.state.graphics.map((g) => g.id).toSet(),
        hasLength(totalSaved),
      );
      final expanded = tester.state(
        find.descendant(of: f.grid, matching: find.byType(Scrollable)),
      );
      await f.query('Saved Beta');
      expect(f.visibleCount, 20);
      expect(
        f.tester.widget<PagedLibraryGrid>(f.grid).key,
        const ValueKey((1, 'saved beta')),
      );
      final reset = tester.state(
        find.descendant(of: f.grid, matching: find.byType(Scrollable)),
      );
      expect(reset, isNot(same(expanded)));
      await f.tab('Shapes');
      expect(f.visibleCount, 0);
      await f.query('');
      expect(f.visibleCount, 10);
      expect(f.library.state.graphicsQuery, 'saved beta');
      await f.tab('Graphics');
      await f.until(() => f.library.state.graphicsQuery == '');
      expect(f.library.state.graphics.length, 20);
      expect(f.visibleCount, 20);
      expect(tester.takeException(), isNull);
    });
  }

  for (final config in [
    (locale: 'en', width: 800.0),
    (locale: 'ar', width: 1360.0),
  ]) {
    testWidgets(
      'real library menu validation/cancel/failure/rename/delete ${config.locale} ${config.width}',
      (tester) async {
        final f = await LibrarySidebarFixture.open(
          tester,
          locale: config.locale,
          width: config.width,
        );
        await f.tab('Graphics');
        await f.query('Saved Alpha 0');
        await f.tap(f.card('Saved Alpha 0'));
        final placed = f.editor.state.scene.graphics.last;
        final project = f.editor.state.project;
        Future<void> action(String label) async {
          final menu = find.descendant(
            of: f.card(f.library.state.graphics.single.name),
            matching: find.byType(LibraryItemMenu),
          );
          await f.tap(
            find.descendant(
              of: menu,
              matching: find.byType(PopupMenuButton<String>),
            ),
          );
          await f.tap(find.text(f.label(label)));
        }

        await action('Rename');
        await tester.enterText(find.byType(TextFormField), '   ');
        await f.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(f.label('Save')),
          ),
        );
        expect(
          find.text(config.locale == 'ar' ? 'أدخل اسمًا' : 'Enter a name'),
          findsOneWidget,
        );
        await tester.enterText(find.byType(TextFormField), 'Cancelled change');
        await f.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(f.label('Cancel')),
          ),
        );
        expect(f.library.state.graphics.single.name, 'Saved Alpha 0');
        await action('Rename');
        await tester.enterText(
          find.byType(TextFormField),
          '  Saved Alpha 0 renamed  ',
        );
        f.preferences.failLibraryRead = true;
        await f.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(f.label('Save')),
          ),
        );
        expect(find.text('Bad state: QA library read failed'), findsOneWidget);
        expect(f.library.state.graphics.single.name, 'Saved Alpha 0');
        f.preferences.failLibraryRead = false;
        await action('Rename');
        await tester.enterText(
          find.byType(TextFormField),
          '  Saved Alpha 0 renamed  ',
        );
        await f.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(f.label('Save')),
          ),
        );
        await f.until(
          () => f.library.state.graphics.single.name == 'Saved Alpha 0 renamed',
        );
        expect(f.library.state.graphics.single.id, 'saved-0');
        expect(f.editor.state.project, same(project));
        expect(f.editor.state.scene.graphics.last.name, placed.name);
        f.preferences.failLibraryRead = true;
        await action('Delete');
        expect(find.text('Bad state: QA library read failed'), findsOneWidget);
        expect(f.library.state.graphics, hasLength(1));
        f.preferences.failLibraryRead = false;
        await action('Delete');
        await f.until(() => f.library.state.graphics.isEmpty);
        expect(f.editor.state.project, same(project));
        expect(f.editor.state.scene.graphics.last, same(placed));
        expect(tester.takeException(), isNull);
      },
    );
  }
}
