import '../../core/platform/file_picker_memory.dart';
import '../../features/video_director/data/director_media_picker.dart';
import '../../features/video_director/domain/director_media_selection.dart';

typedef DirectorMediaInputs = ({
  SelectDirectorMedia recording,
  SelectDirectorMedia image,
});

/// The picker belongs to the editor. File reads remain lazy until the Cubit
/// accepts the selected item's type and size.
DirectorMediaInputs directorMediaInputs(FilePickerMemory picker) => (
  recording: () => pickDirectorRecording(picker),
  image: () => pickDirectorImage(picker),
);
