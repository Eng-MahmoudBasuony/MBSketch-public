import '../../features/drawing/data/drawing_favorites_store.dart';
import '../../features/drawing/data/drawing_palettes_store.dart';
import '../../features/drawing/data/drawing_recent_colors_store.dart';
import '../../features/drawing/domain/sessions/drawing_cubit.dart';
import '../../features/project_files/data/project_file.dart';
import '../../features/project_files/data/project_store.dart';
import '../../features/project_files/presentation/project_save/project_save_cubit.dart';
import '../../features/project_files/presentation/recent_projects/recent_projects_cubit.dart';

/// A window and its save/recent operations share the same serialized writes.
/// A thumbnail reader needs its own store to avoid changing the opened path.
ProjectStore createEditorStore() => ProjectStore();

ProjectSaveCubit createEditorSave(ProjectStore store) =>
    ProjectSaveCubit(saveNew: store.savePrepared, update: updateProjectFile);

RecentProjectsCubit createEditorRecents(ProjectStore store) =>
    RecentProjectsCubit(
      read: store.recent,
      write: store.writeRecentProjects,
      path: store.recentProjectPath,
    );

DrawingCubit createEditorDrawing() => DrawingCubit(
  favoritesStore: LocalDrawingFavoritesStore(),
  recentColorsStore: LocalDrawingRecentColorsStore(),
  palettesStore: LocalDrawingPalettesStore(),
);
