import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../../../core/document/domain/library_repository.dart';
import '../domain/opened_project.dart';
import 'linked_asset.dart';
import 'project_decode.dart';
import 'project_file.dart';
import 'project_importer.dart';

export '../../../core/platform/pick_bytes.dart' show pickBytes;

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/document/domain/project.dart';
import '../../../core/document/domain/project_json_decode.dart';
import 'indexed_graphic_library.dart';

List<DoodleProject> _decodeRecentProjects(String text) =>
    (decodeProjectJson(text) as List)
        .map((j) => DoodleProject.fromJson(Map<String, dynamic>.from(j)))
        .toList();

List<Scene> _decodeTemplates(String text) =>
    (decodeProjectJson(text) as List).map((j) => Scene.fromJson(j)).toList();

// The existing save guard already owns this exact immutable text. Still read
// and compare fresh input; never use it as an alternative to file validation.
String _shareContents(String fresh, String? known) =>
    known == fresh ? known! : fresh;

class ProjectStore implements LibraryRepository, PagedLibraryRepository {
  ProjectStore() {
    _graphics = IndexedGraphicLibrary(prefs);
  }

  late final IndexedGraphicLibrary _graphics;
  Future<void> _recentPending = Future.value();

  // Include bookmark creation in the mutation: a slower older save must not
  // publish its recent snapshot after a newer save or manual list change.
  Future<T> _recentOperation<T>(Future<T> Function() action) {
    final result = _recentPending.then((_) => action());
    _recentPending = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  final SharedPreferencesAsync prefs = SharedPreferencesAsync();
  Future<void> autosave(DoodleProject project) =>
      prefs.setString('opendoodler.recovery', project.encode());
  Future<DoodleProject?> recovery() async {
    final text = await prefs.getString('opendoodler.recovery');
    return text == null
        ? null
        : decodeProjectInput(
            text,
            DoodleProject.decode,
            debugLabel: 'startup-recovery',
          );
  }

  static const _recentLimit = 8;
  ({String text, List<DoodleProject> projects})? _recentSnapshot;

  Future<void> _writeRecent(Iterable<DoodleProject> projects) async {
    // Preserve complete immutable snapshots, including extensions and assets.
    // The cache is per store and bounded by the existing persisted list limit.
    final documents = projects
        .take(_recentLimit)
        .map((p) => p.toJson())
        .toList();
    final text = jsonEncode(documents);
    final snapshots = documents
        .map(DoodleProject.fromJson)
        .toList(growable: false);
    await prefs.setString('opendoodler.recent', text);
    _recentSnapshot = (text: text, projects: snapshots);
  }

  Future<({bool saved, String? path})> save(DoodleProject project) =>
      savePrepared(project, project.encode());

  /// The save owner retains this exact snapshot for guarded updates. Reusing it
  /// avoids encoding the same embedded artwork again while the picker is open.
  Future<({bool saved, String? path})> savePrepared(
    DoodleProject project,
    String contents,
  ) async {
    final uri = await FilePicker.saveFile(
      fileName:
          '${project.title.replaceAll(RegExp(r'[^\w\s-]'), '_')}.mbsketch',
      bytes: utf8.encode(contents),
      mimeType: 'application/json',
    );
    if (uri == null && !kIsWeb) return (saved: false, path: null);
    return (
      saved: true,
      path: !kIsWeb && uri != null && uri.isScheme('file')
          ? uri.toFilePath()
          : null,
    );
  }

  Future<void> remember(
    DoodleProject project, {
    String? path,
  }) => _recentOperation(() async {
    if (path != null) {
      await prefs.setString('mbsketch.project.path.${project.id}', path);
      // A missing bookmark must not turn a successful save into a failed save.
      // Reopening through the picker can grant access again if needed.
      try {
        await rememberProjectFile(path);
      } catch (_) {}
    }
    final previous = await recent();
    final manual = await prefs.getBool('mbsketch.recent.manualOrder') ?? false;
    final values = manual && previous.any((p) => p.id == project.id)
        ? previous
              .map((p) => p.id == project.id ? project : p)
              .take(_recentLimit)
        : [
            project,
            ...previous.where((p) => p.id != project.id),
          ].take(_recentLimit);
    await _writeRecent(values);
  });

  /// List management never removes saved files, bookmarks or recovery data.
  Future<void> writeRecentProjects(
    List<DoodleProject> projects, {
    bool reorder = false,
  }) {
    final snapshot = List<DoodleProject>.of(projects);
    return _recentOperation(() async {
      if (reorder) await prefs.setBool('mbsketch.recent.manualOrder', true);
      await _writeRecent(snapshot);
    });
  }

  Future<String?> recentProjectPath(String id) =>
      prefs.getString('mbsketch.project.path.$id');

  Future<List<DoodleProject>> recent() async {
    final text = await prefs.getString('opendoodler.recent');
    if (text == null) {
      _recentSnapshot = null;
      return [];
    }
    final cached = _recentSnapshot;
    if (cached != null && cached.text == text) {
      return List.of(cached.projects);
    }
    // An external preferences update invalidates the exact-text snapshot. Keep
    // malformed/legacy decoding behavior and never truncate an external list.
    _recentSnapshot = null;
    final projects = await decodeProjectInput(
      text,
      _decodeRecentProjects,
      debugLabel: 'recent-projects',
    );
    // Legacy documents without stable IDs intentionally acquire IDs on decode.
    if (projects.length <= _recentLimit &&
        projects.every((p) => p.sourceJson['FlutterId'] == p.id)) {
      _recentSnapshot = (text: text, projects: projects);
    }
    return List.of(projects);
  }

  /// Editors defer recent-file writes until the current session accepts the result.
  Future<OpenedProject?> open({
    bool rememberOnOpen = true,
    String? knownContents,
    DoodleProject? shareMediaFrom,
  }) async {
    final files = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['mbsketch', 'obap', 'opendoodler', 'json', 'oba'],
    );
    if (files == null) return null;
    final contents = _shareContents(
      utf8.decode(await files.readAsBytes()),
      knownContents,
    );
    final result = await importProject(
      contents,
      (path) => readLinkedAsset(path, files.path),
      shareMediaFrom: shareMediaFrom,
    );
    final openedPath =
        !kIsWeb &&
            result.warnings.isEmpty &&
            (files.path?.toLowerCase().endsWith('.mbsketch') ?? false)
        ? files.path
        : null;
    if (rememberOnOpen && openedPath != null) {
      try {
        await remember(result.project, path: openedPath);
      } catch (_) {}
    }
    return OpenedProject(
      result.project,
      path: openedPath,
      contents: contents,
      warnings: result.warnings,
    );
  }

