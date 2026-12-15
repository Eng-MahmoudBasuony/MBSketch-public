import 'dart:typed_data';

import 'file_picker_memory.dart';

Future<(String, Uint8List)?> pickBytes(
  List<String> extensions, {
  FilePickerMemory? memory,
  PickerLocation location = PickerLocation.image,
}) async {
  final files = await (memory ?? FilePickerMemory()).pickFile(
    location,
    extensions: extensions,
  );
  if (files == null) return null;
  return (files.name, await files.readAsBytes());
}
