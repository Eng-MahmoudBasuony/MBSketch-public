import '../../../core/document/domain/project.dart';

/// The document and its destination must travel together, even if a slower
/// picker or bookmark completes after a different document has been opened.
final class OpenedProject {
  OpenedProject(
    this.project, {
    this.path,
    this.contents,
    List<String> warnings = const [],
  }) : warnings = List.unmodifiable(warnings);

  final DoodleProject project;
  final String? path, contents;
  final List<String> warnings;
}
