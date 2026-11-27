import 'project.dart';

abstract interface class LibraryRepository {
  Future<List<Graphic>> library();
  Future<List<Scene>> templates();
  Future<void> saveLibrary(List<Graphic> values);
  Future<void> saveTemplates(List<Scene> values);
}

class LibraryPage {
  LibraryPage({required Iterable<Graphic> graphics, required this.total})
    : graphics = List.unmodifiable(graphics);

  final List<Graphic> graphics;
  final int total;
}

/// Optional capability for stores that can read and mutate saved graphics
/// without decoding the whole library. Legacy repositories keep working
/// through [LibraryRepository].
abstract interface class PagedLibraryRepository {
  Future<LibraryPage> libraryPage({
    required int offset,
    required int limit,
    String query = '',
  });
  Future<void> appendLibrary(Iterable<Graphic> values);
  Future<void> removeLibraryGraphic(String id);
  Future<void> renameLibraryGraphic(String id, String name);
}
