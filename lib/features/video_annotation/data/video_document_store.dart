import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';

import 'video_document_codec.dart';
import '../domain/contracts/video_document_persistence.dart';
export '../domain/contracts/video_document_persistence.dart'
    show SavedVideoDocument;

/// Desktop file I/O only. Pickers/bookmarks belong to the app composition
/// boundary. This store never touches drawing projects, recents or autosave keys.
class VideoDocumentStore implements VideoDocumentPersistence {
  @override
  Future<SavedVideoDocument> read(String path) =>
      Isolate.run(() => _read(path));

  /// Null expected fingerprint means a fresh destination. Replacing an opened
  /// file requires its prior digest; external edits must not be overwritten.
  @override
  Future<String> save(
    String path,
    VideoDocumentFile file, {
    String? expectedFingerprint,
  }) => Isolate.run(() => _save(path, file, expectedFingerprint));
}

Future<String> fingerprintVideoFile(String path) async =>
    (await sha256.bind(File(path).openRead()).first).toString();

Future<SavedVideoDocument> _read(String path) async {
  final bytes = await File(path).readAsBytes();
  return SavedVideoDocument(
    VideoDocumentCodec().decode(utf8.decode(bytes)),
    sha256.convert(bytes).toString(),
  );
}

Future<String> _save(
  String path,
  VideoDocumentFile file,
  String? expectedFingerprint,
) async {
  final destination = File(path);
  final temporaryDirectory = await Directory(destination.parent.path)
      .createTemp('.mbsketch-video-save-');
  final temporary = File('${temporaryDirectory.path}/document.partial');
  try {
    final bytes = utf8.encode(VideoDocumentCodec().encode(file));
    await temporary.writeAsBytes(bytes, flush: true);
    // Check immediately before committing, after potentially expensive encoding.
    if (await destination.exists()) {
      if (expectedFingerprint == null ||
          await fingerprintVideoFile(path) != expectedFingerprint) {
        throw StateError(
          'Destination changed or was not opened for replacement.',
        );
      }
    } else if (expectedFingerprint != null) {
      throw StateError('Opened document was removed.');
    }
    await temporary.rename(path);
    return sha256.convert(bytes).toString();
  } finally {
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  }
}
