import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'real macOS atomic writer updates, rejects conflicts and missing files',
    () async {
      final folder = await Directory.systemTemp.createTemp(
        'mbsketch-native-save-',
      );
      addTearDown(() => folder.delete(recursive: true));
      final source = File('${folder.path}/main.swift');
      await source.writeAsString(r'''
import Foundation
let root = URL(fileURLWithPath: CommandLine.arguments[1])
let file = root.appendingPathComponent("درس.mbsketch")
let old = "{\"title\":\"original العربية\"}"
let new = "{\"title\":\"updated English\"}"
try Data(old.utf8).write(to: file)
try ProjectFileAccess.update(file, expected: old, contents: new)
precondition(try! String(contentsOf: file, encoding: .utf8) == new)
do {
    try ProjectFileAccess.update(file, expected: old, contents: "must not write")
    fatalError("Conflict must be rejected")
} catch {
    precondition((error as NSError).domain == "MBSketch.ProjectFile")
}
precondition(try! String(contentsOf: file, encoding: .utf8) == new)
try FileManager.default.removeItem(at: file)
do {
    try ProjectFileAccess.update(file, expected: new, contents: "must not recreate")
    fatalError("Missing file must be rejected")
} catch {}
precondition(!FileManager.default.fileExists(atPath: file.path))
let directory = root.appendingPathComponent("directory.mbsketch")
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
do {
    try ProjectFileAccess.update(directory, expected: "", contents: "must not replace")
    fatalError("Invalid target must be rejected")
} catch {}
var isDirectory: ObjCBool = false
precondition(FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory) && isDirectory.boolValue)
print("Native project file checks passed")
''');
      final executable = '${folder.path}/check';
      final compile = await Process.run('xcrun', [
        'swiftc',
        'third_party/file_picker_darwin/darwin/file_picker_darwin/Sources/file_picker_darwin/ProjectFileAccess.swift',
        source.path,
        '-o',
        executable,
      ]);
      expect(
        compile.exitCode,
        0,
        reason: '${compile.stdout}\n${compile.stderr}',
      );
      final run = await Process.run(executable, [folder.path]);
      expect(run.exitCode, 0, reason: '${run.stdout}\n${run.stderr}');
    },
    skip: !Platform.isMacOS,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
