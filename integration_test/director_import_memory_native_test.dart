import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:crypto/crypto.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

typedef _Trace = void Function(String operation, String key, [int? length]);

final class _TracedPreferences extends SharedPreferencesAsyncPlatform {
  _TracedPreferences(this.inner, this.trace);
  final SharedPreferencesAsyncPlatform inner;
  final _Trace trace;
  bool selected(String key) =>
      key == 'opendoodler.recent' || key == 'opendoodler.recovery';
  @override
  Future<String?> getString(
    String key,
    SharedPreferencesOptions options,
  ) async {
    if (selected(key)) trace('getString-start', key);
    final value = await inner.getString(key, options);
    if (selected(key)) trace('getString-end', key, value?.length);
    return value;
  }

  @override
  Future<void> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) async {
    if (selected(key)) trace('setString-start', key, value.length);
    await inner.setString(key, value, options);
    if (selected(key)) trace('setString-end', key, value.length);
  }

  @override
  Future<bool?> getBool(String key, SharedPreferencesOptions options) =>
      inner.getBool(key, options);
  @override
  Future<int?> getInt(String key, SharedPreferencesOptions options) =>
      inner.getInt(key, options);
  @override
  Future<double?> getDouble(String key, SharedPreferencesOptions options) =>
      inner.getDouble(key, options);
  @override
  Future<List<String>?> getStringList(
    String key,
    SharedPreferencesOptions options,
  ) => inner.getStringList(key, options);
  @override
  Future<void> setBool(
    String key,
    bool value,
    SharedPreferencesOptions options,
  ) => inner.setBool(key, value, options);
  @override
  Future<void> setInt(
    String key,
    int value,
    SharedPreferencesOptions options,
  ) => inner.setInt(key, value, options);
  @override
  Future<void> setDouble(
    String key,
    double value,
    SharedPreferencesOptions options,
  ) => inner.setDouble(key, value, options);
  @override
  Future<void> setStringList(
    String key,
    List<String> value,
    SharedPreferencesOptions options,
  ) => inner.setStringList(key, value, options);
  @override
  Future<Set<String>> getKeys(
    GetPreferencesParameters parameters,
    SharedPreferencesOptions options,
  ) => inner.getKeys(parameters, options);
  @override
  Future<Map<String, Object>> getPreferences(
    GetPreferencesParameters parameters,
    SharedPreferencesOptions options,
  ) => inner.getPreferences(parameters, options);
  @override
  Future<void> clear(
    ClearPreferencesParameters parameters,
    SharedPreferencesOptions options,
  ) => inner.clear(parameters, options);
}

final class _TracedFile extends DarwinPlatformFile {
  _TracedFile(File file, this.trace)
    : super(name: 'Scene4 QA.mbsketch', uri: file.uri);
  final _Trace trace;
  @override
  Future<Uint8List> readAsBytes() async {
    trace('readAsBytes-start', 'approved-project');
    final value = await super.readAsBytes();
    trace('readAsBytes-end', 'approved-project', value.length);
    return value;
  }
}

class _Paths extends PathProviderPlatform {
  _Paths(this.root);
  final String root;
  @override
  Future<String?> getTemporaryPath() async => root;
  @override
  Future<String?> getApplicationSupportPath() async => root;
}

