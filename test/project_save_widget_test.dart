import 'dart:convert';
import 'dart:io';

import 'package:file_picker_darwin/file_picker_darwin.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  testWidgets('recent file exposes update and independent save-copy actions', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 950));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    FilePickerDarwin.registerWith();
    final project = DoodleProject(title: 'Saved lesson');
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'opendoodler.recent': jsonEncode([project.toJson()]),
          'mbsketch.project.path.${project.id}': '/lesson.mbsketch',
        });
    const channel = MethodChannel('miguelruivo.flutter.plugins.filepicker');
    var updates = 0;
    var dialogs = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == 'save') dialogs++;
      if (call.method == 'readProject') return project.encode();
      if (call.method == 'updateProject') {
        updates++;
        expect((call.arguments as Map)['expected'], project.encode());
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    await tester.pumpWidget(const MBSketchApp());
    await (() async {
      for (
        var i = 0;
        i < 40 && find.text('Saved lesson').evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
    })();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved lesson'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Update Project'), findsOneWidget);
    await tester.tap(find.byTooltip('Update Project'));
    await tester.pumpAndSettle();
    expect(updates, 1);
    expect(find.text('Project updated'), findsOneWidget);
    await tester.tap(find.text('File'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save a New Copy'));
    await tester.pumpAndSettle();
    expect(dialogs, 1);
    expect(updates, 1);
    // Cancelling Save a New Copy keeps the linked-file update action.
    expect(find.byTooltip('Update Project'), findsOneWidget);
    await tester.tap(find.text('File'));
    await tester.pumpAndSettle();
    expect(find.text('Update Project'), findsOneWidget);
    expect(find.text('Save a New Copy'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  }, skip: !Platform.isMacOS);
}
