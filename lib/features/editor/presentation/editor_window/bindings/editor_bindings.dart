import '../editor_session.dart';
import 'artwork_actions.dart';
import 'board_view.dart';
import 'camera_actions.dart';
import 'drawing_order_actions.dart';
import 'editor_commands.dart';
import 'header_actions.dart';
import 'home_actions.dart';
import 'library_view.dart';
import 'media_import_actions.dart';
import 'playback_actions.dart';
import 'project_actions.dart';
import 'scene_actions.dart';
import 'selection_actions.dart';
import 'studio_actions.dart';
import 'timeline_view.dart';
import 'workspace_view.dart';

/// One graph per mounted window. Each controller borrows only its declared
/// collaborators. No controller owns or closes the shared window resources.
final class EditorBindings {
  EditorBindings(this.window);
  final EditorSession window;

  late final artwork = ArtworkActions(
    window: window,
    camera: camera,
    playback: playback,
    selection: selection,
  );
  late final board = BoardView(
    window: window,
    artwork: artwork,
    camera: camera,
    order: order,
    media: media,
    playback: playback,
    selection: selection,
  );
  late final camera = CameraActions(window, playback);
  late final order = DrawingOrderActions(window, playback);
  late final commands = EditorCommands(
    window: window,
    camera: camera,
    order: order,
    playback: playback,
    projects: projects,
    scenes: scenes,
    selection: selection,
  );
  late final header = HeaderActions(
    window: window,
    artwork: artwork,
    commands: commands,
    playback: playback,
    projects: projects,
    studio: studio,
  );
  late final home = HomeActions(window, projects);
  late final library = LibraryView(window, media, studio);
  late final media = MediaImportActions(window, playback);
  late final playback = PlaybackActions(window);
  late final projects = ProjectActions(window, playback);
  late final scenes = SceneActions(
    window: window,
    camera: camera,
    playback: playback,
  );
  late final selection = SelectionActions(window);
  late final studio = StudioActions(
    context: () => window.context,
    editor: window.editor,
    art: window.art,
    picker: window.pickerMemory,
    stopIfPlaying: () {
      if (window.playing) playback.stop();
    },
    save: projects.save,
    export: window.export,
  );
  late final workspace = WorkspaceView(
    window: window,
    board: board,
    camera: camera,
    order: order,
    commands: commands,
    header: header,
    home: home,
    media: media,
    playback: playback,
    projects: projects,
    scenes: scenes,
    selection: selection,
  );
  late final timeline = EditorTimelineView(
    window: window,
    camera: camera,
    playback: playback,
    scenes: scenes,
  );
}
