import 'dart:async';
import 'dart:io';

import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/project_files/presentation/project_save/project_save_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/export_session/presentation/export/export_dialog.dart';
import 'package:mbsketch/features/platform_export/presentation/platform_destination/platform_destination_dialog.dart';

import 'library_sidebar_workflow_test.dart' show LibrarySidebarFixture;
import 'support/async_test_driver.dart';

/// Real EditorWindow consumers with controlled file-picker transport. These
/// scenarios make no claim about a native sheet or actual user-destination I/O.
class _SavePicker extends FilePickerPlatform {
  int calls = 0;
  VoidCallback? beforeReturn;
  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    calls++;
    beforeReturn?.call();
    return Uri.file('/saved-A.mbsketch');
  }
}

Finder get _exportChooser => find.byWidgetPredicate(
  (widget) => widget is PlatformDestinationDialog || widget is ExportDialog,
);

Future<void> _cancelExport(LibrarySidebarFixture fixture) async {
  final cancel = find.descendant(
    of: _exportChooser,
    matching: find.text('Cancel'),
  );
  await fixture.tap(cancel);
}

void main() {
  setUpAll(LibrarySidebarFixture.fonts);
  late _SavePicker picker;
  setUp(() {
    final previous = FilePickerPlatform.instance;
    picker = _SavePicker();
    FilePickerPlatform.instance = picker;
    addTearDown(() => FilePickerPlatform.instance = previous);
  });

  testWidgets(
    'repeated export requests share exactly one chooser and reset after cancellation',
    (tester) async {
      final fixture = await LibrarySidebarFixture.open(tester);
      final dynamic window = fixture.window;
      final Future<void> first = window.export();
      final Future<void> second = window.export();
      expect(second, same(first));
      await fixture.until(() => _exportChooser.evaluate().isNotEmpty);
      expect(_exportChooser, findsOneWidget);
      final Future<void> whileChoosing = window.export();
      expect(whileChoosing, same(first));
      await _cancelExport(fixture);
      await pumpPendingOperation(tester, first);
      expect(_exportChooser, findsNothing);
      expect(picker.calls, 0);
      final Future<void> retry = window.export();
      expect(retry, isNot(same(first)));
      await fixture.until(() => _exportChooser.evaluate().isNotEmpty);
      expect(_exportChooser, findsOneWidget);
      await _cancelExport(fixture);
      await pumpPendingOperation(tester, retry);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'an export queued for the previous document cannot export its replacement',
    (tester) async {
      final fixture = await LibrarySidebarFixture.open(tester);
      final Future<void> pending = fixture.window.export();
      final replacement = DoodleProject(
        title: 'Replacement before export starts',
      );
      fixture.editor.load(replacement);
      (fixture.window.projectSave as ProjectSaveCubit).attach();
      await pumpPendingOperation(tester, pending);
      expect(_exportChooser, findsNothing);
      expect(fixture.editor.state.project, same(replacement));
      expect(picker.calls, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'unmount before queued export startup opens no chooser or picker',
    (tester) async {
      final fixture = await LibrarySidebarFixture.open(tester);
      final Future<void> pending = fixture.window.export();
      await tester.pumpWidget(const SizedBox());
      await pumpPendingOperation(tester, pending);
      expect(_exportChooser, findsNothing);
      expect(picker.calls, 0);
      expect(tester.takeException(), isNull);
    },
  );

  for (final action in ['Discard', 'Save']) {
    testWidgets(
      'close decision $action cannot authorize a replacement document',
      (tester) async {
        final fixture = await LibrarySidebarFixture.open(tester);
        final dynamic window = fixture.window;
        fixture.editor.change(
          fixture.editor.state.project.copyWith(title: 'Unsaved A'),
        );
        await fixture.settle();
        final Future<bool> closing = window.mayClose();
        await fixture.until(
          () => find.text('Unsaved changes').evaluate().isNotEmpty,
        );
        final replacement = DoodleProject(title: 'Replacement B');
        fixture.editor.load(replacement);
        (window.projectSave as ProjectSaveCubit).attach();
        await fixture.settle();
        final button = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(action),
        );
        await fixture.tap(button);
        expect(await pumpPendingOperation(tester, closing), false);
        expect(fixture.editor.state.project, same(replacement));
        expect(fixture.editor.dirty, false);
        expect(picker.calls, 0);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'document switch during a close-triggered save rejects the old close decision',
    (tester) async {
      final fixture = await LibrarySidebarFixture.open(tester);
      final dynamic window = fixture.window;
      final saves = window.projectSave as ProjectSaveCubit;
      saves.attach();
      fixture.editor.change(
        fixture.editor.state.project.copyWith(title: 'Unsaved A'),
      );
      await fixture.settle();
      final replacement = DoodleProject(title: 'Replacement during save');
      picker.beforeReturn = () {
        fixture.editor.load(replacement);
        saves.attach();
      };
      final Future<bool> closing = window.mayClose();
      await fixture.until(
        () => find.text('Unsaved changes').evaluate().isNotEmpty,
      );
      await fixture.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Save'),
        ),
      );
      expect(await pumpPendingOperation(tester, closing), false);
      expect(picker.calls, 1);
      expect(fixture.editor.state.project, same(replacement));
      expect(fixture.editor.dirty, false);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'post-write metadata completion cannot report current-session success after a switch',
    (tester) async {
      final fixture = await LibrarySidebarFixture.open(tester);
      final dynamic window = fixture.window;
      final saves = window.projectSave as ProjectSaveCubit;
      final original = fixture.editor.state.project;
      saves.attach(path: '/A.mbsketch', contents: original.encode());
      final entered = Completer<void>(), release = Completer<void>();
      const channel = MethodChannel('miguelruivo.flutter.plugins.filepicker');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'updateProject') return null;
        expect(call.method, 'rememberProject');
        entered.complete();
        await release.future;
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final Future<bool> pending = window.save();
      await fixture.until(() => entered.isCompleted);
      final replacement = DoodleProject(
        title: 'B opened after successful A write',
      );
      fixture.editor.load(replacement);
      saves.attach(path: '/B.mbsketch', contents: replacement.encode());
      release.complete();
      expect(await pumpPendingOperation(tester, pending), false);
      // A genuinely completed write may retain its own correct recent-file data.
      expect(
        await window.store.prefs.getString(
          'mbsketch.project.path.${original.id}',
        ),
        '/A.mbsketch',
      );
      expect(
        await window.store.prefs.getString(
          'mbsketch.project.path.${replacement.id}',
        ),
        isNull,
      );
      expect(saves.state.path, '/B.mbsketch');
      expect(fixture.editor.state.project, same(replacement));
      expect(fixture.editor.dirty, false);
      expect(tester.takeException(), isNull);
    },
    skip: !Platform.isMacOS,
  );
}
