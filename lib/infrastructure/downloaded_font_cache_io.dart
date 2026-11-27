import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

Future<File> _file(String id) async => File(
  '${(await getApplicationSupportDirectory()).path}/downloaded-fonts/$id.ttf',
);
Future<Uint8List?> readDownloadedFont(String id) async {
  final file = await _file(id);
  return await file.exists() ? file.readAsBytes() : null;
}

Future<void> writeDownloadedFont(String id, Uint8List bytes) async {
  final file = await _file(id);
  await file.parent.create(recursive: true);
  final pending = File('${file.path}.pending');
  await pending.writeAsBytes(bytes, flush: true);
  if (await file.exists()) await file.delete();
  await pending.rename(file.path);
}
