import 'support/legacy_demo_project.dart';
import 'support/async_test_driver.dart';

import 'dart:async';
import 'dart:io';

import 'package:audioplayers_platform_interface/audioplayers_platform_interface.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/raster_artwork.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'image_elements_test.dart' show docsPng;
import 'preview_start_widget_test.dart'
    show DelayedPausePlatform, SilentAudioGlobal;

// Controlled existing plugin boundary; no native-chooser or decoder claim.
class _Picker extends FilePickerDarwin {
  final pending = <Completer<PlatformFile?>>[];
  final extensions = <List<String>?>[];
  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) {
    extensions.add(allowedExtensions);
    final gate = Completer<PlatformFile?>();
    pending.add(gate);
    return gate.future;
  }
}

final class _ReadFile extends DarwinPlatformFile {
  _ReadFile(String name) : super(name: name, uri: Uri.file('/qa/$name'));
  final readStarted = Completer<void>();
  final bytes = Completer<Uint8List>();
  @override
  Future<Uint8List> readAsBytes() {
    readStarted.complete();
    return bytes.future;
  }
}

Future<void> _until(
  WidgetTester tester,
  bool Function() condition, {
  bool advanceStartupClock = false,
}) async {
  for (var i = 0; i < 250 && !condition(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester
        .pump(
          advanceStartupClock
              ? const Duration(milliseconds: 10)
              : Duration.zero,
        )
        .timeout(const Duration(seconds: 3));
  }
  expect(condition(), isTrue, reason: 'Controlled fixture boundary timed out');
}

Future<void> _finish(WidgetTester tester, Future<void> future) async {
  var done = false;
  Object? failure;
  StackTrace? stack;
  future.then(
    (_) => done = true,
    onError: (Object error, StackTrace trace) {
      failure = error;
      stack = trace;
      done = true;
    },
  );
  await _until(tester, () => done);
  if (failure != null) Error.throwWithStackTrace(failure!, stack!);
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

  Future<dynamic> open(
    WidgetTester tester,
    _Picker picker,
    String locale,
  ) async {
    rootBundle.clear();
    final oldPrefs = SharedPreferencesAsyncPlatform.instance;
    final oldPicker = FilePickerPlatform.instance;
    final oldAudio = AudioplayersPlatformInterface.instance;
    final oldGlobal = GlobalAudioplayersPlatformInterface.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({'mbsketch.language': locale});
    FilePickerPlatform.instance = picker;
    AudioplayersPlatformInterface.instance = DelayedPausePlatform();
    GlobalAudioplayersPlatformInterface.instance = SilentAudioGlobal();
    tester.view.physicalSize = const Size(1360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      SharedPreferencesAsyncPlatform.instance = oldPrefs;
      FilePickerPlatform.instance = oldPicker;
      AudioplayersPlatformInterface.instance = oldAudio;
      GlobalAudioplayersPlatformInterface.instance = oldGlobal;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      const MBSketchApp(demoProjectBuilder: legacyDemoProject, showDemo: true),
    );
    final dynamic window = tester.state(find.byType(EditorWindow));
    await _until(tester, () => window.ready as bool, advanceStartupClock: true);
    return window;
  }

  for (final locale in ['en', 'ar']) {
    testWidgets(
      'image actual import button preserves bytes, history and preview $locale',
      (tester) async {
        final picker = _Picker();
        debugPrint('IMAGE_QA step open');
        final dynamic window = await open(tester, picker, locale);
        debugPrint('IMAGE_QA step opened');
        final EditorCubit editor = window.editor;
        final original = editor.state.project;
        final originalCount = editor.state.scene.graphics.length;
        final libraryCount = window.libraryCubit.state.graphics.length;
        final file = _ReadFile('transparent.png');
        final Uint8List png = (await tester.runAsync(docsPng))!;
        final observed = <bool>[];
        final subscription = editor.stream.listen((state) {
          if (state.scene.graphics.length == originalCount + 1) {
            observed.add(window.preview as bool);
          }
        });
        await (() async {
          debugPrint('IMAGE_QA step preview');
          var started = false;
          final startup = (window.startPreview() as Future<void>).whenComplete(
            () => started = true,
          );
          await _until(tester, () => started);
          await pumpPendingOperation(tester, startup, maxFrames: 500);
          debugPrint('IMAGE_QA step preview started');
          expect(window.preview, isTrue);
        })();
        await tester.pump();
        await (() async {
          debugPrint('IMAGE_QA step tap');
          await tester.tap(
            find.text(
              locale == 'en' ? 'Import PNG / JPEG' : 'استيراد PNG / JPEG',
            ),
          );
          debugPrint('IMAGE_QA step tapped');
          await _until(tester, () => picker.pending.isNotEmpty);
          debugPrint('IMAGE_QA step picker reached');
          picker.pending.single.complete(file);
          await _until(tester, () => file.readStarted.isCompleted);
          debugPrint('IMAGE_QA step read reached');
          file.bytes.complete(png);
          await _until(
            tester,
            () => editor.state.scene.graphics.length == originalCount + 1,
          );
          debugPrint('IMAGE_QA step graphic added');
          await _until(tester, () => observed.isNotEmpty);
          debugPrint('IMAGE_QA step observer received');
        })();
        final added = editor.state.scene.graphics.last;
        expect(added.name, 'transparent.png');
        expect(added.duration, 5);
        expect(added.width, 200);
        expect(added.height, 100);
        expect(added.x, (original.settings.size.width - 200) / 2);
        expect(added.y, (original.settings.size.height - 100) / 2);
        expect(rasterBytes(rasterArtwork(added)!), png);
        expect(editor.state.selection, {added.id});
        expect(window.preview, isFalse);
        expect(observed, everyElement(isFalse));
        expect(window.libraryCubit.state.graphics.length, libraryCount);
        expect(picker.extensions.single, ['png', 'jpg', 'jpeg']);
        editor.undo();
        expect(editor.state.project, same(original));
        editor.redo();
        expect(editor.state.scene.graphics.last.id, added.id);
        debugPrint('IMAGE_QA step assertions complete');
        await _finish(tester, subscription.cancel());
        debugPrint('IMAGE_QA step subscription closed');
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final phase in ['picker', 'read']) {
    for (final action in [
      'project',
      'scene',
      'roundtrip',
      'same-id-load',
      'edit',
      'board',
      'close',
      'cancel',
      'read-error',
      'invalid',
    ]) {
      if (phase == 'read' && action == 'cancel') continue;
      testWidgets('image $phase await preserves existing $action policy', (
        tester,
      ) async {
        final picker = _Picker();
        final dynamic window = await open(tester, picker, 'en');
        final EditorCubit editor = window.editor;
        final project = DoodleProject(
          id: 'image-project',
          scenes: [
            Scene(id: 'first'),
            Scene(id: 'second'),
          ],
        );
        editor.load(project);
        final libraryCount = window.libraryCubit.state.graphics.length;
        final file = _ReadFile('pending.png');
        final Uint8List png = (await tester.runAsync(docsPng))!;
        await (() async {
          await _until(tester, () => !editor.state.busy);
          final pending = window.importImage() as Future<void>;
          await _until(tester, () => picker.pending.isNotEmpty);
          if (phase == 'read') {
            picker.pending.single.complete(file);
            await _until(tester, () => file.readStarted.isCompleted);
          }
          switch (action) {
            case 'project':
              editor.load(DoodleProject(id: 'other'));
            case 'scene':
              editor.selectScene(1);
            case 'roundtrip':
              editor.selectScene(1);
              editor.selectScene(0);
            case 'same-id-load':
              editor.load(project.copyWith(title: 'Same IDs reloaded'));
            case 'edit':
              editor.change(project.copyWith(title: 'Unrelated edit'));
            case 'board':
              editor.change(
                project.copyWith(settings: const ProjectSettings(aspect: 1)),
              );
            case 'close':
              await tester.pumpWidget(const SizedBox());
            default:
              break;
          }
          if (phase == 'picker') {
            picker.pending.single.complete(action == 'cancel' ? null : file);
          }
          if (action != 'cancel') {
            await _until(tester, () => file.readStarted.isCompleted);
            if (action == 'read-error') {
              file.bytes.completeError(StateError('fixture read failure'));
            } else {
              file.bytes.complete(
                action == 'invalid' ? Uint8List.fromList([1, 2, 3]) : png,
              );
            }
          }
          if (action == 'read-error' || action == 'invalid') {
            await _finish(
              tester,
              expectLater(
                pending,
                throwsA(
                  action == 'read-error' ? isA<StateError>() : isA<Exception>(),
                ),
              ),
            );
          } else {
            await _finish(tester, pending);
          }
        })();
        final accepted = [
          'roundtrip',
          'same-id-load',
          'edit',
          'board',
        ].contains(action);
        expect(editor.state.scene.graphics.length, accepted ? 1 : 0);
        if (accepted) {
          final added = editor.state.scene.graphics.single;
          expect(added.x, (editor.state.project.settings.size.width - 200) / 2);
          expect(
            added.y,
            (editor.state.project.settings.size.height - 100) / 2,
          );
          expect(editor.canUndo, isTrue);
          if (action == 'edit') {
            expect(editor.state.project.title, 'Unrelated edit');
          }
          if (action == 'same-id-load') {
            expect(editor.state.project.title, 'Same IDs reloaded');
          }
        }
        expect(window.libraryCubit.state.graphics.length, libraryCount);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('image guarded failure permits a real JPEG retry and cancel', (
    tester,
  ) async {
    final picker = _Picker();
    final dynamic window = await open(tester, picker, 'en');
    final EditorCubit editor = window.editor;
    final original = editor.state.project;
    await (() async {
      final broken = _ReadFile('broken.png');
      final failed = window.guarded(
        () => window.importImage() as Future<void>,
      ) as Future<void>;
      await _until(tester, () => picker.pending.length == 1);
      picker.pending[0].complete(broken);
      await _until(tester, () => broken.readStarted.isCompleted);
      broken.bytes.complete(Uint8List.fromList([1, 2, 3]));
      await _finish(tester, failed);
    })();
    await tester.pump();
    expect(editor.state.project, same(original));
    expect(find.text('Expected a valid PNG or JPEG image'), findsOneWidget);
    final jpeg = (await tester.runAsync(
      () => File('test/fixtures/images/blue.jpg').readAsBytes(),
    ))!;
    await (() async {
      final good = _ReadFile('blue.jpg');
      final retry = window.importImage() as Future<void>;
      await _until(tester, () => picker.pending.length == 2);
      picker.pending[1].complete(good);
      await _until(tester, () => good.readStarted.isCompleted);
      good.bytes.complete(jpeg);
      await _finish(tester, retry);
      final after = editor.state.project;
      final cancelled = window.importImage() as Future<void>;
      await _until(tester, () => picker.pending.length == 3);
      picker.pending[2].complete(null);
      await _finish(tester, cancelled);
      expect(editor.state.project, same(after));
    })();
    final added = editor.state.scene.graphics.last;
    expect(added.name, 'blue.jpg');
    expect(rasterBytes(rasterArtwork(added)!), jpeg);
    expect(added.width, greaterThan(0));
    expect(added.height, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'concurrent image imports apply independently in completion order',
    (tester) async {
      final picker = _Picker();
      final dynamic window = await open(tester, picker, 'en');
      final EditorCubit editor = window.editor;
      final project = DoodleProject(
        id: 'concurrent',
        scenes: [Scene(id: 'first')],
      );
      editor.load(project);
      final Uint8List png = (await tester.runAsync(docsPng))!;
      await (() async {
        await _until(tester, () => !editor.state.busy);
        final first = window.importImage() as Future<void>;
        await _until(tester, () => picker.pending.length == 1);
        final firstFile = _ReadFile('first.png');
        picker.pending[0].complete(firstFile);
        await _until(tester, () => firstFile.readStarted.isCompleted);
        final second = window.importImage() as Future<void>;
        await _until(tester, () => picker.pending.length == 2);
        final secondFile = _ReadFile('second.png');
        picker.pending[1].complete(secondFile);
        await _until(tester, () => secondFile.readStarted.isCompleted);
        secondFile.bytes.complete(png);
        await _finish(tester, second);
        firstFile.bytes.complete(png);
        await _finish(tester, first);
      })();
      expect(editor.state.scene.graphics.map((g) => g.name), [
        'second.png',
        'first.png',
      ]);
      expect(
        editor.state.scene.graphics.map((g) => g.id).toSet(),
        hasLength(2),
      );
      editor.undo();
      expect(editor.state.scene.graphics.map((g) => g.name), ['second.png']);
      editor.undo();
      expect(editor.state.project, same(project));
      editor.redo();
      editor.redo();
      expect(editor.state.scene.graphics.map((g) => g.name), [
        'second.png',
        'first.png',
      ]);
      expect(tester.takeException(), isNull);
    },
  );
}
