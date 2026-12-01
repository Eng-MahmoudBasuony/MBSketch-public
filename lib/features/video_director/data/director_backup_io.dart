import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:path_provider/path_provider.dart';

import '../../../core/document/domain/project.dart';
import 'director_backup.dart';

Future<DirectorBackupStore>
createDirectorBackupStore() async => FileDirectorBackupStore(
  Directory(
    '${(await getApplicationSupportDirectory()).path}/Video Director/Backups',
  ),
);

class FileDirectorBackupStore implements DirectorBackupStore {
  FileDirectorBackupStore(this.directory);
  final Directory directory;

  @override
  Future<String> write(DoodleProject project) async {
    final prepared = await compute(_prepare, project);
    await directory.create(recursive: true);
    final file = File('${directory.path}/${newId()}.mbsketch');
    final temporary = File('${file.path}.tmp');
    try {
      await temporary.writeAsString(prepared.data, flush: true);
      if (await compute(_digest, await temporary.readAsBytes()) !=
          prepared.digest) {
        throw const FileSystemException(
          'Original project backup verification failed',
        );
      }
      await temporary.rename(file.path);
      return file.path;
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }
}

({String data, String digest}) _prepare(DoodleProject project) {
  final data = project.encode();
  return (data: data, digest: sha256.convert(utf8.encode(data)).toString());
}

String _digest(Uint8List bytes) => sha256.convert(bytes).toString();
