// dart format width=120
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:mbsketch/features/appearance/presentation/language/language_cubit.dart';
import 'package:mbsketch/features/design_system/presentation/panels/resizable_split_view.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/project_settings_dialog.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/workspace_split.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

class _Files extends FilePickerDarwin {
  _Files(this.input, this.saved);
  File input;
  final File saved;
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
  }) async => DarwinPlatformFile(name: input.uri.pathSegments.last, uri: input.uri);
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
    expect(mimeType, 'application/json');
    expect(await saved.exists(), isFalse);
    await saved.writeAsBytes(bytes, flush: true);
    return saved.uri;
  }
}

class _DigestSink implements Sink<Digest> {
  late Digest value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

String _documentHash(DoodleProject project) {
  final sink = _DigestSink();
  final encoder = JsonUtf8Encoder().startChunkedConversion(sha256.startChunkedConversion(sink));
  encoder.add(project.toJson());
  encoder.close();
  return sink.value.toString();
}

DoodleProject _fixture() => DoodleProject(
  title: 'العربية / English',
  scenes: [
    Scene(
      holdDuration: 1.2,
      graphics: [
        Graphic(id: 'arabic', text: 'شرح البرمجة', duration: 1.3, delay: .2),
        Graphic(id: 'english', text: 'Code example', x: 250, y: 150, duration: .8),
        Graphic(
          id: 'artwork',
          x: 400,
          y: 200,
          svg: '<svg width="40" height="30"><rect width="40" height="30" fill="white" stroke="black"/></svg>',
        ),
      ],
    ),
  ],
);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  testWidgets(
    'public architecture native startup, layout, locale and save roundtrip',
    (tester) async {
      const definedOutput = String.fromEnvironment('FEATURE_STRUCTURE_NATIVE_OUTPUT');
      const definedInput = String.fromEnvironment('FEATURE_STRUCTURE_NATIVE_INPUT');
      final outputPath = definedOutput.isNotEmpty
          ? definedOutput
          : Platform.environment['FEATURE_STRUCTURE_NATIVE_OUTPUT'] ?? '';
      final inputPath = definedInput.isNotEmpty
          ? definedInput
          : Platform.environment['FEATURE_STRUCTURE_NATIVE_INPUT'] ?? '';
      expect(outputPath, isNotEmpty, reason: 'Provide a fresh evidence directory.');
      expect(outputPath.startsWith('/'), isTrue, reason: 'Use an absolute app-accessible output path.');
      final out = Directory(outputPath);
      expect(await out.exists(), isFalse, reason: 'Never overwrite prior evidence.');
      await out.create(recursive: true);
      final input = File(inputPath.isEmpty ? '${out.path}/source.mbsketch' : inputPath);
      if (inputPath.isEmpty) {
        await input.writeAsString(_fixture().encode(), flush: true);
      }
      Future<String> fileHash(File file) async => (await file.openRead().transform(sha256).single).toString();
      final inputBefore = await fileHash(input);
      final saved = File('${out.path}/saved.mbsketch'), files = _Files(input, File('${out.path}/saved.mbsketch'));
      final oldPaths = PathProviderPlatform.instance,
          oldFiles = FilePickerPlatform.instance,
          oldPrefs = SharedPreferencesAsyncPlatform.instance;
      PathProviderPlatform.instance = _Paths(out.path);
      FilePickerPlatform.instance = files;
      SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.withData({'mbsketch.language': 'en'});
      const bookmarks = MethodChannel('miguelruivo.flutter.plugins.filepicker');
      binding.defaultBinaryMessenger.setMockMethodCallHandler(bookmarks, (call) async {
        final path = (call.arguments as Map?)?['path'];
        if (call.method == 'rememberProject' && [input.path, saved.path].contains(path)) {
          return null;
        }
        if (call.method == 'readProject' && [input.path, saved.path].contains(path)) {
          return File(path as String).readAsString();
        }
        throw StateError('Unexpected bookmark/file mutation: ${call.method}');
      });
      final shot = GlobalKey(), phases = <String>[];
      final report = <String, Object?>{
        'classification': 'Actual macOS app and owners; isolated preferences/paths and controlled chooser/bookmarks/simulated input. No physical IME, performance, export or model claims.',
        'inputPath': input.path,
        'inputSHA256Before': inputBefore,
        'syntheticInput': inputPath.isEmpty,
        'result': 'incomplete',
      };
      Future<void> phase(String value) async {
        phases.add(value);
        report['phases'] = phases;
        await File('${out.path}/validation.json').writeAsString(jsonEncode(report));
      }

      Future<void> until(bool Function() done) async {
        final watch = Stopwatch()..start();
        while (!done() && watch.elapsed < const Duration(seconds: 90)) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
          await tester.pump();
        }
        expect(done(), isTrue, reason: 'Timed out after ${phases.lastOrNull}');
      }

      Future<void> snapshot(String name, {Finder? routeAnchor}) async {
        await tester.pump();
        final anchor = routeAnchor ?? find.byType(EditorWindow);
        Iterable<ImplicitlyAnimatedWidgetState<AnimatedTheme>> themes() =>
            tester.stateList<ImplicitlyAnimatedWidgetState<AnimatedTheme>>(find.byType(AnimatedTheme));
        await until(() {
          final themeSettled = themes().every(
            (state) =>
                state.animation.status == AnimationStatus.completed ||
                state.animation.status == AnimationStatus.dismissed,
          );
          final route = ModalRoute.of(tester.element(anchor));
          return themeSettled && (route?.animation == null || route!.animation!.isCompleted);
        });
        await tester.pump();
        final snapshots = report.putIfAbsent('snapshots', () => <String, Object?>{})! as Map<String, Object?>;
        snapshots[name] = {
          'themeAnimationStatuses': themes().map((state) => state.animation.status.name).toList(),
          'routeAnimationStatus': ModalRoute.of(tester.element(anchor))?.animation?.status.name,
          'pixelRatio': 1,
        };
        final image = await (shot.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1);
        try {
          final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
          await File('${out.path}/$name.png')
              .writeAsBytes(png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes));
        } finally {
          image.dispose();
        }
      }

