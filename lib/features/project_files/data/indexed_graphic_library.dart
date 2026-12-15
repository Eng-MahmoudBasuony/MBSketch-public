import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/document/domain/library_repository.dart';
import '../../../core/document/domain/project.dart';

/// Owns index migration, serialized mutations and recovery for saved graphics.
final class IndexedGraphicLibrary implements PagedLibraryRepository {
  IndexedGraphicLibrary(this.prefs);
  final SharedPreferencesAsync prefs;
  static const _legacyLibraryKey = 'opendoodler.library';
  static const _libraryIndexKey = 'mbsketch.library.index.v1';
  static const _libraryItemPrefix = 'mbsketch.library.item.v1.';
  static const _libraryRenameJournalKey = 'mbsketch.library.rename.v1';
  Future<void> _libraryPending = Future.value();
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

  Future<List<Graphic>> library() => _libraryOperation(() async {
    final index = await _libraryIndex();
    return _readIndexed(index);
  });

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
