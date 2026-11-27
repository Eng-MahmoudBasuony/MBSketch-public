// Capture the production editor using an isolated, in-memory preference store.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:mbsketch/application/appearance_cubit.dart';
import 'package:mbsketch/presentation/editor_app.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
  final key = GlobalKey();
  runApp(
    RepaintBoundary(
      key: key,
      child: const OpenDoodlerApp(
        showDemo: true,
        initialAppearance: AppearanceState(mode: ThemeMode.dark),
        initialStartupSoundEnabled: false,
      ),
    ),
  );
  await Future<void>.delayed(const Duration(seconds: 18));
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
    await File('${output.path}/editor-en.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    stdout.writeln('README screenshot: ${output.path}/editor-en.png');
  } finally {
    image.dispose();
  }
  exit(0);
}
