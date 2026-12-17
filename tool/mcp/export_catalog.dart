import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('export desktop MCP catalog', () async {
    final json = await generateCatalog();
    await File('tool/mcp/tools.json').writeAsString(json);
  });
}
