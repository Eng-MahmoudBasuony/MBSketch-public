import '../../features/editor/domain/document/editor_cubit.dart';
import '../../features/library/data/built_in_artwork.dart';
import '../../features/library/data/built_in_templates.dart';
import '../../features/library/domain/use_cases/template_addition_operation.dart';

export '../../features/library/data/default_demo_project.dart'
    show createDefaultDemoProject;

/// Constructor defaults keep asset reads lazy and independently replaceable.
/// Editor artwork retains reveal metadata, unlike raw annotation imports.
abstract final class EditorArtworkDefaults {
  static const catalog = readBuiltInArtworkCatalog;
  static const read = readBuiltInArtwork;
}

/// The editor owns document history. The feature supplies the bundled assets.
Future<void> addBuiltInTemplate(EditorCubit editor, String name) =>
    TemplateAdditionOperation(
      editor,
      load: BuiltInTemplates.load,
      suggestedMusic: BuiltInTemplates.suggestedMusic,
      applySuggestedMusic: BuiltInTemplates.applySuggestedMusic,
    ).run(name);