class _Picker extends FilePickerDarwin {
  _Picker(this.file, this.trace);
  final File file;
  final _Trace trace;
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
  }) async => _TracedFile(file, trace);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  const enabled = bool.fromEnvironment('DIRECTOR_IMPORT_MEMORY_REVIEW');
  testWidgets(
    'matched full-preferences native startup and repeated Scene4 import',
    (tester) async {
      final root = Directory(
        Platform.environment['DIRECTOR_IMPORT_MEMORY_ROOT']!,
      );
      final output = Directory(
        '${root.path}/${Platform.environment['DIRECTOR_IMPORT_MEMORY_RUN']!}',
      );
      expect(await output.exists(), false);
      await output.create();
      final input = File('${root.path}/project.mbsketch');
      final oldPrefs = SharedPreferencesAsyncPlatform.instance;
      final oldPaths = PathProviderPlatform.instance;
      final oldPicker = FilePickerPlatform.instance;
      final events = <Map<String, Object?>>[];
      void trace(String operation, String key, [int? length]) {
        events.add({
          'operation': operation,
          'key': key,
          'length': length,
          'rssBytes': ProcessInfo.currentRss,
          'atUTC': DateTime.now().toUtc().toIso8601String(),
        });
      }

      // Metadata stays in memory before dispatch. A periodic owned writer saves
      // it independently; native requests are never delayed by awaited trace I/O.
      final traceFile = File('${output.path}/transport-trace.json');
      void flushTrace() =>
          traceFile.writeAsStringSync(jsonEncode(events), flush: true);
      final traceTimer = Timer.periodic(
        const Duration(milliseconds: 250),
        (_) => flushTrace(),
      );
      SharedPreferencesAsyncPlatform.instance = _TracedPreferences(
        oldPrefs!,
        trace,
      );
      PathProviderPlatform.instance = _Paths(output.path);
      FilePickerPlatform.instance = _Picker(input, trace);
      const channel = MethodChannel('miguelruivo.flutter.plugins.filepicker');
      // Native bookmark access is also controlled; this test does not validate OS permissions.
      // Control only this unrelated permission/bookmark channel. DarwinPlatformFile
      // still reads actual file bytes; real native Foundation preferences transport,
      // UI import/recents/cache/renderer paths run. No physical chooser claim.
      binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'rememberProject') return null;
        if (call.method == 'readProject') {
          final path = (call.arguments as Map)['path'] as String;
          if (path != input.path) throw StateError('Unapproved native read');
          return input.readAsString();
        }
        throw StateError('Unapproved native file mutation: ${call.method}');
      });
      final report = <String, Object?>{
        'pid': pid,
        'modelCalls': 0,
        'imageCalls': 0,
        'nativePreferences': true,
        'preseededOutsideMeasuredProcess': true,
        'fullRecentAndRecovery': true,
        'controlled': [
          'isolated QA application standard defaults',
          'OS chooser destination and application Open Project handler invocation',
          'bookmark channel',
          'unrelated app-support files',
        ],
        'result': 'incomplete',
      };
      final phases = <Map<String, Object?>>[];
      final timings = <FrameTiming>[];
      void collect(List<FrameTiming> frames) => timings.addAll(frames);
      binding.addTimingsCallback(collect);
      Future<void> phase(String stage, {int? milliseconds}) async {
        phases.add({
          'stage': stage,
          'rssBytes': ProcessInfo.currentRss,
          'atUTC': DateTime.now().toUtc().toIso8601String(),
          'milliseconds': milliseconds,
        });
        report['stage'] = stage;
        report['phases'] = phases;
        await File('${output.path}/result.json')
            .writeAsString(jsonEncode(report), flush: true);
      }

      Future<void> until(bool Function() done) async {
        final clock = Stopwatch()..start();
        while (!done() && clock.elapsed < const Duration(minutes: 3)) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)),
          );
          await tester.pump();
        }
        expect(done(), true, reason: '${report['stage']} timeout');
      }

      try {
        report['bundleId'] =
            Platform.environment['DIRECTOR_IMPORT_MEMORY_BUNDLE'];
        await phase('before-startup');
        final startup = Stopwatch()..start();
        await tester.pumpWidget(
          const MBSketchApp(initialStartupSoundEnabled: false),
        );
        final dynamic window = tester.state(find.byType(EditorWindow));
        await until(() => window.ready as bool);
        await phase('startup-ready', milliseconds: startup.elapsedMilliseconds);
        for (var attempt = 0; attempt < 2; attempt++) {
          final opened = Stopwatch()..start();
          await phase('before-open-$attempt');
          // Execute the same real Open Project handler for both measurements;
          // this does not measure locating/tapping an OS or application button.
          var completed = false;
          unawaited(
            (window.openProject() as Future<void>).whenComplete(
              () => completed = true,
            ),
          );
          await until(() => completed);
          await until(
            () => window.launched == true && window.editor.state.busy == false,
          );
          final EditorCubit editor = window.editor;
          expect(editor.state.error, isNull);
          report['projectId'] = editor.state.project.id;
          report['scenes'] = editor.state.project.scenes
              .map(
                (s) => {
                  'name': s.name,
                  'graphics': s.graphics.length,
                  'voices': s.audioClips.length,
                  'voiceover': s.voiceover != null,
                },
              )
              .toList();
          await phase(
            'opened-$attempt',
            milliseconds: opened.elapsedMilliseconds,
          );
        }
        for (var i = 0; i < 30; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(seconds: 1)),
          );
          await tester.pump();
          await phase('idle-$i');
        }
        final durations =
            timings.map((f) => f.totalSpan.inMicroseconds).toList()..sort();
        report['frameTotalSpanUs'] = {
          'count': durations.length,
          if (durations.isNotEmpty) ...{
            'p50': durations[(durations.length * .5).floor()],
            'p95': durations[(durations.length * .95).floor()],
            'max': durations.last,
          },
        };
        report['inputSHA256After'] =
            (await input.openRead().transform(sha256).single).toString();
        expect(
          report['inputSHA256After'],
          '66b278e13da6476124a3cbb04b9b16e6e5658ca9bf2be7c7a76b415db85e1644',
        );
        report['result'] = 'passed';
        await phase('complete');
      } finally {
        traceTimer.cancel();
        flushTrace();
        binding.removeTimingsCallback(collect);
        await tester.pumpWidget(const SizedBox.shrink());
        binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
        SharedPreferencesAsyncPlatform.instance = oldPrefs;
        PathProviderPlatform.instance = oldPaths;
        FilePickerPlatform.instance = oldPicker;
        await File('${output.path}/result.json')
            .writeAsString(jsonEncode(report), flush: true);
      }
    },
    skip: !enabled,
  );
}
