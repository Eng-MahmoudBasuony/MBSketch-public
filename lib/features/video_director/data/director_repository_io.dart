import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../script_studio/domain/studio_document.dart';
import '../domain/contracts/director_repository.dart';
import '../domain/director_session.dart';

Future<DirectorRepository> createDirectorRepository() async =>
    FileDirectorRepository(
      Directory(
        '${(await getApplicationSupportDirectory()).path}/Video Director',
      ),
    );

class FileDirectorRepository implements DirectorRepository {
  FileDirectorRepository(this.root);
  final Directory root;
  Future<void> _tail = Future.value();
  File _file(String id) => File('${root.path}/${studioHash(id)}.json');
  @override
  Future<DirectorSession?> read(String projectId) async {
    final file = _file(projectId);
    if (!await file.exists()) return null;
    final session = DirectorSession.fromJson(
      object(jsonDecode(await file.readAsString())),
    );
    if (session.projectId != projectId) {
      throw const FormatException('Wrong conversation');
    }
    return session;
  }

  @override
  Future<void> write(DirectorSession session) {
    final next = _tail.then((_) async {
      await root.create(recursive: true);
      final file = _file(session.projectId);
      final temp = File(
        '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
      );
      try {
        await temp.writeAsString(jsonEncode(session.toJson()), flush: true);
        await temp.rename(file.path);
      } finally {
        if (await temp.exists()) await temp.delete();
      }
    });
    _tail = next.catchError((Object _) {});
    return next;
  }
}
