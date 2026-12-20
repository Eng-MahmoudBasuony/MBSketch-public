import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

const script = {
  'title': 'FTP',
  'voice': 'Majed',
  'scenes': [
    [
      {'text': 'بروتوكول نقل الملفات', 'layers': 2},
    ],
  ],
};

Future<void> useExportFolder() async {
  final temp = await Directory.systemTemp.createTemp('mbs-video-test-');
  final old = PathProviderPlatform.instance;
  PathProviderPlatform.instance = _Paths(temp.path);
  addTearDown(() async {
    PathProviderPlatform.instance = old;
    await temp.delete(recursive: true);
  });
}
