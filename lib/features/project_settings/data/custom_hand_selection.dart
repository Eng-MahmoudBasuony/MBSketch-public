import 'dart:typed_data';

import '../../../core/platform/file_picker_memory.dart';
import '../../project_files/data/project_store.dart';

/// Keeps platform selection and file reads outside the settings view.
class CustomHandSelection {
  const CustomHandSelection(this.picker);

  final FilePickerMemory picker;

  Future<Uint8List?> call() async {
    final selected = await pickBytes(
      ['png'],
      memory: picker,
      location: PickerLocation.image,
    );
    return selected?.$2;
  }
}
