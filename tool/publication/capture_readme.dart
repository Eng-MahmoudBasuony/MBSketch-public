// Capture the production editor using an isolated, in-memory preference store.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

// Resolve fresh mounted state synchronously at each polling boundary.
State? _editorWindow(GlobalKey key) {
  State? found;
  void visit(Element element) {
    if (element is StatefulElement && element.widget is EditorWindow) {
      found = element.state;
    }
    element.visitChildren(visit);
  }

  final context = key.currentContext;
  if (context is Element && context.mounted) visit(context);
  return found;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.withData({
        'mbsketch.language': const String.fromEnvironment(
          'CAPTURE_LOCALE',
          defaultValue: 'en',
        ),
      });
  const projectPath = String.fromEnvironment('CAPTURE_PROJECT');
  final key = GlobalKey();
  runApp(
    RepaintBoundary(
      key: key,
      child: MBSketchApp(
        showDemo: true,
        demoProjectBuilder: projectPath.isEmpty
            ? null
            : () async =>
                  DoodleProject.decode(await File(projectPath).readAsString()),
        initialAppearance: const AppearanceState(mode: ThemeMode.dark),
        initialStartupSoundEnabled: false,
      ),
    ),
  );
  dynamic window;
  var ready = false;
  for (var attempt = 0; attempt < 600; attempt++) {
    window = _editorWindow(key);
    if (window != null &&
        window.mounted == true &&
        window.ready == true &&
        window.editor.state.busy == false) {
      ready = true;
      break;
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  if (!ready) {
    stderr.writeln('Editor did not become ready; no screenshot captured.');
    exit(1);
  }
  const hold = int.fromEnvironment('CAPTURE_HOLD_MS');
  if (hold > 0) {
    await Future<void>.delayed(Duration(milliseconds: hold));
  }
  // Exercise normal UI intent in this owned, in-memory QA session. Capture the
  // editor and its new built-ins, rather than a dialog or an active preview.
  final BuildContext windowContext = window.context as BuildContext;
  if (!windowContext.mounted) exit(1);
  Navigator.of(windowContext).popUntil((route) => route.isFirst);
  window.stop();
  void chooseGraphics(Element element) {
    final widget = element.widget;
    if (widget is IconButton &&
        widget.icon is Icon &&
        (widget.icon as Icon).icon == Icons.photo_library_outlined) {
      widget.onPressed?.call();
      return;
    }
    element.visitChildren(chooseGraphics);
  }

  if (projectPath.isEmpty) chooseGraphics(key.currentContext! as Element);
  await Future<void>.delayed(const Duration(milliseconds: 600));
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame;
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1.5);
  try {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final output = Directory(
      '${Directory.systemTemp.path}/mbsketch-publication',
    );
    await output.create(recursive: true);
    const locale = String.fromEnvironment('CAPTURE_LOCALE', defaultValue: 'en');
    final name = projectPath.isEmpty
        ? 'editor-$locale.png'
        : 'editor-sample.png';
    final screenshot = File('${output.path}/$name');
    await screenshot.writeAsBytes(bytes!.buffer.asUint8List());
    stdout.writeln('README screenshot: ${screenshot.path}');
  } finally {
    image.dispose();
  }
  exit(0);
}
