import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../domain/studio_document.dart';
import 'studio_repository.dart';

Future<StudioRepository> createStudioRepository() async {
  final support = await getApplicationSupportDirectory();
  return FileStudioRepository(Directory('${support.path}/Script Studio'));
}

class FileStudioRepository implements StudioRepository {
  FileStudioRepository(this.root);
  final Directory root;
  Future<void> _tail = Future.value();
  Future<void> _serialized(Future<void> Function() operation) {
    final next = _tail.then((_) => operation());
    _tail = next.catchError((Object _) {});
    return next;
  }

  Future<void> _atomic(File file, String data) async {
    await file.parent.create(recursive: true);
    final temp = File(
      '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    try {
      await temp.writeAsString(data, flush: true);
      await temp.rename(file.path);
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }

  @override
  Future<List<StudioAsset>> assets() async {
    final folder = Directory('${root.path}/library');
    if (!await folder.exists()) return [];
    final result = <StudioAsset>[];
    await for (final entity in folder.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File || !entity.path.endsWith('/metadata.json')) continue;
      // Fail visibly on corrupt metadata rather than silently regenerating assets.
      final data = object(jsonDecode(await entity.readAsString()));
      final svg = await File('${entity.parent.path}/artwork.svg')
          .readAsString();
      result.add(StudioAsset.fromJson({...data, 'svg': svg}));
    }
    result.sort((a, b) {
      final date = b.createdAt.compareTo(a.createdAt);
      return date != 0 ? date : a.id.compareTo(b.id);
    });
    return List.unmodifiable(result);
  }

  @override
  Future<void> approve(StudioAsset asset) => _serialized(() async {
    asset = StudioAsset.fromJson(asset.toJson());
    final e = asset.element;
    final dir = Directory(
      '${root.path}/library/${e.category}/${e.concept}/${asset.id}',
    );
    final metadata = File('${dir.path}/metadata.json');
    if (await metadata.exists()) return;
    await _atomic(File('${dir.path}/artwork.svg'), asset.svg);
    // A standalone vector preview preserves scalability and costs no AI request.
    await _atomic(File('${dir.path}/preview.svg'), asset.svg);
    final data = asset.toJson()..remove('svg');
    await _atomic(metadata, jsonEncode({...data, 'status': 'approved'}));
  });
  File _draft(String projectId) =>
      File('${root.path}/drafts/${studioHash(projectId)}.json');
  @override
  Future<StudioDocument?> readDraft(String projectId) async {
    final f = _draft(projectId);
    if (!await f.exists()) return null;
    return StudioDocument.fromJson(object(jsonDecode(await f.readAsString())));
  }

  @override
  Future<void> saveDraft(String projectId, StudioDocument document) =>
      _serialized(
        () => _atomic(_draft(projectId), jsonEncode(document.toJson())),
      );
  @override
  Future<void> showLibrary() async {
    final dir = await Directory('${root.path}/library').create(recursive: true);
    final result = await Process.run(
      Platform.isMacOS
          ? '/usr/bin/open'
          : Platform.isWindows
          ? 'explorer'
          : 'xdg-open',
      [dir.path],
    );
    if (result.exitCode != 0) {
      throw const FileSystemException('Could not open library');
    }
  }
}
