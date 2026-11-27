import 'dart:io';

import 'package:flutter/services.dart';

/// Compare before replacing: an externally changed or missing file is never
/// silently overwritten. macOS uses Foundation atomic writes inside the sandbox.
Future<void> updateProjectFile(
  String path,
  String expected,
  String contents,
) async {
  if (Platform.isMacOS) {
    await const MethodChannel('miguelruivo.flutter.plugins.filepicker')
        .invokeMethod<void>('updateProject', {
          'path': path,
          'expected': expected,
          'contents': contents,
        });
    return;
  }
  final file = File(path);
  if (await file.readAsString() != expected) {
    throw const FormatException(
      'Project file changed outside MBSketch. Reopen it or save a new copy.',
    );
  }
  final folder = await Directory(file.parent.path)
      .createTemp('.mbsketch-save-');
  try {
    final temporary = File('${folder.path}/project');
    await temporary.writeAsString(contents, flush: true);
    if (await file.readAsString() != expected) {
      throw const FormatException(
        'Project file changed outside MBSketch. Reopen it or save a new copy.',
      );
    }
    await temporary.rename(path);
  } finally {
    await folder.delete(recursive: true);
  }
}

Future<void> rememberProjectFile(String path) async {
  if (Platform.isMacOS) {
    await const MethodChannel('miguelruivo.flutter.plugins.filepicker')
        .invokeMethod<void>('rememberProject', {'path': path});
  }
}

Future<String> readProjectFile(String path) async {
  if (Platform.isMacOS) {
    return (await const MethodChannel('miguelruivo.flutter.plugins.filepicker')
        .invokeMethod<String>('readProject', {'path': path}))!;
  }
  return File(path).readAsString();
}

bool get canRevealProjectFile => Platform.isMacOS;
Future<void> revealProjectFile(String path) async {
  if (!canRevealProjectFile) throw UnsupportedError('Finder is unavailable.');
  await const MethodChannel('miguelruivo.flutter.plugins.filepicker')
      .invokeMethod<void>('revealProject', {'path': path});
}
