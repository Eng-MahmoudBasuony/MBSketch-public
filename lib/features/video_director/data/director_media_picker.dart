import '../../../core/platform/file_picker_memory.dart';
import '../domain/director_media_selection.dart';

Future<DirectorMediaSelection?> pickDirectorRecording(
  FilePickerMemory picker,
) => _pick(picker, PickerLocation.audio, [
  'mp3',
  'wav',
  'm4a',
  'aac',
  'ogg',
  'flac',
]);

Future<DirectorMediaSelection?> pickDirectorImage(FilePickerMemory picker) =>
    _pick(picker, PickerLocation.image, ['png', 'jpg', 'jpeg']);

Future<DirectorMediaSelection?> _pick(
  FilePickerMemory picker,
  PickerLocation location,
  List<String> extensions,
) async {
  final files = await picker.pickFiles(location, extensions: extensions);
  if (files.isEmpty) return null;
  final file = files.first;
  return DirectorMediaSelection(
    name: file.name,
    length: file.length,
    readBytes: file.readAsBytes,
  );
}