      try {
        await phase('startup');
        await tester.pumpWidget(
          RepaintBoundary(
            key: shot,
            child: const MBSketchApp(
              initialAppearance: AppearanceState(mode: ThemeMode.light),
              initialStartupSoundEnabled: false,
            ),
          ),
        );
        final dynamic window = tester.state(find.byType(EditorWindow));
        await until(() => window.ready as bool);
        await snapshot('startup-home');
        await tester.tap(find.text('Open Project').first);
        await until(() => window.launched == true && window.editor.state.busy == false);
        final EditorCubit editor = window.editor;
        expect(editor.state.error, isNull);
        final original = editor.state.project, originalHash = _documentHash(editor.state.project);
        final context = tester.element(find.byType(EditorWindow));
        expect(Theme.of(context).brightness, Brightness.light);
        expect(Directionality.of(context), TextDirection.ltr);
        await snapshot('english-light');
        await phase('split-pointer-keyboard');
        final divider = find.byKey(const ValueKey('timeline-divider'));
        final dynamic splitState = tester.state(find.byType(WorkspaceSplit));
        final WorkspaceHeightCubit heights = splitState.heights;
        final split = tester.widget<ResizableSplitView>(find.byType(ResizableSplitView));
        final before = heights.state.clamp(split.minBottomExtent, split.maxBottomExtent);
        await tester.tap(divider);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pump();
        expect(heights.state, (before + 24).clamp(split.minBottomExtent, split.maxBottomExtent));
        final keyboardHeight = heights.state;
        await tester.drag(divider, Offset(0, keyboardHeight < split.maxBottomExtent - 40 ? -30 : 30));
        await tester.pump();
        expect(heights.state, isNot(keyboardHeight));
        expect(heights.state, inInclusiveRange(split.minBottomExtent, split.maxBottomExtent));
        report['splitHeights'] = [before, keyboardHeight, heights.state];
        await context.read<LanguageCubit>().setLanguage('ar');
        await context.read<AppearanceCubit>().setMode(ThemeMode.dark);
        await until(
          () =>
              find.text('إعدادات المشروع').evaluate().isNotEmpty &&
              Theme.of(context).brightness == Brightness.dark &&
              Directionality.of(context) == TextDirection.rtl,
        );
        expect(Theme.of(context).brightness, Brightness.dark);
        expect(Directionality.of(context), TextDirection.rtl);
        expect(_documentHash(editor.state.project), originalHash);
        await snapshot('arabic-dark');
        await phase('arabic-background-popup');
        await tester.tap(find.text('إعدادات المشروع').first);
        await until(() => find.text('عرض الكل').evaluate().isNotEmpty);
        await tester.ensureVisible(find.text('عرض الكل'));
        await tester.tap(find.text('عرض الكل'));
        await until(() => find.text('تم').hitTestable().evaluate().isNotEmpty);
        expect(find.text('Done'), findsNothing);
        await snapshot('arabic-background-done', routeAnchor: find.text('تم'));
        await tester.tap(find.text('تم'));
        await until(() => find.text('تم').evaluate().isEmpty && find.text('إلغاء').hitTestable().evaluate().isNotEmpty);
        await tester.tap(find.text('إلغاء'));
        await until(() => find.byType(ProjectSettingsDialog).evaluate().isEmpty);
        expect(_documentHash(editor.state.project), originalHash);
        await phase('document-edit-undo-redo');
        final edited = original.copyWith(title: '${original.title} — native review');
        editor.change(edited);
        await until(() => !editor.state.busy);
        final editedHash = _documentHash(edited);
        expect(_documentHash(editor.state.project), editedHash);
        editor.undo();
        await until(() => !editor.state.busy);
        expect(_documentHash(editor.state.project), originalHash);
        editor.redo();
        await until(() => !editor.state.busy);
        expect(_documentHash(editor.state.project), editedHash);
        await phase('save-copy-reopen');
        expect(await tester.runAsync(() async => await window.save(asCopy: true) as bool), isTrue);
        expect(await fileHash(saved), editedHash);
        files.input = saved;
        await tester.runAsync(() => window.openProject() as Future<void>);
        await until(() => !editor.state.busy);
        expect(_documentHash(editor.state.project), editedHash);
        expect(
          _documentHash(editor.state.project.copyWith(title: original.title)),
          originalHash,
          reason: 'Every ID, asset, timing and unrelated field must survive exactly.',
        );
        report['inputSHA256After'] = await fileHash(input);
        expect(report['inputSHA256After'], inputBefore);
        report['originalDocumentSHA256'] = originalHash;
        report['editedAndReopenedSHA256'] = editedHash;
        expect(tester.takeException(), isNull);
        await snapshot('saved-reopened');
        report['result'] = 'passed';
        await phase('complete');
      } catch (error) {
        report['result'] = 'failed';
        report['error'] = '$error';
        rethrow;
      } finally {
        try {
          await tester.pumpWidget(const SizedBox());
        } finally {
          binding.defaultBinaryMessenger.setMockMethodCallHandler(bookmarks, null);
          PathProviderPlatform.instance = oldPaths;
          FilePickerPlatform.instance = oldFiles;
          SharedPreferencesAsyncPlatform.instance = oldPrefs;
          report['inputSHA256After'] = await fileHash(input);
          await File('${out.path}/validation.json').writeAsString(jsonEncode(report));
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 6)),
    skip: !const bool.fromEnvironment('FEATURE_STRUCTURE_NATIVE_REVIEW') || !Platform.isMacOS,
  );
}
