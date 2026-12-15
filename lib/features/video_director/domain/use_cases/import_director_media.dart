import 'dart:typed_data';

import '../../../../core/media/audio_file_reader.dart';
import '../director_media_selection.dart';
import '../director_reference.dart';

/// File selection does not block the chat. Only one picker may own the
/// attachment flow at a time, including during its asynchronous read.
final class ImportDirectorMedia {
  bool _selecting = false;
  bool _closed = false;

  Future<void> call(
    SelectDirectorMedia choose, {
    required DirectorImageRole? imageRole,
    required bool Function() isOpen,
    required Future<void> Function(SceneAudioFile) audio,
    required Future<void> Function(DirectorImageRole, String, Uint8List) image,
    required void Function() failed,
  }) async {
    if (_selecting || _closed) return;
    _selecting = true;
    bool current() => !_closed && isOpen();
    try {
      final file = await choose();
      if (file == null || !current()) return;
      final length = await file.length();
      if (!current()) return;
      if (imageRole == null) {
        // The recording provider checks the declared size before reading bytes.
        await audio(SceneAudioFile(file.name, file.readBytes, size: length));
        return;
      }
      if (length > directorImageByteLimit) {
        throw const FormatException('Image too large');
      }
      final bytes = await file.readBytes();
      if (current()) await image(imageRole, file.name, bytes);
    } catch (_) {
      if (current()) failed();
    } finally {
      _selecting = false;
    }
  }

  void close() => _closed = true;
}
