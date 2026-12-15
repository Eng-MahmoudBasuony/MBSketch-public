import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../domain/contracts/design_profiles_store.dart';
import '../domain/design_profile.dart';

Future<DesignProfilesStore> createDesignProfilesStore() async {
  final root = await getApplicationSupportDirectory();
  return FileDesignProfilesStore(
    File('${root.path}/Design Profiles/catalog.json'),
  );
}

/// One composition-root-owned store serializes reads and writes. Failed writes
/// never replace the previous catalog; callers must explicitly handle failures.
class FileDesignProfilesStore implements DesignProfilesStore {
  FileDesignProfilesStore(this.file);
  final File file;
  Future<void> _tail = Future.value();
  Future<T> _serialized<T>(Future<T> Function() action) {
    final next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  @override
  Future<List<DesignProfile>> read() => _serialized(() async {
    if (!await file.exists()) return const <DesignProfile>[];
    // Includes a small envelope allowance; reject oversized data before reading.
    if (await file.length() > designCatalogByteLimit + 1024) {
      throw const FormatException('Design profile catalog too large');
    }
    final value = jsonDecode(await file.readAsString());
    if (value is! Map ||
        value['version'] != 1 ||
        value['profiles'] is! List ||
        (value['profiles'] as List).length > designProfileLimit) {
      throw const FormatException('Invalid design profile catalog');
    }
    return validateDesignCatalog(
      (value['profiles'] as List).map(DesignProfile.fromJson),
    );
  });
  @override
  Future<void> write(List<DesignProfile> profiles) {
    final snapshot = jsonEncode({
      'version': 1,
      'profiles': validateDesignCatalog(profiles)
          .map((p) => p.toJson())
          .toList(),
    });
    return _serialized(() async {
      await file.parent.create(recursive: true);
      final temporary = File(
        '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
      );
      try {
        await temporary.writeAsString(snapshot, flush: true);
        await temporary.rename(file.path);
      } finally {
        if (await temporary.exists()) await temporary.delete();
      }
    });
  }
}
