import 'dart:io';

// QA-only directories. Install only after original native plugin binding.
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class CombinedQaPaths extends PathProviderPlatform {
  CombinedQaPaths(
    this.previous, {
    required this.support,
    required this.temporary,
  });
  final PathProviderPlatform previous;
  final String support, temporary;
  @override
  Future<String?> getApplicationSupportPath() async => support;
  @override
  Future<String?> getTemporaryPath() async => temporary;
  @override
  Future<String?> getLibraryPath() => previous.getLibraryPath();
  @override
  Future<String?> getApplicationDocumentsPath() =>
      previous.getApplicationDocumentsPath();
  @override
  Future<String?> getApplicationCachePath() =>
      previous.getApplicationCachePath();
  @override
  Future<String?> getExternalStoragePath() => previous.getExternalStoragePath();
  @override
  Future<List<String>?> getExternalCachePaths() =>
      previous.getExternalCachePaths();
  @override
  Future<List<String>?> getExternalStoragePaths({StorageDirectory? type}) =>
      previous.getExternalStoragePaths(type: type);
  @override
  Future<String?> getDownloadsPath() => previous.getDownloadsPath();
}

Future<CombinedQaPaths> installCombinedQaPaths(
  String expectedContainerData,
) async {
  final previous = PathProviderPlatform.instance;
  final nativeSupport = await previous.getApplicationSupportPath();
  if (nativeSupport == null) {
    throw StateError('Native QA support unavailable');
  }
  final container = await Directory(expectedContainerData)
      .resolveSymbolicLinks();
  final supportDir = Directory(nativeSupport);
  if (!nativeSupport.startsWith('$expectedContainerData/')) {
    throw StateError('Native QA path outside isolated container');
  }
  for (
    var component = supportDir;
    component.path != expectedContainerData;
    component = component.parent
  ) {
    final type = await FileSystemEntity.type(
      component.path,
      followLinks: false,
    );
    if (type != FileSystemEntityType.directory &&
        type != FileSystemEntityType.notFound) {
      throw StateError('Native QA support contains a link or non-directory');
    }
    if (component.parent.path == component.path) {
      throw StateError('Native QA support ancestry escaped container');
    }
  }
  var ancestor = supportDir;
  while (!await ancestor.exists()) {
    ancestor = ancestor.parent;
  }
  final canonicalAncestor = await ancestor.resolveSymbolicLinks();
  if (canonicalAncestor != container &&
      !canonicalAncestor.startsWith('$container/')) {
    throw StateError('Native QA support ancestor outside container');
  }
  await supportDir.create(recursive: true);
  final supportRoot = await supportDir.resolveSymbolicLinks();
  if (!supportRoot.startsWith('$container/')) {
    throw StateError('Native support escaped verified isolated QA container');
  }
  final root = await Directory('$supportRoot/FocusSelectionQA')
      .create(recursive: true);
  final run = await root.createTemp('run-');
  final support = await Directory('${run.path}/support').create();
  final temporary = await Directory('${run.path}/temporary').create();
  final canonicalRun = await run.resolveSymbolicLinks();
  final canonicalSupport = await support.resolveSymbolicLinks();
  final canonicalTemporary = await temporary.resolveSymbolicLinks();
  if (!canonicalRun.startsWith('$container/') ||
      !canonicalSupport.startsWith('$canonicalRun/') ||
      !canonicalTemporary.startsWith('$canonicalRun/')) {
    throw StateError('QA owned paths failed containment');
  }
  final paths = CombinedQaPaths(
    previous,
    support: canonicalSupport,
    temporary: canonicalTemporary,
  );
  PathProviderPlatform.instance = paths;
  stdout.writeln(
    'COMBINED_QA_PATHS support=$canonicalSupport temporary=$canonicalTemporary',
  );
  return paths;
}
