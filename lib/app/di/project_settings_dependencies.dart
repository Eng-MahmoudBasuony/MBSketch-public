import '../../core/platform/file_picker_memory.dart';
import '../../features/editor/domain/document/editor_cubit.dart';
import '../../features/project_settings/data/custom_hand_selection.dart';
import '../../features/project_settings/presentation/project_settings/project_settings_cubit.dart';

({ProjectSettingsCubit cubit, CustomHandSelection hand}) createProjectSettings(
  EditorCubit editor,
  FilePickerMemory picker,
) => (cubit: ProjectSettingsCubit(editor), hand: CustomHandSelection(picker));
