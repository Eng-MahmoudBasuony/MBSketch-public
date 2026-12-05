import 'package:file_picker/file_picker.dart' show PlatformFile;

import '../../../core/platform/file_picker_memory.dart';
import '../domain/sync_input_selection.dart';

class SyncInputPicker implements SyncInputSelection {
  const SyncInputPicker(this.picker);
  final FilePickerMemory picker;

  SyncInputFile _source(PlatformFile file) => SyncInputFile(
    name: file.name,
    length: file.length,
    read: file.readAsBytes,
  );

  @override
  Future<SyncInputFile?> selectScript() async {
    final file = await picker.pickFile(
      PickerLocation.script,
      extensions: ['txt'],
    );
    return file == null ? null : _source(file);
  }

  @override
  Future<List<SyncInputFile>> selectAudio() async {
    final files = await picker.pickFiles(
      PickerLocation.audio,
      extensions: ['mp3', 'wav', 'm4a', 'aac', 'ogg', 'flac'],
    );
    return files.map(_source).toList(growable: false);
  }
}
