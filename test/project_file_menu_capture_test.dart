// Matched headless captures of the real File menu and themed header.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_system/presentation/branding/brand_logo.dart';
import 'package:mbsketch/features/home/presentation/home/widgets/home_brand.dart';
import 'package:mbsketch/features/design_system/presentation/menus/app_menu.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/widgets/application_header.dart';
import 'package:mbsketch/features/design_system/presentation/theme/header_menu_tokens.dart';

import 'library_sidebar_workflow_test.dart' show LibrarySidebarFixture;
import 'project_file_menu_workflow_test.dart' show ProjectFileMenuFixture;

void main() {
  setUpAll(() async {
    await LibrarySidebarFixture.fonts();
    await (FontLoader(
      'Outfit',
    )..addFont(rootBundle.load('assets/fonts/Outfit.ttf'))).load();
  });
  final output = Platform.environment['MBSKETCH_FILE_CAPTURE'];
  final captures = <Map<String, Object?>>[];
  final crossings = <Map<String, Object?>>[];
  setUpAll(() async {
    if (output != null) {
      if (await Directory(output).exists()) {
        throw StateError('Fresh File capture group required');
      }
      await Directory(output).create(recursive: true);
    }
  });
  tearDownAll(() async {
    if (output == null) return;
    final fonts = <String, String>{};
    for (final path in [
      'assets/fonts/Outfit.ttf',
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Tajawal-Regular.ttf',
      'fonts/MaterialIcons-Regular.otf',
    ]) {
      final data = await rootBundle.load(path);
      fonts[path] = sha256.convert(data.buffer.asUint8List()).toString();
    }
    final source = <String, String>{};
    for (final path in [
      'lib/features/editor/presentation/editor_window/editor_app.dart',
      'lib/features/design_system/presentation/menus/app_menu.dart',
      'test/project_file_menu_capture_test.dart',
      'test/project_file_menu_workflow_test.dart',
      'test/library_sidebar_workflow_test.dart',
    ]) {
      source[path] = sha256.convert(await File(path).readAsBytes()).toString();
    }
    await File('$output/capture-manifest.json').writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'protocol': 'Actual EditorWindow header and File popup root-layer crop; headless Flutter only',
        'dpr': 1,
        'fonts': fonts,
        'matrix': {
          'locales': ['en', 'ar'],
          'themes': ['light', 'dark'],
          'baseWidths': [599, 600, 601, 1360],
          'baseTextScales': [1, 1.2],
          'height': 900,
          'states': ['fresh', 'launcher', 'linked', 'saving'],
          'variantWidth': 601,
          'variantTextScale': 1,
        },
        'assets': {
          'assets/branding/mbsketch-symbol.png': sha256
              .convert(
                (await rootBundle.load('assets/branding/mbsketch-symbol.png'))
                    .buffer
                    .asUint8List(),
              )
              .toString(),
        },
        'sourceHashes': source,
        'captures': captures,
        'crossings': crossings,
      }),
    );
  });

  Finder header() => find.byWidgetPredicate((widget) {
    if (widget is ApplicationHeader) return true;
    if (widget is! SizedBox || widget.height != 48 || widget.child is! Row) {
      return false;
    }
    final row = widget.child! as Row;
    if (row.children.first is! Padding) return false;
    final brand = (row.children.first as Padding).child;
    return brand is BrandLogo ||
        (brand is SizedBox && brand.child is HomeBrand);
  });
  List<Object?> resources(ProjectFileMenuFixture f) => [
    f.window.editor,
    f.window.store,
    f.window.art,
    f.window.audio,
    f.window.drawing,
    f.window.playbackScope,
    f.window.transform,
    f.window.previewTime,
    f.window.ticker,
    f.window.projectSave,
  ];
  void sameResources(ProjectFileMenuFixture f, List<Object?> initial) {
    final current = resources(f);
    for (var i = 0; i < initial.length; i++) {
      expect(identical(initial[i], current[i]), isTrue);
    }
  }

  Map<String, Object?> observations(ProjectFileMenuFixture f) {
    final button = f.tester.widget<AppMenuButton<String>>(f.button);
    final bounds = f.tester.getRect(f.button);
    return {
      'launched': f.window.launched,
      'saving': f.window.projectSave.state.saving,
      'canUpdate': f.window.projectSave.state.canUpdate,
      'compact': button.icon != null,
      'buttonRect': [bounds.left, bounds.top, bounds.width, bounds.height],
      'itemValues': f.items.map((w) => w.value).toList(),
      'itemEnabled': f.items.map((w) => w.enabled).toList(),
      'focusedItem': f.focusedItem,
      'focusLabel': FocusManager.instance.primaryFocus?.debugLabel,
    };
  }

  Future<ProjectFileMenuFixture> openFixture(
    WidgetTester tester,
    String locale,
    ThemeMode theme,
    double width,
    double scale,
  ) async {
    final base = await LibrarySidebarFixture.open(
      tester,
      locale: locale,
      width: 1360,
      theme: theme,
      textScale: scale,
    );
    final f = ProjectFileMenuFixture(base);
    f.window.editor.load(
      f.window.editor.state.project.copyWith(
        title: 'QA extraordinarily long project title مشروع تجريبي بعنوان عربي وإنجليزي طويل جدًا',
      ),
    );
    await base.until(() => !f.window.editor.state.busy);
    tester.view.physicalSize = Size(width, 900);
    await base.settle();
    return f;
  }

  Future<void> capture(
    ProjectFileMenuFixture f,
    String name,
    String stage,
  ) async {
    await f.base.settle();
    expect(
      f.tester.takeException(),
      isNull,
      reason: 'header/menu framework or overflow',
    );
    final Rect rect;
    if (stage == 'header') {
      expect(header(), findsOneWidget);
      rect = f.tester.getRect(header());
      final compact = HeaderMenuTokens.usesCompactEditor(
        f.tester.view.physicalSize.width / f.tester.view.devicePixelRatio,
        MediaQuery.textScalerOf(f.tester.element(header())).scale(1),
      );
      expect(
        rect.height,
        f.window.launched && !compact
            ? HeaderMenuTokens.editorExpandedHeight
            : HeaderMenuTokens.editorCompactHeight,
      );
    } else {
      expect(f.items, isNotEmpty);
      rect = f.popupItems
          .evaluate()
          .map((e) {
            final box = e.findRenderObject()! as RenderBox;
            return box.localToGlobal(Offset.zero) & box.size;
          })
          .reduce((a, b) => a.expandToInclude(b))
          .inflate(12)
          .intersect(Offset.zero & f.tester.view.physicalSize);
    }
    final metadata = observations(f);
    if (output == null) return;
    await f.tester.runAsync(() async {
      // Read the existing root layer without adding a production wrapper.
      final layer =
          // ignore: invalid_use_of_protected_member
          f.tester.binding.renderViews.single.layer! as OffsetLayer;
      final image = await layer.toImage(rect, pixelRatio: 1);
      try {
        final rgba = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
        final png = (await image.toByteData(format: ui.ImageByteFormat.png))!
            .buffer
            .asUint8List();
        final file = File('$output/$name-$stage.png');
        if (await file.exists()) throw StateError('Capture overwrite refused');
        await file.writeAsBytes(png);
        captures.add({
          'name': '$name-$stage',
          'geometry': [
            rect.left,
            rect.top,
            rect.width,
            rect.height,
            image.width,
            image.height,
          ],
          'rgbaSha256': sha256.convert(rgba).toString(),
          'pngSha256': sha256.convert(png).toString(),
          'observations': metadata,
        });
      } finally {
        image.dispose();
      }
    });
  }

  Future<void> scenario(
    WidgetTester tester,
    String locale,
    ThemeMode theme,
    double width,
    double scale,
    String state,
  ) async {
    final f = await openFixture(tester, locale, theme, width, scale);
    final initial = resources(f);
    final project = f.window.editor.state.project;
    Future<void> Function()? finishSave;
    if (state == 'launcher') {
      await f.open();
      await f.choose('close');
      expect(f.window.launched, isFalse);
    } else if (state == 'linked') {
      f.window.projectSave.attach(
        path: '/qa-only-synthetic.mbsketch',
        contents: project.encode(),
      );
      await f.base.settle();
    } else if (state == 'saving') {
      final previous = FilePickerPlatform.instance;
      FilePickerDarwin.registerWith();
      final pending = Completer<Object?>();
      const channel = MethodChannel('miguelruivo.flutter.plugins.filepicker');
      var entered = false;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) {
        if (call.method == 'save') {
          entered = true;
          return pending.future;
        }
        return Future<Object?>.value();
      });
      final saving = f.window.projectSave.save(project) as Future<bool>;
      finishSave = () async {
        if (!pending.isCompleted) pending.complete(null);
        await tester.runAsync(() => saving.timeout(const Duration(seconds: 3)));
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        );
        FilePickerPlatform.instance = previous;
      };
      addTearDown(finishSave);
      await f.base.until(() => entered);
      await f.base.settle();
      expect(f.window.projectSave.state.saving, isTrue);
    }
    final name =
        '$locale-${theme.name}-${width.toInt()}-scale${(scale * 10).round()}-$state';
    await capture(f, name, 'header');
    await f.open();
    expect(
      f.items.map((w) => w.value),
      state == 'launcher'
          ? ['new', 'open']
          : ['new', 'open', 'save', 'saveCopy', 'close'],
    );
    await capture(f, name, 'popup');
    await f.dismiss();
    sameResources(f, initial);
    expect(identical(project, f.window.editor.state.project), isTrue);
    if (finishSave != null) await finishSave();
  }

  for (final locale in ['en', 'ar']) {
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      for (final width in [599.0, 600.0, 601.0, 1360.0]) {
        for (final scale in [1.0, 1.2]) {
          testWidgets(
            'File captures $locale ${theme.name} $width $scale fresh',
            (tester) => scenario(tester, locale, theme, width, scale, 'fresh'),
          );
        }
      }
      for (final state in ['launcher', 'linked', 'saving']) {
        testWidgets(
          'File captures $locale ${theme.name} $state',
          (tester) => scenario(tester, locale, theme, 601, 1, state),
        );
      }
      testWidgets('File open-popup600 trace $locale ${theme.name}', (
        tester,
      ) async {
        final f = await openFixture(tester, locale, theme, 599, 1);
        final initial = resources(f), project = f.window.editor.state.project;
        await f.open();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await f.base.settle();
        final route = ModalRoute.of(tester.element(f.popupItems.first));
        final records = <Map<String, Object?>>[];
        for (final width in [599.0, 600.0, 601.0, 600.0, 599.0]) {
          tester.view.physicalSize = Size(width, 900);
          await f.base.settle();
          expect(f.popupItems, findsWidgets);
          sameResources(f, initial);
          expect(identical(project, f.window.editor.state.project), isTrue);
          expect(tester.takeException(), isNull);
          records.add({
            'width': width,
            ...observations(f),
            'routeSame': identical(
              route,
              ModalRoute.of(tester.element(f.popupItems.first)),
            ),
            'routeCurrent': route?.isCurrent,
            'resourcesSame': true,
            'projectSame': true,
          });
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await f.base.settle();
        records.add({'phase': 'Tab', ...observations(f)});
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await f.base.settle();
        records.add({'phase': 'ShiftTab', ...observations(f)});
        await f.dismiss();
        crossings.add({
          'name': '$locale-${theme.name}-resize',
          'records': records,
          'escapeDismissed': f.items.isEmpty,
        });
      });
    }
  }
}
