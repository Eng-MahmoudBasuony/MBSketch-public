import '../../core/platform/file_picker_memory.dart';
import '../../core/platform/pick_bytes.dart';
import '../../features/video_annotation/data/video_custom_hand_import.dart';

Future<String?> pickVideoHand(FilePickerMemory picker) async {
  final file = await pickBytes(['png'], memory: picker);
  return file == null ? null : prepareVideoCustomHand(file.$2);
}
