import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

import '../../script_studio/data/codex_rpc_client.dart';
import '../domain/reference_document.dart';
import '../../design_profiles/domain/profile_generation_snapshot.dart';
import '../../design_profiles/data/profile_generation_sessions_io.dart';
import '../application/ports/reference_vectorizer.dart';
import 'reference_vectorizer_io.dart';
import '../../../core/generation/contracts/reference_image_ai.dart';
import 'reference_image_ai_io.dart';
import '../domain/reference_region_policy.dart';
import '../../script_studio/data/studio_ai_io.dart';

Future<(ReferenceRepository, ReferenceImageAi)> createReferenceServices({
  ReferenceRegionPurpose regionPurpose = ReferenceRegionPurpose.editableLayers,
}) async {
  final support = await getApplicationSupportDirectory();
  final home = Directory('${support.path}/Script Studio/codex');
  return (
    FileReferenceRepository(Directory('${support.path}/Reference Studio')),
    CodexReferenceImageAi(
      CodexRpcClient(home: home, imageGeneration: true),
      home: home,
      segmenter: LocalStudioAi(CodexRpcClient(home: home)),
      regionPurpose: regionPurpose,
    ),
  );
}

class FileReferenceRepository
    implements ReferenceRepository, ProfileGenerationSessionRepository {
  FileReferenceRepository(this.root);
  final Directory root;
  late final _generations = FileProfileGenerationSessions(
    Directory('${root.path}/Generation Sessions'),
  );
  @override
  Future<ProfileGenerationSessionLease> open(String scope) =>
      _generations.open(scope);
  @override
  Future<ProfileGenerationSessionInfo?> describe(String scope) =>
      _generations.describe(scope);
  File _file(String id) =>
      File('${root.path}/${sha256.convert(utf8.encode(id))}.json');
  @override
  Future<ReferenceDocument?> read(String id) async {
    final file = _file(id);
    if (!await file.exists()) return null;
    return ReferenceDocument.fromJson(
      jsonDecode(await file.readAsString()) as Map<String, dynamic>,
    );
  }

  @override
  Future<void> write(String id, ReferenceDocument doc) async {
    await root.create(recursive: true);
    final file = _file(id), temp = File('${_file(id).path}.pending');
    await temp.writeAsString(doc.encode(), flush: true);
    await temp.rename(file.path);
  }
}

ReferenceVectorizer createReferenceVectorizer({
  bool preserveBackground = false,
}) => LocalReferenceVectorizer(preserveBackground: preserveBackground);
