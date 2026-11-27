import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

Future<File> _savedFontFile(String id) async => File(
  '${(await getApplicationSupportDirectory()).path}/saved-fonts/$id.font',
);

Future<Uint8List?> readSavedFont(String id) async {
  final file = await _savedFontFile(id);
  return await file.exists() ? file.readAsBytes() : null;
}

Future<void> writeSavedFont(String id, Uint8List bytes) async {
  final file = await _savedFontFile(id);
  await file.parent.create(recursive: true);
  final pending = File('${file.path}.pending');
  await pending.writeAsBytes(bytes, flush: true);
  if (await file.exists()) await file.delete();
  await pending.rename(file.path);
}

Future<void> deleteSavedFont(String id) async {
  final file = await _savedFontFile(id);
  if (await file.exists()) await file.delete();
}
