import 'project_file.dart';
import '../../../core/document/domain/library_repository.dart';

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import 'project_importer.dart';
import 'project_decode.dart';
import 'linked_asset.dart';
import '../../../core/platform/file_picker_memory.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/document/domain/project.dart';
import '../../../core/document/domain/project_json_decode.dart';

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
  static const _legacyLibraryKey = 'opendoodler.library';
  static const _libraryIndexKey = 'mbsketch.library.index.v1';
  static const _libraryItemPrefix = 'mbsketch.library.item.v1.';
  static const _libraryRenameJournalKey = 'mbsketch.library.rename.v1';
  Future<void> _libraryPending = Future.value();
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

  Future<T> _libraryOperation<T>(Future<T> Function() action) {
    final result = _libraryPending.then((_) async {
      await _recoverLibraryRename();
      return action();
    });
    _libraryPending = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  /// A rename publishes two preferences. Until its journal is removed, a
  /// restarted reader restores both originals instead of exposing mixed names.
  Future<void> _recoverLibraryRename() async {
    final raw = await prefs.getString(_libraryRenameJournalKey);
    if (raw == null) return;
    final value = jsonDecode(raw);
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['item'] is! String ||
        (value['index'] != null && value['index'] is! String)) {
      throw const FormatException('Invalid library rename recovery data.');
    }
    await prefs.setString(
      '$_libraryItemPrefix${value['id']}',
      value['item'] as String,
    );
    final index = value['index'] as String?;
    if (index == null) {
      await prefs.remove(_libraryIndexKey);
    } else {
      await prefs.setString(_libraryIndexKey, index);
    }
    await prefs.remove(_libraryRenameJournalKey);
  }

  List<String> importWarnings = const [];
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

  String? openedPath, openedContents;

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

  Future<DoodleProject?> open({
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
    openedPath =
        !kIsWeb &&
            result.warnings.isEmpty &&
            (files.path?.toLowerCase().endsWith('.mbsketch') ?? false)
        ? files.path
        : null;
    openedContents = contents;
    importWarnings = result.warnings;
    if (openedPath != null) {
      try {
        await remember(result.project, path: openedPath);
      } catch (_) {}
    }
    return result.project;
  }

  Future<DoodleProject> openRecent(
    DoodleProject cached, {
    String? knownContents,
    DoodleProject? shareMediaFrom,
  }) async {
    openedPath = null;
    openedContents = null;
    importWarnings = const [];
    final path = await prefs.getString('mbsketch.project.path.${cached.id}');
    if (path == null || kIsWeb) return cached;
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
      openedPath = result.warnings.isEmpty ? path : null;
      openedContents = contents;
      importWarnings = result.warnings;
      return result.project;
    } catch (_) {
      importWarnings = const [
        'Opened the cached copy. Use Open Project to reconnect the original file, or save a new copy.',
      ];
      return cached;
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
  Future<List<Graphic>> library() => _libraryOperation(() async {
    final index = await _libraryIndex();
    return _readIndexed(index);
  });

  @override
  Future<void> saveLibrary(List<Graphic> values) => _libraryOperation(() async {
    for (final graphic in values) {
      await _writeLibraryGraphic(graphic);
    }
    await _writeLibraryIndex(values);
  });

  @override
  Future<LibraryPage> libraryPage({
    required int offset,
    required int limit,
    String query = '',
  }) => _libraryOperation(() async {
    final normalized = query.trim().toLowerCase();
    final index = (await _libraryIndex())
        .where(
          (item) =>
              normalized.isEmpty ||
              item.name.toLowerCase().contains(normalized),
        )
        .toList();
    final start = offset.clamp(0, index.length);
    final end = (start + limit).clamp(start, index.length);
    return LibraryPage(
      graphics: await _readIndexed(index.sublist(start, end)),
      total: index.length,
    );
  });

  @override
  Future<void> appendLibrary(Iterable<Graphic> values) => _libraryOperation(
    () async {
      final additions = List<Graphic>.unmodifiable(values);
      if (additions.isEmpty) return;
      final index = await _libraryIndex();
      final positions = {for (final item in index.indexed) item.$2.id: item.$1};
      for (final graphic in additions) {
        await _writeLibraryGraphic(graphic);
        final entry = _LibraryIndexEntry(graphic.id, graphic.name);
        final position = positions[graphic.id];
        if (position == null) {
          positions[graphic.id] = index.length;
          index.add(entry);
        } else {
          index[position] = entry;
        }
      }
      await _writeIndexEntries(index);
    },
  );

  @override
  Future<void> removeLibraryGraphic(String id) => _libraryOperation(() async {
    final index = await _libraryIndex();
    final next = index.where((item) => item.id != id).toList();
    if (next.length == index.length) return;
    await _writeIndexEntries(next);
    await prefs.remove('$_libraryItemPrefix$id');
  });

  @override
  Future<void> renameLibraryGraphic(
    String id,
    String name,
  ) => _libraryOperation(() async {
    final raw = await prefs.getString('$_libraryItemPrefix$id');
    if (raw == null) return;
    final graphic = Graphic.fromJson(jsonDecode(raw)).copyWith(name: name);
    final index = await _libraryIndex();
    final previousIndex = await prefs.getString(_libraryIndexKey);
    await prefs.setString(
      _libraryRenameJournalKey,
      jsonEncode({'id': id, 'item': raw, 'index': previousIndex}),
    );
    try {
      await _writeLibraryGraphic(graphic);
      await _writeIndexEntries([
        for (final item in index)
          item.id == id ? _LibraryIndexEntry(id, name) : item,
      ]);
      await prefs.remove(_libraryRenameJournalKey);
    } catch (_) {
      // Best-effort immediate rollback. Keep the journal if storage is still
      // unavailable; every subsequent read/mutation retries recovery first.
      try {
        await _recoverLibraryRename();
      } catch (_) {}
      rethrow;
    }
  });

  Future<List<_LibraryIndexEntry>> _libraryIndex() async {
    final indexed = await prefs.getString(_libraryIndexKey);
    if (indexed != null) {
      return (jsonDecode(indexed) as List<dynamic>)
          .map((value) => _LibraryIndexEntry.fromJson(value))
          .toList();
    }
    final legacy = await prefs.getString(_legacyLibraryKey);
    if (legacy == null) return [];
    final graphics = (jsonDecode(legacy) as List<dynamic>)
        .map((value) => Graphic.fromJson(value))
        .toList();
    // Items are durable before the index is published. If migration is
    // interrupted, the untouched legacy value can be migrated again.
    for (final graphic in graphics) {
      await _writeLibraryGraphic(graphic);
    }
    await _writeLibraryIndex(graphics);
    return [for (final graphic in graphics) _LibraryIndexEntry.from(graphic)];
  }

  Future<List<Graphic>> _readIndexed(List<_LibraryIndexEntry> index) async {
    final values = await Future.wait([
      for (final item in index)
        prefs.getString('$_libraryItemPrefix${item.id}'),
    ]);
    return [
      for (final raw in values)
        if (raw != null) Graphic.fromJson(jsonDecode(raw)),
    ];
  }

  Future<void> _writeLibraryGraphic(Graphic graphic) => prefs.setString(
    '$_libraryItemPrefix${graphic.id}',
    jsonEncode(graphic.toJson()),
  );

  Future<void> _writeLibraryIndex(List<Graphic> values) => _writeIndexEntries([
    for (final graphic in values) _LibraryIndexEntry.from(graphic),
  ]);

  Future<void> _writeIndexEntries(List<_LibraryIndexEntry> values) =>
      prefs.setString(
        _libraryIndexKey,
        jsonEncode([for (final value in values) value.toJson()]),
      );
}

class _LibraryIndexEntry {
  const _LibraryIndexEntry(this.id, this.name);
  factory _LibraryIndexEntry.from(Graphic graphic) =>
      _LibraryIndexEntry(graphic.id, graphic.name);
  factory _LibraryIndexEntry.fromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return _LibraryIndexEntry(json['id'] as String, json['name'] as String);
  }

  final String id;
  final String name;
  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

Future<(String, Uint8List)?> pickBytes(
  List<String> extensions, {
  FilePickerMemory? memory,
  PickerLocation location = PickerLocation.image,
}) async {
  final files = await (memory ?? FilePickerMemory()).pickFile(
    location,
    extensions: extensions,
  );
  if (files == null) return null;
  return (files.name, await files.readAsBytes());
}
