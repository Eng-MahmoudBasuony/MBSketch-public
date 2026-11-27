import 'dart:ffi';
import 'dart:io';

import 'package:path/path.dart' as paths;

/// Distribution-owned helpers live inside this app, never in a developer's
/// checkout or PATH. The first qualified runtime targets Apple Silicon/macOS.
class NativeVideoTools {
  NativeVideoTools(String executable)
    : directory = paths.join(
        paths.dirname(paths.dirname(executable)),
        'Helpers',
      );
  final String directory;
  static const inspectorName = 'video-source-inspector';
  static const decoderName = 'video-frame-reader';
  static const trackingName = 'video-tracking-worker';
  static bool get supported =>
      Platform.isMacOS && Abi.current() == Abi.macosArm64;
  String get inspector => paths.join(directory, inspectorName);
  String get decoder => paths.join(directory, decoderName);
  String get tracking => paths.join(directory, trackingName);

  Future<bool> available() async {
    if (!supported) return false;
    final files = await Future.wait(
      [inspector, decoder, tracking].map(FileStat.stat),
    );
    // POSIX execute permission bits; no shell command or PATH discovery.
    const executePermissions = 0x49;
    return files.every(
      (file) =>
          file.type == FileSystemEntityType.file &&
          file.mode & executePermissions != 0,
    );
  }
}
