import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mbsketch/features/export_session/presentation/export/export_dialog.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/features/reference_studio/data/native/reference_writing_native.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

/// OS file destinations, unrelated preferences and simulated keyboard input are
/// controlled. The real
/// app, importer, editor, text dialog, history, save owner and export UI execute.
class _ApprovedFiles extends FilePickerDarwin {
  _ApprovedFiles(this.input, this.output);
  File input;
  bool videoSaved = false;
  Future<void> Function(String)? phase;
  final Directory output;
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
  }) async =>
      DarwinPlatformFile(name: 'Saved production.mbsketch', uri: input.uri);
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
    await phase?.call('picker-bytes-ready-$mimeType');
    final file = File(
      '${output.path}/${mimeType == 'video/mp4' ? 'ui-video.mp4' : 'ui-edited.mbsketch'}',
    );
    if (await file.exists()) throw StateError('Preserve previous UI evidence');
    await file.writeAsBytes(bytes, flush: true);
    await phase?.call('picker-file-written-$mimeType');
    if (mimeType == 'video/mp4') videoSaved = true;
    return file.uri;
  }
}

class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  testWidgets(
    'real editor opens, edits, saves, reopens and exports a saved production without AI',
    (tester) async {
      final root = Directory(
        Platform.environment['DIRECTOR_EDITOR_REVIEW_ROOT']!,
      );
      final input = File('${root.path}/project.mbsketch'),
          out = Directory('${root.path}/ui-review');
      expect(await out.exists(), false);
      await out.create();
      final expected = Platform.environment['DIRECTOR_EDITOR_SOURCE_SHA256']!;
      Future<String> fileHash(File file) async =>
          (await file.openRead().transform(sha256).single).toString();
      expect(await fileHash(input), expected);
      final oldPaths = PathProviderPlatform.instance,
          oldPicker = FilePickerPlatform.instance,
          oldPrefs = SharedPreferencesAsyncPlatform.instance;
      final files = _ApprovedFiles(input, out);
      PathProviderPlatform.instance = _Paths(out.path);
      FilePickerPlatform.instance = files;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({'mbsketch.language': 'en'});
      const bookmarkChannel = MethodChannel(
        'miguelruivo.flutter.plugins.filepicker',
      );
      binding.defaultBinaryMessenger.setMockMethodCallHandler(bookmarkChannel, (
        call,
      ) async {
        if (call.method == 'rememberProject') return null;
        if (call.method == 'readProject') {
          final path = (call.arguments as Map)['path'] as String;
          if (path != input.path && path != '${out.path}/ui-edited.mbsketch') {
            throw StateError('Unapproved bookmark read');
          }
          return File(path).readAsString();
        }
        throw StateError('Unapproved native bookmark mutation: ${call.method}');
      });
      final shot = GlobalKey();
      // Profile rejects debug-only TextInputClient -1. Register the simulated
      // keyboard before focusing so input uses the actual connected client ID.
      final keyboardWasRegistered = tester.testTextInput.isRegistered;
      if (!keyboardWasRegistered) tester.testTextInput.register();
      final priorHitTestFailure = WidgetController.hitTestWarningShouldBeFatal;
      WidgetController.hitTestWarningShouldBeFatal = true;
      final report = <String, Object?>{
        'classification': 'Actual editor workflow from saved Scene4 production; OS chooser/preferences/bookmarks and shortcut invocation controlled; no fresh AI or physical input claim',
        'modelCalls': 0,
        'imageCalls': 0,
        'sourceSHA256': expected,
        'pid': pid,
        'result': 'incomplete',
      };
      if (const bool.fromEnvironment('REFERENCE_WRITING_NATIVE_REVIEW')) {
        final writing = await NativeReferenceWritingRecognizer().recognize(
          await File('${root.path}/writing-fixture.png').readAsBytes(),
        );
        expect(writing, hasLength(1));
        expect(writing.single.direction, ui.TextDirection.rtl);
        expect(writing.single.spans, hasLength(2));
        report['realLocalWritingRecognition'] = true;
      }
      // Bounded diagnostic samples; these do not alter document or rendering.
      final buildMicros = <int>[], rasterMicros = <int>[];
      const maximumFrameSamples = 10000;
      void frameTimings(List<ui.FrameTiming> timings) {
        for (final frame in timings) {
          if (buildMicros.length >= maximumFrameSamples) break;
          buildMicros.add(frame.buildDuration.inMicroseconds);
          rasterMicros.add(frame.rasterDuration.inMicroseconds);
        }
      }

      Map<String, Object?> frameSummary() {
        Map<String, Object?> summary(List<int> values) {
          final sorted = [...values]..sort();
          return {
            'samples': sorted.length,
            if (sorted.isNotEmpty) ...{
              'p50us': sorted[((sorted.length - 1) * .5).floor()],
              'p95us': sorted[((sorted.length - 1) * .95).floor()],
              'p99us': sorted[((sorted.length - 1) * .99).floor()],
              'maxus': sorted.last,
              'over16667us': sorted.where((v) => v > 16667).length,
              'over33333us': sorted.where((v) => v > 33333).length,
            },
          };
        }

        return {
          'scope': 'Observed native UI build/raster durations; thresholds are reference intervals, not measured display refresh or physical input latency',
          'build': summary(buildMicros),
          'raster': summary(rasterMicros),
        };
      }

      binding.addTimingsCallback(frameTimings);
      final phases = <Map<String, Object?>>[];
      Future<void> checkpoint(String phase) async {
        report['stage'] = phase;
        report['nativeFrames'] = frameSummary();
        if (phase == 'saved-before-reopen') {
          report['matchedPrefixFrames'] = frameSummary();
        }
        phases.add({
          'stage': phase,
          'rssBytes': ProcessInfo.currentRss,
          'timestampUTC': DateTime.now().toUtc().toIso8601String(),
        });
        await File('${out.path}/phases.json').writeAsString(jsonEncode(phases));
        await File('${out.path}/validation.json')
            .writeAsString(jsonEncode(report));
      }

      files.phase = checkpoint;

      Future<void> until(
        bool Function() done, {
        Duration timeout = const Duration(seconds: 90),
      }) async {
        final watch = Stopwatch()..start();
        while (!done() && watch.elapsed < timeout) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)),
          );
          await tester.pump();
        }
        expect(
          done(),
          true,
          reason: 'Native editor workflow timed out at ${report['stage']}',
        );
      }

      Future<void> snapshot(String name) async {
        await tester.pump();
        final boundary =
            shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: .5);
        try {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('${out.path}/$name.png')
              .writeAsBytes(data!.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      }

      String documentHash(DoodleProject project) {
        final digest = _DigestSink();
        final hashing = sha256.startChunkedConversion(digest);
        final encoding = JsonUtf8Encoder().startChunkedConversion(hashing);
        encoding.add(project.toJson());
        encoding.close();
        return digest.value!.toString();
      }

      try {
        await checkpoint('before-startup');
        await tester.pumpWidget(
          RepaintBoundary(
            key: shot,
            child: const MBSketchApp(initialStartupSoundEnabled: false),
          ),
        );
        final dynamic window = tester.state(find.byType(EditorWindow));
        await until(() => window.ready as bool);
        // The startup Cubit can transition before its corresponding UI frame.
        // Wait for the actual control rather than racing that scheduled build.
        await until(
          () => find.text('Open Project').evaluate().isNotEmpty,
          timeout: const Duration(seconds: 15),
        );
        await checkpoint('startup-ready');
        await tester.tap(find.text('Open Project').first);
        await until(
          () => window.launched == true && window.editor.state.busy == false,
        );
        final EditorCubit editor = window.editor;
        expect(editor.state.error, isNull);
        expect(documentHash(editor.state.project), expected);
        report['realOpenProject'] = true;
        await checkpoint('source-opened');
        await snapshot('opened');
        final index = editor.state.project.scenes.indexWhere(
          (s) => s.graphics.any((g) => g.visible && !g.locked),
        );
        expect(index, greaterThanOrEqualTo(0));
        editor.selectScene(index);
        await tester.pump();
        final unit = editor.state.scene.graphics.firstWhere(
          (g) => g.visible && !g.locked,
        );
        editor.selectGraphics({unit.id});
        await tester.pump();
        final handlers = tester.widgetList<CallbackShortcuts>(
          find.byType(CallbackShortcuts),
        );
        final shortcuts = handlers.singleWhere(
          (s) => s.bindings.containsKey(
            const SingleActivator(LogicalKeyboardKey.arrowRight),
          ),
        );
        // Exercise the actual editor shortcut callback. OS keyboard focus is
        // controlled; this is not a physical keyboard/IME acceptance claim.
        final shortcutWatch = Stopwatch()..start();
        shortcuts.bindings[const SingleActivator(
          LogicalKeyboardKey.arrowRight,
        )]!();
        await until(() => !editor.state.busy);
        report['controlledShortcutCompletionUs'] =
            shortcutWatch.elapsedMicroseconds;
        final editedHash = documentHash(editor.state.project);
        expect(editedHash, isNot(expected));
        final undoWatch = Stopwatch()..start();
        await tester.tap(find.byTooltip('Undo').first);
        await until(() => !editor.state.busy);
        report['controlledUndoCompletionUs'] = undoWatch.elapsedMicroseconds;
        expect(documentHash(editor.state.project), expected);
        final redoWatch = Stopwatch()..start();
        await tester.tap(find.byTooltip('Redo').first);
        await until(() => !editor.state.busy);
        report['controlledRedoCompletionUs'] = redoWatch.elapsedMicroseconds;
        expect(documentHash(editor.state.project), editedHash);
        report['realShortcutCallbackAndToolbarUndoRedo'] = true;
        await checkpoint('edited-undo-redo');
        await tester.tap(find.byTooltip('File').first);
        await tester.pump(const Duration(milliseconds: 300));
        await until(
          () =>
              find.text('Save a New Copy').hitTestable().evaluate().isNotEmpty,
        );
        await tester.tap(find.text('Save a New Copy').hitTestable().last);
        await until(
          () =>
              File('${out.path}/ui-edited.mbsketch').existsSync() &&
              window.projectSave.state.saving == false,
        );
        expect(
          await fileHash(File('${out.path}/ui-edited.mbsketch')),
          editedHash,
        );
        await until(
          () =>
              !window.recentProjects.state.busy &&
              (window.recentProjects.state.projects as List<DoodleProject>).any(
                (p) => p.scenes
                    .expand((s) => s.graphics)
                    .any((g) => g.id == unit.id),
              ),
        );
        await checkpoint('saved-before-reopen');
        files.input = File('${out.path}/ui-edited.mbsketch');
        await tester.runAsync(() => window.openProject() as Future<void>);
        await until(() => !editor.state.busy);
        expect(documentHash(editor.state.project), editedHash);
        report['realSaveCopyAndReopen'] = true;
        await checkpoint('saved-reopened');
        files.input = input;
        await tester.runAsync(() => window.openProject() as Future<void>);
        await until(() => !editor.state.busy);
        expect(documentHash(editor.state.project), expected);
        report['originalRestoredBeforeExport'] = true;
        await checkpoint('original-reopened');
        await tester.tap(find.byTooltip('Export').first);
        await until(() => find.text('Editing and files').evaluate().isNotEmpty);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Editing and files').hitTestable());
        await until(() => find.text('Start export').evaluate().isNotEmpty);
        await tester.pump(const Duration(milliseconds: 300));
        await until(
          () => find.text('Start export').hitTestable().evaluate().isNotEmpty,
        );
        expect(
          tester
              .element(find.text('Start export').hitTestable())
              .read<ExportChoiceCubit>()
              .state
              .format,
          'mp4',
        );
        await snapshot('export-dialog');
        await checkpoint('export-dialog');
        await tester.tap(find.text('Start export').hitTestable());
        await until(
          () =>
              files.videoSaved &&
              window.exporting == false &&
              find.text('Export saved').evaluate().isNotEmpty,
          timeout: const Duration(minutes: 12),
        );
        report['realExportUI'] = true;
        report['videoSHA256'] = await fileHash(
          File('${out.path}/ui-video.mp4'),
        );
        report['videoBytes'] = await File('${out.path}/ui-video.mp4').length();
        expect(await fileHash(input), expected);
        report['inputUnchanged'] = true;
        await checkpoint('exported');
        await snapshot('exported');
        final idleRSS = <int>[ProcessInfo.currentRss];
        for (var i = 1; i <= 6; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(seconds: 5)),
          );
          await tester.pump();
          idleRSS.add(ProcessInfo.currentRss);
          await checkpoint('post-export-idle-${i * 5}s');
        }
        // A bounded idle observation detects continued growth after the encoder
        // is done; allow 64 MiB for deferred UI/cache work without forced GC.
        report['postExportIdleRSSBytes'] = idleRSS;
        report['postExportIdleGrowthBytes'] = idleRSS.last - idleRSS.first;
        expect(
          idleRSS.last - idleRSS.first,
          lessThanOrEqualTo(64 * 1024 * 1024),
        );
        report['result'] = 'passed';
        await checkpoint('idle-verified');
      } catch (error) {
        report['error'] = '$error';
        report['result'] = 'failed';
        try {
          await snapshot('failed');
        } catch (_) {
          // Preserve the original failure even if the render tree is gone.
        }
        rethrow;
      } finally {
        binding.removeTimingsCallback(frameTimings);
        await tester.pumpWidget(const SizedBox());
        await File('${out.path}/validation.json')
            .writeAsString(jsonEncode(report));
        if (!keyboardWasRegistered) tester.testTextInput.unregister();
        WidgetController.hitTestWarningShouldBeFatal = priorHitTestFailure;
        binding.defaultBinaryMessenger.setMockMethodCallHandler(
          bookmarkChannel,
          null,
        );
        PathProviderPlatform.instance = oldPaths;
        FilePickerPlatform.instance = oldPicker;
        SharedPreferencesAsyncPlatform.instance = oldPrefs;
      }
    },
    timeout: const Timeout(Duration(minutes: 16)),
    skip: !const bool.fromEnvironment('DIRECTOR_SAVED_EDITOR_REVIEW'),
  );
}
