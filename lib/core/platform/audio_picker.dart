import 'package:file_picker/file_picker.dart';

import '../media/audio_file_reader.dart';
import 'file_picker_memory.dart';

/// Shared by scene narration and video overlays. Read bytes only after size checks.
extension AudioPicker on FilePickerMemory {
  static const _formats = ['mp3', 'wav', 'm4a', 'aac', 'ogg'];

  Future<SceneAudioFile?> pickAudioFile() async {
    final file = await pickFile(PickerLocation.audio, extensions: _formats);
    return file == null ? null : _source(file);
  }

  Future<List<SceneAudioFile>> pickAudioFiles() async {
    final files = await pickFiles(PickerLocation.audio, extensions: _formats);
    return [for (final file in files) await _source(file)];
  }

  static Future<SceneAudioFile> _source(PlatformFile file) async =>
      SceneAudioFile(file.name, file.readAsBytes, size: await file.length());
}
