import 'dart:convert';
import 'dart:async';

import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';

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

Future<
  ({
    EditorCubit editor,
    PendingProjectFile pendingFile,
    Future<void> Function() settle,
  })
>
openGestureFixture(
  WidgetTester tester,
  ({String locale, double width}) config,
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
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
    }

    await tester.pumpAndSettle();
  }

  for (var i = 0; i < 100 && find.text(project.title).evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 30));
  }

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
  return (editor: editor, pendingFile: pendingFile, settle: settle);
}
