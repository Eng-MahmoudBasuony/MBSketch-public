import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../tool/qa/focus_qa_paths.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.support);
  final String support;
  @override
  Future<String?> getApplicationSupportPath() async => support;
}

void main() {
  test(
    'QA creates fresh missing support only inside verified container',
    () async {
      final root = await Directory.systemTemp.createTemp('focus-qa-paths-');
      final previous = PathProviderPlatform.instance;
      try {
        final data = await Directory('${root.path}/Data').create();
        PathProviderPlatform.instance = _Paths(
          '${data.path}/Library/Application Support/QA',
        );
        final installed = await installCombinedQaPaths(data.path);
        expect(
          installed.support.startsWith('${await data.resolveSymbolicLinks()}/'),
          true,
        );
        expect(await Directory(installed.support).exists(), true);
        expect(await Directory(installed.temporary).exists(), true);
      } finally {
        PathProviderPlatform.instance = previous;
        await root.delete(recursive: true);
      }
    },
  );
  test(
    'QA rejects dangling support symlink without creating its destination',
    () async {
      final root = await Directory.systemTemp.createTemp('focus-qa-link-');
      final previous = PathProviderPlatform.instance;
      try {
        final data = await Directory('${root.path}/Data').create();
        final missing = '${root.path}/outside-not-created';
        await Link('${data.path}/Library').create(missing);
        PathProviderPlatform.instance = _Paths(
          '${data.path}/Library/Application Support/QA',
        );
        await expectLater(installCombinedQaPaths(data.path), throwsStateError);
        expect(await Directory(missing).exists(), false);
        expect(await Link('${data.path}/Library').exists(), true);
      } finally {
        PathProviderPlatform.instance = previous;
        await root.delete(recursive: true);
      }
    },
  );
}
