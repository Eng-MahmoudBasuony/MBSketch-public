import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'native file export replaces safely, rejects owned paths and preserves cleanup warnings',
    () async {
      final folder = await Directory.systemTemp.createTemp(
        'mbsketch-native-export-copy-',
      );
      addTearDown(() => folder.delete(recursive: true));
      final source = File('${folder.path}/main.swift');
      await source.writeAsString(r'''
import Foundation
import CryptoKit

let files = FileManager.default
let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let owned = root.appendingPathComponent("encoder-session", isDirectory: true)
try files.createDirectory(at: owned, withIntermediateDirectories: true)
let source = owned.appendingPathComponent("video.mov")
files.createFile(atPath: source.path, contents: nil)
let output = try FileHandle(forWritingTo: source)
let chunk = Data((0..<(64 * 1024)).map { UInt8($0 % 251) })
for _ in 0..<256 { try output.write(contentsOf: chunk) }
try output.close()
func digest(_ url: URL) throws -> SHA256.Digest {
    let input = try FileHandle(forReadingFrom: url)
    defer { try? input.close() }
    var hash = SHA256()
    while let data = try input.read(upToCount: 64 * 1024), !data.isEmpty { hash.update(data: data) }
    return hash.finalize()
}
let before = try digest(source)
let destination = root.appendingPathComponent("saved.mov")
let created = try ExportFileCopy.copy(source: source, destination: destination)
precondition(created.cleanupError == nil)
precondition(try! digest(destination) == before)
try Data("older destination".utf8).write(to: destination)
let replaced = try ExportFileCopy.copy(source: source, destination: destination)
precondition(replaced.cleanupError == nil)
precondition(try! digest(destination) == before)
precondition(try! digest(source) == before)

final class FailedCopy: FileManager {
    override func copyItem(at source: URL, to destination: URL) throws {
        try Data([1, 2, 3]).write(to: destination)
        throw NSError(domain: "InjectedCopyFailure", code: 1)
    }
}
try Data("protected destination".utf8).write(to: destination)
do {
    _ = try ExportFileCopy.copy(source: source, destination: destination, files: FailedCopy())
    fatalError("A failed staged copy must not replace the destination")
} catch let failure as ExportFileCopyFailure {
    precondition((failure.operation as NSError).domain == "InjectedCopyFailure")
}
precondition(try! String(contentsOf: destination, encoding: .utf8) == "protected destination")

for target in [source, owned.appendingPathComponent("another.mov")] {
    do { _ = try ExportFileCopy.copy(source: source, destination: target); fatalError("Owned output must be rejected") }
    catch { precondition((error as NSError).domain == "MBSketch.ExportFile") }
}
let alias = root.appendingPathComponent("alias")
try files.createSymbolicLink(at: alias, withDestinationURL: owned)
do {
    _ = try ExportFileCopy.copy(source: source, destination: alias.appendingPathComponent("another.mov"))
    fatalError("A symlink into the owned directory must be rejected")
} catch { precondition((error as NSError).domain == "MBSketch.ExportFile") }

final class FailedCleanup: FileManager {
    var replacement: URL?
    override func url(for directory: SearchPathDirectory, in domain: SearchPathDomainMask, appropriateFor url: URL?, create shouldCreate: Bool) throws -> URL {
        let value = try super.url(for: directory, in: domain, appropriateFor: url, create: shouldCreate)
        replacement = value
        return value
    }
    override func removeItem(at URL: URL) throws {
        throw NSError(domain: "InjectedCleanupFailure", code: 1)
    }
}
let cleanupFiles = FailedCleanup()
let committed = try ExportFileCopy.copy(source: source, destination: destination, files: cleanupFiles)
precondition(committed.cleanupError != nil)
precondition(try! digest(destination) == before)
if let replacement = cleanupFiles.replacement { try files.removeItem(at: replacement) }
precondition(try! digest(source) == before)
print("Native export copy contracts passed")
''');
      final executable = '${folder.path}/check';
      final compiled = await Process.run('xcrun', [
        'swiftc',
        'third_party/file_picker_darwin/darwin/file_picker_darwin/Sources/file_picker_darwin/ExportFileCopy.swift',
        source.path,
        '-o',
        executable,
      ]);
      expect(
        compiled.exitCode,
        0,
        reason: '${compiled.stdout}\n${compiled.stderr}',
      );
      final result = await Process.run(executable, [folder.path]);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      expect(result.stdout, contains('Native export copy contracts passed'));
    },
    skip: !Platform.isMacOS,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
