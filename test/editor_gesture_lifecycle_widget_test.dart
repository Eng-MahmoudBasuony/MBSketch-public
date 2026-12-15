import 'dart:convert';
import 'dart:async';

import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/drawing_surface.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

final class PendingProjectFile extends DarwinPlatformFile {
  PendingProjectFile()
    : super(name: 'fixture.json', uri: Uri.parse('memory:fixture.json'));
  final started = Completer<void>();
  final bytes = Completer<Uint8List>();
  @override
  Future<Uint8List> readAsBytes() {
    if (!started.isCompleted) started.complete();
    return bytes.future;
  }
}

class ProjectReadPicker extends FilePickerPlatform {
  ProjectReadPicker(this.file);
  final PendingProjectFile file;
  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    DarwinOptions darwinOptions = const DarwinOptions(),
    AndroidOptions androidOptions = const AndroidOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => file;
}

void main() {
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
    (locale: 'en', width: 1360.0),
    (locale: 'ar', width: 800.0),
  ]) {
    for (final action in ['new', 'open-end', 'open-cancel']) {
      testWidgets('project lifecycle UI $action ${config.locale}', (
        tester,
      ) async {
        rootBundle.clear();
        final previous = SharedPreferencesAsyncPlatform.instance;
        final previousPicker = FilePickerPlatform.instance;
        final pendingFile = PendingProjectFile();
        FilePickerPlatform.instance = ProjectReadPicker(pendingFile);
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox());
          SharedPreferencesAsyncPlatform.instance = previous;
          FilePickerPlatform.instance = previousPicker;
        });
        tester.view.physicalSize = Size(config.width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final graphic = Graphic(
          id: 'moving',
          x: 300,
          y: 220,
          width: 120,
          height: 90,
          duration: 3,
          svg: '<svg width="120" height="90"><rect x="2" y="2" width="116" height="86" fill="white" stroke="black"/></svg>',
        );
        final project = DoodleProject(
          title: 'History pointer fixture',
          scenes: [
            Scene(graphics: [graphic]),
          ],
        );
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.withData({
              'opendoodler.recent': jsonEncode([project.toJson()]),
              'mbsketch.language': config.locale,
            });
        await tester.pumpWidget(const MBSketchApp());
        Future<void> settle() async {
          await (() async {
            for (var i = 0; i < 10; i++) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 30)),
              );
              await tester.pump();
            }
          })();
          await tester.pumpAndSettle();
        }

        await (() async {
          for (
            var i = 0;
            i < 100 && find.text(project.title).evaluate().isEmpty;
            i++
          ) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 30)),
            );
            await tester.pump(const Duration(milliseconds: 30));
          }
        })();
        await tester.ensureVisible(find.text(project.title));
        await tester.pumpAndSettle();
        await tester.tap(find.text(project.title));
        await settle();
        final editor = tester
            .widgetList<BlocBuilder<EditorCubit, EditorState>>(
              find.byWidgetPredicate(
                (w) => w is BlocBuilder<EditorCubit, EditorState>,
              ),
            )
            .single
            .bloc!;
        editor.select('moving');
        await settle();
        Offset center() {
          final surface = find.byType(DrawingSurface);
          final fit = tester.widget<DrawingSurface>(surface).fit;
          return (tester.renderObject(surface) as RenderBox).localToGlobal(
            editor.state.scene.graphics.single.rect.center * fit,
          );
        }

        final before = editor.state.project;
        final dynamic window = tester.state(find.byType(EditorWindow));
        if (action != 'new') {
          final commands =
              window.nativeCommands(editor.state) as Map<String, VoidCallback?>;
          expect(commands['Open Project'], isNotNull);
          commands['Open Project']!();
          await settle();
          expect(pendingFile.started.isCompleted, isTrue);
        }

        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        final held = await tester.startGesture(
          center(),
          pointer: 7,
          kind: PointerDeviceKind.mouse,
        );
        await held.moveBy(const Offset(35, 20));
        await held.moveBy(const Offset(8, 3));
        await settle();
        expect(
          editor.state.scene.graphics.single.rect,
          isNot(before.scenes.first.graphics.single.rect),
        );
        if (action == 'new') {
          final commands =
              window.nativeCommands(editor.state) as Map<String, VoidCallback?>;
          expect(commands['New Project'], isNotNull);
          commands['New Project']!();
          await settle();
          final discard = config.locale == 'ar' ? 'تجاهل' : 'Discard';
          expect(find.text(discard), findsOneWidget);
          expect(editor.canUndo, isTrue);
          expect(window.dragging, isFalse);
          await tester.tap(find.text(discard));
          await settle();
          expect(find.byType(AlertDialog), findsOneWidget);
          await tester.enterText(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(TextField),
            ),
            'Replacement QA',
          );
          await tester.tap(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(ElevatedButton),
            ),
          );
          await settle();
        } else {
          pendingFile.bytes.complete(
            Uint8List.fromList(
              utf8.encode(DoodleProject(title: 'Replacement QA').encode()),
            ),
          );
          await settle();
        }
        final loaded = editor.state.project;
        expect(loaded.id, isNot(before.id));
        expect(loaded.title, 'Replacement QA');
        if (action == 'open-cancel') {
          await held.cancel();
        } else {
          await held.up();
        }
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await settle();
        editor.undo();
        expect(editor.state.project, same(loaded));
        expect(tester.takeException(), isNull);
        await settle();
      });
    }
  }
}
