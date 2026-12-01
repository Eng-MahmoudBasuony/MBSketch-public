import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/image_elements/application/use_cases/svg_batch_import.dart';
import 'package:mbsketch/features/library/application/library_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';

import 'library_cubit_test.dart' show MemoryLibrary;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'batch retains valid files in order and reports unreadable SVG',
    () async {
      final store = ArtworkStore();
      try {
        SvgImportFile file(String name, String text) => SvgImportFile(
          name,
          () async => Uint8List.fromList(utf8.encode(text)),
        );
        final result = await prepareSvgBatch([
          file(
            'one.svg',
            '<svg width="10" height="10"><path d="M0 0H10V10Z"/></svg>',
          ),
          file('broken.svg', '<svg><'),
          SvgImportFile('missing.svg', () async => throw StateError('gone')),
          file(
            'two.svg',
            '<svg width="10" height="10"><circle cx="5" cy="5" r="4"/></svg>',
          ),
        ], store);
        expect(result.graphics.map((g) => g.name), ['one.svg', 'two.svg']);
        expect(result.failed, ['broken.svg', 'missing.svg']);
        expect(() => result.graphics.clear(), throwsUnsupportedError);
      } finally {
        await store.dispose();
      }
    },
  );
  test('batch persistence failure preserves existing library', () async {
    final repository = MemoryLibrary();
    final cubit = LibraryCubit(repository);
    final existing = Graphic(name: 'existing');
    await cubit.addGraphic(existing);
    repository.fail = true;
    await expectLater(
      cubit.addGraphics([Graphic(name: 'new')]),
      throwsStateError,
    );
    expect(cubit.state.graphics.single.id, existing.id);
    expect(repository.graphics.single.id, existing.id);
    repository.fail = false;
    await cubit.addGraphics([Graphic(name: 'a'), Graphic(name: 'b')]);
    expect(cubit.state.graphics.map((g) => g.name), ['existing', 'a', 'b']);
    await cubit.close();
  });
}
