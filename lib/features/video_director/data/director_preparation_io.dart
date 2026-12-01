import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/director_preparation.dart';

Future<DirectorPreparationRepository>
createDirectorPreparationRepository() async => FileDirectorPreparationRepository(
  Directory(
    '${(await getApplicationSupportDirectory()).path}/Video Director/Preparation',
  ),
);

DirectorPreparation? _decode(String text) {
  try {
    return DirectorPreparation.fromJson(
      jsonDecode(text) as Map<String, dynamic>,
    );
  } on FormatException {
    return null;
  } on TypeError {
    return null;
  }
}

String _encode(DirectorPreparation value) => jsonEncode(value.toJson());

/// Owns one atomic checkpoint per project. Original files, manual studio
/// drafts, conversation history and approved assets are never overwritten.
class FileDirectorPreparationRepository
    implements DirectorPreparationRepository {
  FileDirectorPreparationRepository(this.root);
  final Directory root;
  Future<void> _tail = Future.value();
  File _file(String id) =>
      File('${root.path}/${sha256.convert(utf8.encode(id))}.json');
  @override
  Future<DirectorPreparation?> read(String projectId) async {
    await _tail;
    final file = _file(projectId);
    if (!await file.exists() ||
        await file.length() > directorPreparationMaxBytes) {
      return null;
    }
    try {
      final preparation = await compute(_decode, await file.readAsString());
      return preparation?.projectId == projectId ? preparation : null;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  @override
  Future<void> write(
    String projectId,
    DirectorPreparation preparation, {
    required bool Function() active,
  }) {
    final next = _tail.then((_) async {
      if (!active()) return;
      if (preparation.projectId != projectId) {
        throw const FormatException('Wrong preparation owner');
      }
      final text = await compute(_encode, preparation);
      if (!active()) return;
      if (utf8.encode(text).length > directorPreparationMaxBytes) {
        throw const FormatException('Saved preparation is too large');
      }
      await root.create(recursive: true);
      final file = _file(projectId),
          pending = File(
            '${_file(projectId).path}.${DateTime.now().microsecondsSinceEpoch}.pending',
          );
      try {
        await pending.writeAsString(text, flush: true);
        if (!active()) return;
        await pending.rename(file.path);
      } finally {
        if (await pending.exists()) await pending.delete();
      }
    });
    _tail = next.catchError((Object _) {});
    return next;
  }
}
