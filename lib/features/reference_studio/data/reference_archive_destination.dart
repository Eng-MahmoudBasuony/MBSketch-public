import 'package:file_picker/file_picker.dart';

import '../application/reference_svg_archive.dart';

Future<void> saveReferenceSvgArchive(ReferenceSvgArchive archive) async {
  await FilePicker.saveFile(
    fileName: archive.fileName,
    bytes: archive.bytes,
    mimeType: archive.mimeType,
  );
}