  Future<OpenedProject> openRecent(
    DoodleProject cached, {
    String? knownContents,
    DoodleProject? shareMediaFrom,
  }) async {
    final path = await prefs.getString('mbsketch.project.path.${cached.id}');
    if (path == null || kIsWeb) return OpenedProject(cached);
    try {
      final contents = _shareContents(
        await readProjectFile(path),
        knownContents,
      );
      final result = await importProject(
        contents,
        (asset) => readLinkedAsset(asset, path),
        shareMediaFrom: shareMediaFrom,
      );
      if (result.project.id != cached.id) {
        throw const FormatException('Different project');
      }
      return OpenedProject(
        result.project,
        path: result.warnings.isEmpty ? path : null,
        contents: contents,
        warnings: result.warnings,
      );
    } catch (_) {
      return OpenedProject(
        cached,
        warnings: const [
          'Opened the cached copy. Use Open Project to reconnect the original file, or save a new copy.',
        ],
      );
    }
  }

  @override
  Future<List<Scene>> templates() async {
    final raw = await prefs.getString('opendoodler.templates');
    if (raw == null) return [];
    return decodeProjectInput(
      raw,
      _decodeTemplates,
      debugLabel: 'saved-templates',
    );
  }

  Future<void> saveTemplate(Scene scene) async {
    final all = await templates();
    await prefs.setString(
      'opendoodler.templates',
      jsonEncode([...all, scene].map((s) => s.toJson()).toList()),
    );
  }

  @override
  Future<void> saveTemplates(List<Scene> values) => prefs.setString(
    'opendoodler.templates',
    jsonEncode(values.map((s) => s.toJson()).toList()),
  );

  @override
  Future<List<Graphic>> library() => _graphics.library();

  @override
  Future<void> saveLibrary(List<Graphic> values) =>
      _graphics.saveLibrary(values);

  @override
  Future<LibraryPage> libraryPage({
    required int offset,
    required int limit,
    String query = '',
  }) => _graphics.libraryPage(offset: offset, limit: limit, query: query);

  @override
  Future<void> appendLibrary(Iterable<Graphic> values) =>
      _graphics.appendLibrary(values);

  @override
  Future<void> removeLibraryGraphic(String id) =>
      _graphics.removeLibraryGraphic(id);

  @override
  Future<void> renameLibraryGraphic(String id, String name) =>
      _graphics.renameLibraryGraphic(id, name);
}
